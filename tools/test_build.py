"""Check the native build and launcher commands in an isolated project copy."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


PROJECT = Path(__file__).resolve().parents[1]
DESIGNS = ("design", "design2", "design3", "design4")
PROBE = """\
import json
import os
from pathlib import Path
import sys

tool, *args = sys.argv[1:]
with open(os.environ["TETRIS_CALLS"], "a", encoding="utf-8") as log:
    print(json.dumps([tool, Path.cwd().name, *args]), file=log)
if tool == "mads":
    if args[0] == os.environ.get("TETRIS_FAIL_SOURCE"):
        sys.exit(7)
    for arg in args[1:]:
        Path(arg[3:]).touch()
elif tool == "emulator":
    if not Path(args[-1]).is_file():
        sys.exit(3)
    sys.exit(int(os.environ.get("TETRIS_EMULATOR_STATUS", "0")))
else:
    sys.exit(int(os.environ.get("TETRIS_TEST_STATUS", "0")))
"""


class BuildTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="tetris build ")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.project = self.root / "game project"
        self.design = self.project / "design"
        self.design.mkdir(parents=True)
        for name in ("Makefile", "make.bat", "run.bat", "design/make.bat"):
            shutil.copyfile(PROJECT / name, self.project / name)

        self.bin = self.root / "tools with spaces"
        self.bin.mkdir()
        (self.bin / "probe.py").write_text(PROBE, encoding="utf-8")
        self.log = self.root / "calls.jsonl"
        self.env = dict(os.environ, TETRIS_CALLS=str(self.log),
                        TETRIS_PROBE=str(self.bin / "probe.py"),
                        TETRIS_PYTHON=sys.executable,
                        PATH=str(self.bin) + os.pathsep + os.environ.get("PATH", ""))
        self.env.update(TETRIS_FAIL_SOURCE="", TETRIS_TEST_STATUS="0", TETRIS_EMULATOR_STATUS="0")
        # A parent make test may export its own flags or command-line overrides.
        for key in ("MAKEFLAGS", "GNUMAKEFLAGS", "MAKEOVERRIDES", "MFLAGS", "MAKELEVEL", "EMUFLAGS"):
            self.env.pop(key, None)
        self.mads = self.make_probe("mads", "mads")
        self.emulator = self.make_probe("My Atari Emulator", "emulator")
        self.python = self.make_probe("Test Python", "python")

    def make_probe(self, filename, tool):
        if os.name == "nt":
            path = self.bin / (filename + ".cmd")
            path.write_text(f'@echo off\n"%TETRIS_PYTHON%" "%TETRIS_PROBE%" {tool} %*\n'
                            'exit /b %errorlevel%\n', encoding="ascii")
        else:
            path = self.bin / filename
            path.write_text(f'#!/bin/sh\nexec "$TETRIS_PYTHON" "$TETRIS_PROBE" {tool} "$@"\n',
                            encoding="ascii")
            path.chmod(0o755)
        return path

    def invoke(self, target="", **env):
        self.log.write_text("", encoding="utf-8")
        if os.name == "nt":
            script = {"": "make.bat", "game": "make.bat", "designs": "design/make.bat",
                      "run": "run.bat"}[target]
            argument = " game" if target == "game" else ""
            # cmd.exe parses the outer quotes itself when /s /c is used.
            command = f'cmd.exe /d /s /c ""{self.project / script}"{argument}"'
            env.setdefault("ATARI_EMULATOR", str(self.emulator))
        else:
            make = shutil.which("gmake") or "make"
            command = [make, "-C", str(self.project), f"MADS={self.mads}",
                       f"EMULATOR={self.emulator}", f"PYTHON={self.python}"]
            if target:
                command.append(target)
        result = subprocess.run(command, cwd=self.root, env={**self.env, **env},
                                capture_output=True, text=True)
        calls = [json.loads(line) for line in self.log.read_text(encoding="utf-8").splitlines()]
        return result, calls

    @property
    def game_call(self):
        return ["mads", self.project.name, "tetris.asm", "-o:tetris.xex", "-t:tetris.lab"]

    @property
    def design_calls(self):
        return [["mads", "design", f"{name}.asm", f"-o:{name}.xex"] for name in DESIGNS]

    def test_default_and_game_targets(self):
        for target in ("", "game"):
            with self.subTest(target=target):
                result, calls = self.invoke(target)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(calls, [self.game_call])
                for name in ("tetris.xex", "tetris.lab"):
                    self.assertTrue((self.project / name).is_file())

    def test_four_designs(self):
        result, calls = self.invoke("designs")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(calls, self.design_calls)
        for name in DESIGNS:
            self.assertTrue((self.design / f"{name}.xex").is_file())

    def test_first_assembler_failure_stops_the_build(self):
        for target, expected in (("", [self.game_call]), ("game", [self.game_call]),
                                 ("designs", self.design_calls)):
            for index, call in enumerate(expected):
                with self.subTest(target=target, source=call[2]):
                    result, calls = self.invoke(target, TETRIS_FAIL_SOURCE=call[2])
                    self.assertNotEqual(result.returncode, 0)
                    self.assertEqual(calls, expected[:index + 1])

    def test_run_builds_and_passes_the_xex_to_the_emulator(self):
        result, calls = self.invoke("run")
        self.assertEqual(result.returncode, 0, result.stderr)
        if os.name == "nt":
            expected = ["emulator", self.root.name, str(self.project / "tetris.xex")]
        else:
            expected = ["emulator", self.project.name, "-xl", "-pal", "-nobasic", "-run", "tetris.xex"]
        self.assertEqual(calls, [self.game_call, expected])

    def test_emulator_failure_is_reported(self):
        result, calls = self.invoke("run", TETRIS_EMULATOR_STATUS="23")
        self.assertEqual(len(calls), 2)
        if os.name == "nt":
            self.assertEqual(result.returncode, 23)
        else:
            self.assertNotEqual(result.returncode, 0)

    def test_failed_build_prevents_launch_even_with_an_old_xex(self):
        (self.project / "tetris.xex").touch()
        result, calls = self.invoke("run", TETRIS_FAIL_SOURCE="tetris.asm")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(calls, [self.game_call])

    if os.name == "nt":
        def test_native_emulator_path_and_default(self):
            # more.com is a native Windows executable that prints its file argument.
            # A one-line XEX stand-in lets us verify exactly which file was opened.
            more = Path(os.environ["SystemRoot"]) / "System32" / "more.com"
            configured = self.bin / "My Atari Emulator.exe"
            shutil.copyfile(more, configured)
            shutil.copyfile(more, self.bin / "Altirra64.exe")
            (self.project / "tetris.xex").write_text("ATARI-LAUNCH-OK\n", encoding="ascii")
            for setting in (str(configured), ""):
                with self.subTest(emulator=setting):
                    result, calls = self.invoke("run", ATARI_EMULATOR=setting)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(calls, [self.game_call])
                    self.assertIn("ATARI-LAUNCH-OK", result.stdout)

    else:
        def test_make_test_builds_before_running_the_suite(self):
            for status in ("0", "9"):
                with self.subTest(suite_status=status):
                    result, calls = self.invoke("test", TETRIS_TEST_STATUS=status)
                    self.assertEqual(result.returncode == 0, status == "0")
                    self.assertEqual(calls, [self.game_call, ["python", self.project.name, "tools/run_tests.py"]])
            result, calls = self.invoke("test", TETRIS_FAIL_SOURCE="tetris.asm")
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(calls, [self.game_call])

        def test_run_accepts_custom_emulator_flags(self):
            result, calls = self.invoke("run", EMUFLAGS="-pal -run")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(calls, [self.game_call, ["emulator", self.project.name, "-pal", "-run", "tetris.xex"]])


if __name__ == "__main__":
    unittest.main()
