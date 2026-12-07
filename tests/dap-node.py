"""Opt-in real Node/TypeScript DAP integration test:

    python3 tests/dap-node.py --adapter /path/to/dapDebugServer.js [--install-typescript] [--docker]

Requires Node.js, TypeScript's `tsc`, and the official vscode-js-debug standalone
entrypoint. The default adapter path is ~/.local/share/vscode-js-debug/js-debug/
src/dapDebugServer.js; set JS_DEBUG_ADAPTER or pass --adapter to override it.
The adapter is launched as `node <entrypoint> <port> 127.0.0.1` and the test
speaks DAP over its TCP socket directly, without requiring Neovim or nvim-dap.

The test never downloads the adapter or TypeScript by default. If tsc is not
already installed, --install-typescript explicitly installs TypeScript 5.9.3
under the temporary fixture directory. The direct DAP client handles js-debug's
reverse startDebugging request by opening the pending child session. The fixture
embeds its source map and source content, so Docker does not depend on map files
inside the container.
--docker additionally tests a nonmatching remoteRoot, but only with an
already-installed node:22-alpine image; it never pulls an image. The Node
fixture, compiler install, npm cache, and state are
created under a disposable temporary directory, not in an application project.
"""

import argparse
import base64
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import time

DEFAULT_ADAPTER = Path.home() / ".local/share/vscode-js-debug/js-debug/src/dapDebugServer.js"
TYPESCRIPT_VERSION = "5.9.3"
DOCKER_IMAGE = "node:22-alpine"
REMOTE_ROOT = "/workspace/dap-node-fixture"

TS_SOURCE = '''interface ServiceInput {
  request: {
    payload: {
      user: {
        name: string;
        account: { id: number };
      };
    };
  };
}

interface MappedValue {
  userId: number;
  name: string;
  key: string;
}

function mapping(value: ServiceInput): MappedValue {
  const userId = value.request.payload.user.account.id;
  const name = value.request.payload.user.name;
  return { userId, name, key: `${name}:${userId}` };
}

function service(input: ServiceInput): number {
  const mapped = mapping(input);
  const result = mapped.userId;
  return result;
}

const input: ServiceInput = {
  request: {
    payload: {
      user: {
        name: "sourcemapped",
        account: { id: 42 },
      },
    },
  },
};
const result = service(input);
console.log(`result=${result}`);
setInterval(() => undefined, 1000);
'''


def source_line(marker):
    for number, line in enumerate(TS_SOURCE.splitlines(), 1):
        if marker in line:
            return number
    raise AssertionError(f"fixture source is missing marker {marker!r}")


BREAKPOINT_LINE = source_line("const mapped = mapping(input);")
STEP_IN_LINE = source_line("const userId = value.request.payload.user.account.id;")
STEP_OVER_LINE = source_line("const name = value.request.payload.user.name;")


class DAPClient:
    """Minimal synchronous DAP client with standard Content-Length framing."""

    def __init__(self, sock, reverse_request_handler=None):
        self.sock = sock
        self.reverse_request_handler = reverse_request_handler
        self.buffer = bytearray()
        self.next_seq = 1
        self.events = []
        self.responses = {}
        self.reverse_requests = []
        self.transcript = []

    def close(self):
        for child in getattr(self, "child_sessions", []):
            child.close()
        self.child_sessions = []
        try:
            self.sock.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass
        self.sock.close()

    def send_request(self, command, arguments=None):
        seq = self.next_seq
        self.next_seq += 1
        message = {
            "seq": seq,
            "type": "request",
            "command": command,
            "arguments": arguments or {},
        }
        self.transcript.append(message)
        body = json.dumps(message, separators=(",", ":")).encode("utf-8")
        self.sock.sendall(f"Content-Length: {len(body)}\r\n\r\n".encode("ascii") + body)
        return seq

    def request(self, command, arguments=None, timeout=20):
        seq = self.send_request(command, arguments)
        return self.wait_response(seq, command, timeout)

    def wait_response(self, seq, command, timeout=20):
        deadline = time.monotonic() + timeout
        while seq not in self.responses:
            try:
                self._collect_message(deadline)
            except TimeoutError as error:
                events = [event.get("event") for event in self.events]
                raise TimeoutError(
                    f"timed out waiting for DAP {command!r} response; queued events: {events}"
                ) from error
        response = self.responses.pop(seq)
        if not response.get("success", False):
            body = response.get("body") or {}
            detail = response.get("message") or body.get("error", {}).get("format")
            raise RuntimeError(f"DAP {command} failed: {detail or response}")
        return response

    def wait_event(self, event_name, timeout=20):
        deadline = time.monotonic() + timeout
        while True:
            for index, event in enumerate(self.events):
                if event.get("event") == event_name:
                    return self.events.pop(index)
            try:
                self._collect_message(deadline)
            except TimeoutError as error:
                raise TimeoutError(f"timed out waiting for DAP {event_name!r} event") from error

    def wait_for_child_session(self, timeout=30):
        deadline = time.monotonic() + timeout
        while not getattr(self, "child_sessions", []):
            self._collect_message(deadline)
        return self.child_sessions[0]

    def _collect_message(self, deadline):
        header_end = self.buffer.find(b"\r\n\r\n")
        while header_end < 0:
            self._receive(deadline)
            header_end = self.buffer.find(b"\r\n\r\n")
        header = bytes(self.buffer[:header_end]).decode("ascii")
        content_length = None
        for line in header.split("\r\n"):
            name, separator, value = line.partition(":")
            if separator and name.lower() == "content-length":
                content_length = int(value.strip())
        if content_length is None:
            raise RuntimeError(f"DAP response has no Content-Length header: {header!r}")
        message_start = header_end + 4
        message_end = message_start + content_length
        while len(self.buffer) < message_end:
            self._receive(deadline)
        payload = bytes(self.buffer[message_start:message_end])
        del self.buffer[:message_end]
        message = json.loads(payload)
        self.transcript.append(message)
        if message.get("type") == "event":
            self.events.append(message)
        elif message.get("type") == "response":
            self.responses[message.get("request_seq")] = message
        elif message.get("type") == "request":
            if self.reverse_request_handler:
                self.reverse_request_handler(message)
            else:
                self._respond_to_reverse_request(message, False)
        else:
            raise RuntimeError(f"Unexpected DAP message: {message}")

    def _respond_to_reverse_request(self, request, success, message=None):
        response = {
            "seq": self.next_seq,
            "type": "response",
            "request_seq": request["seq"],
            "command": request["command"],
            "success": success,
        }
        if success:
            response["body"] = {}
        else:
            response["message"] = message or "reverse request is outside this fixture"
        self.next_seq += 1
        body = json.dumps(response, separators=(",", ":")).encode("utf-8")
        self.sock.sendall(f"Content-Length: {len(body)}\r\n\r\n".encode("ascii") + body)

    def _receive(self, deadline):
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise TimeoutError("timed out waiting for a DAP message")
        self.sock.settimeout(remaining)
        try:
            chunk = self.sock.recv(65536)
        except socket.timeout as error:
            raise TimeoutError("timed out waiting for a DAP message") from error
        if not chunk:
            raise RuntimeError("vscode-js-debug closed the DAP connection")
        self.buffer.extend(chunk)


def free_port():
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as listener:
        listener.bind(("127.0.0.1", 0))
        return listener.getsockname()[1]


def wait_for_tcp(host, port, *, timeout=15, process=None, description="TCP service"):
    deadline = time.monotonic() + timeout
    last_error = None
    while time.monotonic() < deadline:
        if process is not None and process.poll() is not None:
            raise RuntimeError(f"{description} exited with status {process.returncode}")
        try:
            with socket.create_connection((host, port), timeout=0.25):
                return
        except OSError as error:
            last_error = error
            time.sleep(0.1)
    raise TimeoutError(f"{description} did not listen on {host}:{port}: {last_error}")


def find_tsc():
    path = shutil.which("tsc")
    if path:
        return Path(path)

    # A global npm package may be installed even when its bin directory is not on PATH.
    npm = shutil.which("npm")
    if npm:
        result = subprocess.run(
            [npm, "root", "--global"], text=True, capture_output=True, timeout=10
        )
        if result.returncode == 0:
            candidate = Path(result.stdout.strip()) / "typescript/bin/tsc"
            if candidate.is_file():
                return candidate
    candidate = Path.home() / ".local/lib/node_modules/typescript/bin/tsc"
    return candidate if candidate.is_file() else None


def compile_fixture(project, tsc):
    source = project / "src/app.ts"
    output = project / "dist"
    source.parent.mkdir(parents=True)
    output.mkdir()
    source.write_text(TS_SOURCE)
    subprocess.run(
        [
            str(tsc), "--pretty", "false", "--strict", "--target", "ES2020",
            "--module", "commonjs", "--inlineSourceMap", "--inlineSources", "--outDir",
            str(output), str(source),
        ],
        cwd=project,
        check=True,
        timeout=60,
    )
    javascript = (output / "app.js").read_text()
    match = re.search(
        r"//# sourceMappingURL=data:application/json;base64,([A-Za-z0-9+/=]+)", javascript
    )
    if not match:
        raise RuntimeError("tsc did not emit an inline sourcemap")
    source_map = json.loads(base64.b64decode(match.group(1)))
    if TS_SOURCE not in source_map.get("sourcesContent", []):
        raise RuntimeError("inline sourcemap does not contain the TypeScript source")
    return source


def install_tsc(temp_root):
    npm = shutil.which("npm")
    if not npm:
        raise RuntimeError("--install-typescript requires npm on PATH")
    prefix = temp_root / "typescript"
    prefix.mkdir()
    npm_home = temp_root / "npm-home"
    npm_home.mkdir()
    npm_env = dict(
        os.environ,
        HOME=str(npm_home),
        npm_config_cache=str(temp_root / "npm-cache"),
    )
    subprocess.run(
        [
            npm, "install", "--prefix", str(prefix), "--no-audit", "--no-fund",
            "--no-package-lock", "--ignore-scripts", "--no-save",
            f"typescript@{TYPESCRIPT_VERSION}",
        ],
        cwd=temp_root,
        env=npm_env,
        check=True,
        timeout=180,
    )
    tsc = prefix / "node_modules/.bin/tsc"
    if not tsc.is_file():
        raise RuntimeError("npm completed but did not install the TypeScript compiler")
    return tsc


def start_adapter(node, adapter, log_path):
    port = free_port()
    log = log_path.open("w", encoding="utf-8")
    process = subprocess.Popen(
        [node, str(adapter), str(port), "127.0.0.1"],
        stdin=subprocess.DEVNULL,
        stdout=log,
        stderr=subprocess.STDOUT,
    )
    try:
        wait_for_tcp("127.0.0.1", port, process=process, description="js-debug DAP server")
        return process, port, log
    except Exception:
        process.terminate()
        process.wait(timeout=5)
        log.close()
        raise


def docker_prerequisite():
    docker = shutil.which("docker")
    if not docker:
        return None, "Docker CLI is not installed"
    info = subprocess.run([docker, "info"], text=True, capture_output=True, timeout=15)
    if info.returncode != 0:
        return None, "Docker daemon is unavailable"
    image = subprocess.run(
        [docker, "image", "inspect", DOCKER_IMAGE], text=True, capture_output=True, timeout=15
    )
    if image.returncode != 0:
        return None, f"local image {DOCKER_IMAGE} is unavailable (the test will not pull it)"
    return docker, None


def require_response_body(response, command):
    body = response.get("body")
    if body is None:
        raise RuntimeError(f"DAP {command} response has no body")
    return body


def stack_top(client, thread_id):
    response = client.request(
        "stackTrace", {"threadId": thread_id, "startFrame": 0, "levels": 20}
    )
    frames = require_response_body(response, "stackTrace").get("stackFrames", [])
    if not frames:
        raise RuntimeError("DAP stackTrace returned no frames")
    return frames[0]


def normalized_source(frame):
    path = frame.get("source", {}).get("path")
    if not path:
        return None
    return Path(path).resolve()


def frame_location(client, event):
    thread_id = event.get("body", {}).get("threadId")
    if thread_id is None:
        raise RuntimeError(f"stopped event has no threadId: {event}")
    frame = stack_top(client, thread_id)
    return thread_id, frame, normalized_source(frame), frame.get("line")


def wait_for_breakpoint(client, source, timeout=30):
    deadline = time.monotonic() + timeout
    while True:
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise TimeoutError(f"Node did not stop at {source}:{BREAKPOINT_LINE}")
        event = client.wait_event("stopped", timeout=remaining)
        reason = event.get("body", {}).get("reason")
        thread_id, frame, frame_source, line = frame_location(client, event)
        if frame_source == source.resolve() and line == BREAKPOINT_LINE:
            if reason != "breakpoint":
                raise RuntimeError(f"source location stopped for {reason!r}, not a breakpoint")
            return thread_id, frame
        if reason == "exception":
            raise RuntimeError(f"Node stopped for an unexpected exception: {frame}")
        client.request("continue", {"threadId": thread_id, "singleThread": False})


def variable_list(client, reference):
    response = client.request("variables", {"variablesReference": reference})
    return require_response_body(response, "variables").get("variables", [])


def named_variable(variables, name):
    for variable in variables:
        if variable.get("name") == name:
            return variable
    names = [variable.get("name") for variable in variables]
    raise RuntimeError(f"DAP variables did not include {name!r}; found {names}")


def assert_nested_input(client, frame):
    scopes_response = client.request("scopes", {"frameId": frame["id"]})
    scopes = require_response_body(scopes_response, "scopes").get("scopes", [])
    input_value = None
    for scope in scopes:
        if scope.get("variablesReference", 0) > 0:
            variables = variable_list(client, scope["variablesReference"])
            input_value = next((item for item in variables if item.get("name") == "input"), None)
            if input_value is not None:
                break
    if input_value is None or input_value.get("variablesReference", 0) <= 0:
        raise RuntimeError("DAP locals did not expose the nested `input` object")

    request = named_variable(variable_list(client, input_value["variablesReference"]), "request")
    payload = named_variable(variable_list(client, request["variablesReference"]), "payload")
    user = named_variable(variable_list(client, payload["variablesReference"]), "user")
    account = named_variable(variable_list(client, user["variablesReference"]), "account")
    user_fields = variable_list(client, user["variablesReference"])
    account_id = named_variable(variable_list(client, account["variablesReference"]), "id")
    name = named_variable(user_fields, "name")
    if account_id.get("value") != "42":
        raise RuntimeError(f"nested account id was {account_id.get('value')!r}, expected '42'")
    if str(name.get("value", "")).strip("\"'") != "sourcemapped":
        raise RuntimeError(f"nested user name was {name.get('value')!r}, expected 'sourcemapped'")


def wait_for_step(client, expected_source, after_line=None, timeout=15):
    event = client.wait_event("stopped", timeout=timeout)
    reason = event.get("body", {}).get("reason")
    if reason == "exception":
        raise RuntimeError("Node stopped with an exception while stepping")
    thread_id, frame, frame_source, line = frame_location(client, event)
    if reason != "step":
        raise RuntimeError(f"Expected a step stop, got {reason!r} at {frame}")
    if frame_source != expected_source.resolve() or line is None:
        raise RuntimeError(f"Step landed at {frame_source}:{line}, expected {expected_source}")
    if after_line is not None and line <= after_line:
        raise RuntimeError(
            f"Step landed at {frame_source}:{line}, expected a later line than {after_line}"
        )
    return thread_id, frame, line


def initialize_arguments():
    return {
        "clientID": "dotfiles-dap-integration",
        "clientName": "dotfiles DAP integration test",
        "adapterID": "pwa-node",
        "locale": "en-us",
        "linesStartAt1": True,
        "columnsStartAt1": True,
        "pathFormat": "path",
        "supportsVariableType": True,
        "supportsVariablePaging": True,
        "supportsRunInTerminalRequest": False,
        "supportsStartDebuggingRequest": True,
        "supportsProgressReporting": True,
        "supportsInvalidatedEvent": True,
        "supportsConfigurationDoneRequest": True,
    }


def initialize_and_attach(client, inspector_port, project, local_root, remote_root):
    client.request("initialize", initialize_arguments())
    attach_seq = client.send_request("attach", {
        "type": "pwa-node",
        "request": "attach",
        "name": "Attach to disposable Node inspector",
        "address": "127.0.0.1",
        "port": inspector_port,
        "cwd": str(project),
        "localRoot": str(local_root),
        "remoteRoot": remote_root,
        "sourceMaps": True,
        "skipFiles": ["<node_internals>/**"],
        "restart": True,
        "continueOnAttach": False,
        "autoAttachChildProcesses": False,
    })
    client.wait_event("initialized", timeout=15)
    client.request("configurationDone", {})
    client.wait_response(attach_seq, "attach", timeout=30)


def start_child_debug_session(client, request, adapter_port):
    client.reverse_requests.append(request)
    if request.get("command") != "startDebugging":
        client._respond_to_reverse_request(request, False)
        return

    arguments = request.get("arguments", {})
    configuration = dict(arguments.get("configuration", {}))
    command = arguments.get("request", "attach")
    configuration["request"] = command
    client._respond_to_reverse_request(request, True)

    child_socket = socket.create_connection(("127.0.0.1", adapter_port), timeout=10)
    child_socket.settimeout(20)
    child = DAPClient(child_socket)
    child.reverse_request_handler = lambda reverse: start_child_debug_session(
        child, reverse, adapter_port
    )
    child.child_sessions = []
    client.child_sessions.append(child)
    child.request("initialize", initialize_arguments())
    attach_seq = child.send_request(command, configuration)
    child.wait_event("initialized", timeout=15)
    child.request("configurationDone", {})
    child.wait_response(attach_seq, command, timeout=30)


def diagnostic_transcript(client):
    commands = {"initialize", "attach", "setBreakpoints", "configurationDone", "continue"}
    result = []
    for message in client.transcript:
        if message.get("type") in ("request", "response") and message.get("command") in commands:
            result.append(message)
        elif message.get("event") in ("initialized", "stopped", "breakpoint"):
            result.append(message)
        elif message.get("event") == "loadedSource":
            source = message.get("body", {}).get("source", {})
            if source.get("path", "").endswith(("app.ts", "app.js")):
                result.append(message)
    return result


def run_scenario(*, node, adapter, project, source, scenario, docker=None):
    inspector_port = 9229 if docker else free_port()
    target = None
    target_log_handle = None
    container_id = None
    adapter_process = None
    adapter_log = None
    client = None
    target_log = project.parent / f"{scenario}-target.log"
    dap_log_path = project.parent / f"{scenario}-adapter.log"

    try:
        if docker:
            host_port = free_port()
            inspector_port = 9229
            name = f"dotfiles-dap-{os.getpid()}-{int(time.time())}"
            run = subprocess.run(
                [
                    docker, "run", "--detach", "--rm", "--name", name,
                    "--publish", f"127.0.0.1:{host_port}:9229",
                    "--volume", f"{project}:{REMOTE_ROOT}:ro",
                    "--workdir", REMOTE_ROOT,
                    DOCKER_IMAGE,
                    "node", "--inspect-brk=0.0.0.0:9229", f"{REMOTE_ROOT}/dist/app.js",
                ],
                text=True,
                capture_output=True,
                timeout=30,
            )
            if run.returncode != 0:
                raise RuntimeError(f"docker run failed: {run.stderr.strip()}")
            container_id = run.stdout.strip()
            inspector_port = host_port
            wait_for_tcp("127.0.0.1", inspector_port, timeout=30, description="Docker Node inspector")
        else:
            target_log_handle = target_log.open("w", encoding="utf-8")
            target = subprocess.Popen(
                [node, f"--inspect-brk=127.0.0.1:{inspector_port}", str(project / "dist/app.js")],
                cwd=project,
                stdin=subprocess.DEVNULL,
                stdout=target_log_handle,
                stderr=subprocess.STDOUT,
            )
            wait_for_tcp(
                "127.0.0.1", inspector_port, process=target, timeout=15,
                description="Node inspector",
            )

        adapter_process, dap_port, adapter_log = start_adapter(
            node, adapter, dap_log_path
        )
        try:
            dap_socket = socket.create_connection(("127.0.0.1", dap_port), timeout=10)
        except OSError as error:
            raise RuntimeError(f"could not connect to js-debug DAP server: {error}") from error
        dap_socket.settimeout(20)
        client = DAPClient(dap_socket)
        client.child_sessions = []
        client.reverse_request_handler = lambda request: start_child_debug_session(
            client, request, dap_port
        )
        initialize_and_attach(
            client,
            inspector_port,
            project,
            project,
            REMOTE_ROOT if docker else str(project),
        )
        session = client.wait_for_child_session()
        initial_stop = session.wait_event("stopped", timeout=20)
        initial_thread = initial_stop.get("body", {}).get("threadId")
        if initial_thread is None:
            raise RuntimeError(f"initial stopped event has no threadId: {initial_stop}")
        loaded = session.request("loadedSources", {})
        sources = require_response_body(loaded, "loadedSources").get("sources", [])
        if not any(item.get("path") == str(source) for item in sources):
            paths = [item.get("path") for item in sources]
            raise RuntimeError(f"TypeScript source was not loaded through the sourcemap: {paths}")
        breakpoint = session.request("setBreakpoints", {
            "source": {"name": source.name, "path": str(source)},
            "breakpoints": [{"line": BREAKPOINT_LINE}],
            "sourceModified": False,
        })
        breakpoints = require_response_body(breakpoint, "setBreakpoints").get("breakpoints", [])
        if len(breakpoints) != 1 or not breakpoints[0].get("verified"):
            raise RuntimeError(f"source-mapped breakpoint was not verified: {breakpoints}")
        session.request("continue", {"threadId": initial_thread, "singleThread": False})

        thread_id, frame = wait_for_breakpoint(session, source)
        if normalized_source(frame) != source.resolve() or frame.get("line") != BREAKPOINT_LINE:
            raise RuntimeError(f"source-mapped breakpoint landed at the wrong location: {frame}")
        if "service" not in frame.get("name", ""):
            raise RuntimeError(f"breakpoint did not stop in the service function: {frame}")
        assert_nested_input(session, frame)

        session.request("stepIn", {"threadId": thread_id})
        thread_id, frame, line = wait_for_step(session, source)
        if line != STEP_IN_LINE or "mapping" not in frame.get("name", ""):
            raise RuntimeError(f"step into did not enter mapping at line {STEP_IN_LINE}: {frame}")

        session.request("next", {"threadId": thread_id, "granularity": "line"})
        thread_id, frame, line = wait_for_step(session, source, STEP_IN_LINE)
        if line != STEP_OVER_LINE or "mapping" not in frame.get("name", ""):
            raise RuntimeError(f"step over stopped at the wrong mapped line: {frame}")

        session.request("stepOut", {"threadId": thread_id})
        thread_id, frame, line = wait_for_step(session, source, STEP_OVER_LINE)
        if "service" not in frame.get("name", ""):
            raise RuntimeError(f"step out did not return to the service function: {frame}")
        session.request("disconnect", {
            "restart": False,
            "terminateDebuggee": False,
            "suspendDebuggee": False,
        })
        session.close()
        client.request("disconnect", {
            "restart": False,
            "terminateDebuggee": False,
            "suspendDebuggee": False,
        })
        client.close()
        client = None
        time.sleep(0.2)
        if docker:
            running = subprocess.run(
                [docker, "inspect", "--format", "{{.State.Running}}", container_id],
                text=True,
                capture_output=True,
                timeout=10,
            )
            if running.returncode != 0 or running.stdout.strip() != "true":
                raise RuntimeError("disconnect terminated the Node process in Docker")
        elif target.poll() is not None:
            raise RuntimeError("disconnect terminated the Node inspector process")

        print(f"{scenario}: source breakpoint, variables, stepping, and detach passed")
    except Exception:
        if client:
            print(
                "--- DAP transcript ---\n" + json.dumps(diagnostic_transcript(client), indent=2),
                file=sys.stderr,
            )
            for child in getattr(client, "child_sessions", []):
                print(
                    "--- child DAP transcript ---\n"
                    + json.dumps(diagnostic_transcript(child), indent=2),
                    file=sys.stderr,
                )
        for log_path in (target_log, dap_log_path):
            if log_path.is_file():
                content = log_path.read_text(errors="replace").strip()
                if content:
                    print(f"--- {log_path.name} ---\n{content}", file=sys.stderr)
        raise
    finally:
        if client:
            client.close()
        if adapter_process and adapter_process.poll() is None:
            adapter_process.terminate()
            try:
                adapter_process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                adapter_process.kill()
                adapter_process.wait(timeout=5)
        if adapter_log:
            adapter_log.close()
        if target and target.poll() is None:
            target.terminate()
            try:
                target.wait(timeout=5)
            except subprocess.TimeoutExpired:
                target.kill()
                target.wait(timeout=5)
        if target_log_handle:
            target_log_handle.close()
        if container_id and docker:
            subprocess.run(
                [docker, "stop", container_id], text=True, capture_output=True, timeout=20
            )


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--adapter",
        help="path to vscode-js-debug src/dapDebugServer.js (overrides JS_DEBUG_ADAPTER)",
    )
    parser.add_argument(
        "--install-typescript",
        action="store_true",
        help=f"explicitly npm-install TypeScript {TYPESCRIPT_VERSION} in the temporary fixture",
    )
    parser.add_argument(
        "--docker",
        action="store_true",
        help=f"also test source mapping with remoteRoot {REMOTE_ROOT} using a local {DOCKER_IMAGE} image",
    )
    return parser.parse_args()


def main():
    args = parse_args()
    node = shutil.which("node")
    if not node:
        print("SKIP: Node.js is not installed")
        return 0

    explicit_adapter = args.adapter or os.environ.get("JS_DEBUG_ADAPTER")
    adapter = Path(explicit_adapter).expanduser() if explicit_adapter else DEFAULT_ADAPTER
    if not adapter.is_file():
        if explicit_adapter:
            raise RuntimeError(f"configured vscode-js-debug entrypoint does not exist: {adapter}")
        print(
            "SKIP: vscode-js-debug is not installed at the default path; pass --adapter "
            "or set JS_DEBUG_ADAPTER to its dapDebugServer.js entrypoint"
        )
        return 0

    with tempfile.TemporaryDirectory(prefix="dotfiles-dap-node-") as directory:
        temp_root = Path(directory).resolve()
        tsc = install_tsc(temp_root) if args.install_typescript else find_tsc()
        if not tsc:
            print(
                "SKIP: TypeScript tsc is not installed; pass --install-typescript to "
                "explicitly install a pinned compiler in the temporary directory"
            )
            return 0

        project = temp_root / "fixture"
        source = compile_fixture(project, tsc)
        run_scenario(
            node=node,
            adapter=adapter,
            project=project,
            source=source,
            scenario="local",
        )

        if args.docker:
            docker, reason = docker_prerequisite()
            if reason:
                print(f"Docker scenario skipped: {reason}")
            else:
                run_scenario(
                    node=node,
                    adapter=adapter,
                    project=project,
                    source=source,
                    scenario="docker-remoteRoot",
                    docker=docker,
                )
        else:
            print("Docker scenario skipped: pass --docker to opt in (no image is pulled)")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as error:
        print(f"FAIL: {error}", file=sys.stderr)
        sys.exit(1)
