"""Optional real-server test: python3 tests/typescript-lsp.py

Requires Neovim, Node.js, npm, and access to the npm registry. All packages,
workspace files, and Neovim state stay in a disposable temporary directory.
"""

import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

LSP_TEST = r"""
local fixture = vim.json.decode(table.concat(vim.fn.readfile(vim.env.TS_TEST_FIXTURE), "\n"))
local typescript = dofile(fixture.config)
typescript.setup()
local clients = {}

for _, project in ipairs(fixture.projects) do
  local config = typescript.config()
  config.name = "ts_ls"
  config.root_dir = project.root
  assert(vim.deep_equal(config.cmd, { fixture.server, "--stdio" }), vim.inspect(config.cmd))

  local initialization_options
  config.before_init = function(params)
    initialization_options = params.initializationOptions
  end
  local buffer = vim.fn.bufadd(project.root .. "/main.ts")
  vim.fn.bufload(buffer)
  local id = assert(vim.lsp.start(config, { bufnr = buffer }))
  assert(not clients[id], project.name .. " reused another project's client")
  local client = assert(vim.lsp.get_client_by_id(id))
  clients[id] = { client = client, project = project, buffer = buffer }

  assert(vim.wait(15000, function()
    return client.initialized and client._typescript_version ~= nil
  end), project.name .. " did not receive $/typescriptVersion")
  assert(vim.wait(5000, function()
    return client._typescript_sdk_path ~= nil
  end), project.name .. " did not capture an SDK path from the server log")
  local options = assert(initialization_options, project.name .. " sent no initializationOptions")
  local tsserver = assert(options.tsserver, project.name .. " sent no tsserver options")
  assert(tsserver.fallbackPath == fixture.sdk, vim.inspect(tsserver))
  assert(tsserver.path == nil, vim.inspect(tsserver))
end

-- Run the command with all clients live to catch cross-client notification state.
local notifications = {}
local notify = vim.notify
vim.notify = function(message, level)
  notifications[#notifications + 1] = { message, level }
end
for _, entry in pairs(clients) do
  local client, project = entry.client, entry.project
  notifications = {}
  vim.api.nvim_buf_call(entry.buffer, function() vim.cmd.TSVersion() end)
  local expected = table.concat({
    "TypeScript (client " .. client.id .. ")",
    "Version: " .. project.version,
    "Source: " .. project.source,
    "SDK: " .. project.sdk,
    "Workspace: " .. project.root,
  }, "\n")
  assert(vim.deep_equal(notifications, { { expected, vim.log.levels.INFO } }),
    project.name .. ": expected :TSVersion to report\n" .. expected .. "\nGot " .. vim.inspect(notifications))
  print(project.name .. ": " .. project.version .. " (" .. project.source .. "), client " .. client.id)
end
vim.notify = notify
for _, entry in pairs(clients) do
  entry.client:stop()
end
assert(vim.wait(5000, function()
  return #vim.lsp.get_clients({ name = "ts_ls" }) == 0
end), "TypeScript language servers did not shut down")
"""


def npm_install(prefix, env, *packages, global_install=False):
    command = ["npm", "install", "--prefix", str(prefix), "--no-audit", "--no-fund",
               "--ignore-scripts", "--no-package-lock", "--no-save"]
    if global_install:
        command.append("--global")
    subprocess.run([*command, *packages], cwd=prefix, env=env, check=True, timeout=120)


def package_version(modules, name):
    return json.loads((modules / name / "package.json").read_text())["version"]


def main():
    with tempfile.TemporaryDirectory(prefix="dotfiles-typescript-lsp-") as directory:
        fixture = Path(directory).resolve()
        home = fixture / "home"
        prefix = home / ".local"
        prefix.mkdir(parents=True)
        env = dict(os.environ, HOME=str(home), npm_config_cache=str(fixture / "npm-cache"))
        for name in ("CACHE", "CONFIG", "DATA", "STATE"):
            env[f"XDG_{name}_HOME"] = str(fixture / name.lower())

        npm_install(prefix, env, "typescript-language-server@5.3.0", "typescript@^5", global_install=True)
        modules = prefix / "lib" / "node_modules"
        assert package_version(modules, "typescript-language-server") == "5.3.0"
        fallback_version = package_version(modules, "typescript")
        fallback_sdk = modules / "typescript/lib/tsserver.js"
        assert fallback_version.startswith("5."), fallback_version

        projects = []
        for name, spec, major in (
            ("workspace5", "5.8.3", "5."),
            ("workspace6", "^6", "6."),
            ("fallback5", None, "5."),
        ):
            root = fixture / name
            root.mkdir()
            (root / "package.json").write_text(json.dumps({"name": name, "private": True}))
            (root / "tsconfig.json").write_text("{}\n")
            (root / "main.ts").write_text('const message: string = "hello";\n')
            if spec:
                npm_install(root, env, f"typescript@{spec}")
                workspace_modules = root / "node_modules"
                version = package_version(workspace_modules, "typescript")
                sdk = workspace_modules / "typescript/lib/tsserver.js"
            else:
                assert not (root / "node_modules").exists()
                version = fallback_version
                sdk = fallback_sdk
            assert version.startswith(major), version
            projects.append({
                "name": name, "root": str(root), "version": version, "sdk": str(sdk),
                "source": "workspace" if spec else "user-setting",
            })

        descriptor = fixture / "fixture.json"
        descriptor.write_text(json.dumps({
            "config": str(ROOT / "nvim/lua/config/typescript.lua"),
            "server": str(prefix / "bin/typescript-language-server"),
            "sdk": str(fallback_sdk),
            "projects": projects,
        }))
        test = fixture / "test.lua"
        test.write_text(LSP_TEST)
        subprocess.run(
            ["nvim", "--headless", "-u", "NONE", "-i", "NONE", "-l", str(test)],
            cwd=fixture, env=dict(env, TS_TEST_FIXTURE=str(descriptor)), check=True, timeout=70,
        )
    print("TypeScript LSP integration test passed.")


if __name__ == "__main__":
    main()
