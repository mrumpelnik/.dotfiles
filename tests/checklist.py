"""Exercise the Bash checklists in a PTY without using the real home."""

import errno
import os
from pathlib import Path
import pty
import select
import shutil
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]


def run(installer, env, interactions):
    master, slave = pty.openpty()
    process = subprocess.Popen(
        [installer], stdin=slave, stdout=slave, stderr=slave, env=env
    )
    os.close(slave)
    output = b""
    offset = 0

    def receive():
        try:
            return os.read(master, 4096)
        except OSError as exc:
            if exc.errno != errno.EIO:
                raise
            return b""  # End of the PTY on Linux.

    try:
        for prompt, answer in interactions:
            deadline = time.monotonic() + 10
            while True:
                found = output.find(prompt, offset)
                if found != -1:
                    offset = found + len(prompt)
                    break
                ready, _, _ = select.select([master], [], [], max(0, deadline - time.monotonic()))
                data = receive() if ready else b""
                assert data, (prompt, output.decode(errors="replace"))
                output += data
            os.write(master, answer + b"\n")
        assert process.wait(timeout=10) == 0, output.decode(errors="replace")
        while select.select([master], [], [], 0)[0]:
            data = receive()
            if not data:
                break
            output += data
        return output.decode(errors="replace")
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()
        os.close(master)


with tempfile.TemporaryDirectory() as directory:
    fixture = Path(directory)
    home = fixture / "home"
    bin_dir = fixture / "bin"
    home.mkdir()
    bin_dir.mkdir()
    shutil.copy2(ROOT / "install.sh", fixture)
    for name in ("scripts", "ghostty"):
        shutil.copytree(ROOT / name, fixture / name)
    for name, result in (("uname", "echo Darwin"), ("brew", "exit 90"),
                         ("fc-list", "echo 'CommitMono Nerd Font'")):
        mock = bin_dir / name
        mock.write_text("#!/bin/sh\n" + result + "\n")
        mock.chmod(0o755)
    env = dict(os.environ, HOME=str(home), PATH=f"{bin_dir}:/usr/bin:/bin")
    install = fixture / "install.sh"
    result = run(install, env, [
        (b"Enter numbers", b"10 10"),
        (b"Enter unique numbers", b"99"),
        (b"Enter unique numbers", b"10"),
        (b"Apply this plan?", b"y"),
        (b"Save these as defaults", b"y"),
    ])
    assert "[x] ghostty" in result and "[ ] workmux" in result and "[ ] lig" in result
    assert (fixture / ".install.local.conf").read_text() == "ghostty\n"
    result = run(install, env, [(b"Enter numbers", b""), (b"Apply this plan?", b"n")])
    assert "[ ] nvim" in result and "[x] ghostty" in result
    assert "Configuration components:\r\n  ghostty" in result
    assert "Installed Ghostty" not in result
    ghostty = home / "Library/Application Support/com.mitchellh.ghostty/config.ghostty"
    assert ghostty.readlink() == fixture / "ghostty/config.ghostty"

print("Checklist PTY tests passed.")
