#!/usr/bin/env python3
"""Exercise a Vis config in a temporary terminal with a real language server."""

import argparse
import errno
import os
import pty
import select
import shutil
import subprocess
import tempfile
import time
from pathlib import Path


def git(directory, *args):
    subprocess.run(["git", "-C", directory, *args], check=True, stdout=subprocess.DEVNULL)


def prepare_files(root):
    files = root / "files"
    files.mkdir()
    (files / "sample.lua").write_text("local result = 1\nreturn result\n")
    (files / "indent.lua").write_text("\n")
    (files / "format.lua").write_text("local n={1,2}\n")
    git(files, "init", "--quiet")
    git(files, "add", ".")
    git(files, "-c", "user.name=Vis test", "-c", "user.email=vis-test@example.invalid",
        "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null", "commit", "-qm", "fixture")
    (files / "sample.lua").write_text("local result = 2\nreturn config_test_missing_global\n")
    (root / "variant").write_text("rime-glacier")
    (root / "state" / "vis").mkdir(parents=True)
    (root / "state" / "vis" / "blame").write_text("off")
    return files


def run_vis(root, config, files, managed, plug_home):
    result = root / "results"
    env = os.environ.copy()
    env.update(TERM="xterm-256color", XDG_CONFIG_HOME=str(config.parent),
               XDG_STATE_HOME=str(root / "state"), XDG_CACHE_HOME=str(root / "cache"),
               VIS_PLUG_HOME=str(plug_home), VIS_TEST_CONFIG=str(config),
               VIS_TEST_ROOT=str(root), VIS_TEST_MANAGED="1" if managed else "0")
    env.pop("VIS_PATH", None)
    terminal, child = pty.openpty()
    try:
        vis = subprocess.Popen(["vis", "sample.lua"], cwd=files, env=env,
                               stdin=child, stdout=child, stderr=child)
    finally:
        os.close(child)

    transcript = bytearray()
    deadline = time.monotonic() + 45
    next_poll = 0
    try:
        while vis.poll() is None and time.monotonic() < deadline:
            if select.select([terminal], [], [], 0.1)[0]:
                try:
                    transcript.extend(os.read(terminal, 65536))
                except OSError as error:
                    if error.errno != errno.EIO:
                        raise
                    break
            status = result.read_text(errors="replace") if result.exists() else ""
            if status.startswith("FAIL"):
                break
            if status.startswith("READY\n") and time.monotonic() >= next_poll:
                next_poll = time.monotonic() + 0.5
                if "\nPASS\n" not in status and "\nFAIL\n" not in status:
                    os.write(terminal, b":config-test\r")
        status = result.read_text(errors="replace") if result.exists() else ""
        if not status.endswith("\nPASS\n") or vis.wait(timeout=2):
            diagnostic = transcript[-3500:].decode(errors="replace")
            raise SystemExit(f"Vis regression test failed:\n{status}\nTerminal tail:\n{diagnostic}")
        for text in ("┃", "│", "Undefined global", "\x1b[2 q"):
            if text.encode() not in transcript:
                raise SystemExit(f"Vis did not render {text!r}")
        print(status.removeprefix("READY\n"), end="")
    finally:
        if vis.poll() is None:
            vis.terminate()
            vis.wait(timeout=3)
        os.close(terminal)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("config", type=Path, help="directory containing the Vis config to test")
    parser.add_argument("--managed", action="store_true", help="also verify vis-plug checkouts")
    parser.add_argument("--plug-home", type=Path, help="use an existing vis-plug cache")
    args = parser.parse_args()
    for dependency in ("vis", "git", "lua-language-server", "stylua"):
        if not shutil.which(dependency):
            parser.error(f"{dependency} is required")

    with tempfile.TemporaryDirectory(prefix="vis-config-test-") as directory:
        root = Path(directory)
        config = root / "config" / "vis"
        shutil.copytree(args.config, config, ignore=shutil.ignore_patterns("screenshots", ".git"))
        (config / "visrc.lua").rename(config / "visrc-under-test.lua")
        shutil.copyfile(Path(__file__).with_name("check_config.lua"), config / "visrc.lua")
        files = prepare_files(root)
        run_vis(root, config, files, args.managed, args.plug_home or root / "plug")


if __name__ == "__main__":
    main()
