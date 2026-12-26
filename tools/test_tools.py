"""Exercise the command line in disposable projects. Run with python3 tools/test_tools.py."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class Tools(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.queue = self.root / "tickets"
        (self.queue / "history").mkdir(parents=True)
        (self.root / "tools").mkdir()
        for name in ("ticket", "game-test", "horde-baseline"):
            shutil.copy(Path(__file__).with_name(name), self.root / "tools")

    def cli(self, *args, ok=True, tool="ticket", body=""):
        result = subprocess.run([self.root / "tools" / tool, *args], input=body,
                                capture_output=True, text=True)
        self.assertEqual(result.returncode == 0, ok, result.stdout + result.stderr)
        if not ok:
            self.assertNotIn("Traceback", result.stderr)
        return result.stdout + result.stderr

    def test_queue(self):
        self.cli("new", "Parent", "--type", "epic", "--blockers", "choose a map")
        self.cli("new", "First", "--epic", "KB-1")
        self.cli("new", "Second", "--depends-on", "KB-2")
        self.assertEqual(self.cli("next").strip(), "None")
        self.cli("update", "KB-1", "--depends-on", "KB-3", ok=False)
        self.cli("update", "KB-1", "--blockers")
        self.assertIn("First", self.cli("next"))
        self.cli("close", "KB-1", "--confirmed", "--note", "premature", ok=False)
        self.cli("update", "KB-2", "--body", "-", body="## Verification\n**Awaiting user validation.**")
        self.assertEqual(self.cli("next").strip(), "None")
        self.cli("close", "KB-2", "--confirmed", "--note", "accepted")
        self.assertFalse(os.path.lexists(self.queue / "KB-2.md"))
        self.assertIn("Second", self.cli("next"))
        self.cli("close", "KB-1", "--confirmed", "--note", "accepted")
        self.cli("reopen", "KB-2", "--user-requested", "--note", "retry", ok=False)
        self.cli("reopen", "KB-1", "--note", "retry", ok=False)
        for key in ("KB-1", "KB-2"):
            self.cli("reopen", key, "--user-requested", "--note", "retry")
        self.assertIn("First", self.cli("next"))
        self.assertIn("accepted", self.cli("show", "KB-2"))
        self.cli("validate")

    def test_list_epics(self):
        self.assertEqual(self.cli("list", "--epics").strip(), "None")
        self.cli("new", "Open epic", "--type", "epic")
        self.cli("new", "Child", "--epic", "KB-1")
        self.cli("new", "Standalone")
        self.cli("new", "Closed epic", "--type", "epic")
        self.cli("close", "KB-4", "--confirmed", "--note", "accepted")

        opened = self.cli("list", "--epics")
        self.assertEqual([row.split()[0] for row in opened.splitlines()], ["KB-1"])
        self.assertIn("1 open, 0 Done, 0 Abandoned", opened)
        history = self.cli("list", "--epics", "--all")
        self.assertEqual([row.split()[0] for row in history.splitlines()], ["KB-1", "KB-4"])
        self.assertIn("Closed epic", history)
        self.assertIn("Child", self.cli("list"))
        self.assertIn("Standalone", self.cli("list"))

        self.cli("close", "KB-2", "--confirmed", "--note", "accepted")
        self.cli("close", "KB-1", "--confirmed", "--note", "accepted")
        self.assertEqual(self.cli("list", "--epics").strip(), "None")

    def test_search_and_conflicts(self):
        self.cli("new", "Origin")
        self.cli("new", "Actual", "--body", "-", body="See [KB-1](KB-1.md)")
        self.cli("new", "Other", "--body", "-", body="See KB-10")
        self.cli("close", "KB-2", "--abandoned", "--note", "dropped")
        hits = self.cli("search", "kb-1", "--refs")
        self.assertIn("Actual", hits)
        self.assertNotIn("Origin", hits)
        self.assertNotIn("Other", hits)
        link = self.queue / "KB-1.md"
        link.unlink()
        link.symlink_to("history/KB-2.md")
        self.cli("close", "KB-1", "--confirmed", "--note", "ok", ok=False)
        self.assertEqual(os.readlink(link), "history/KB-2.md")

    def test_abandonment(self):
        self.cli("new", "Old plan")
        self.cli("new", "Dependent", "--depends-on", "KB-1")
        self.cli("close", "KB-1", "--abandoned", "--note", "cancelled")
        self.assertEqual(self.cli("next").strip(), "None")
        self.assertIn("KB-1", self.cli("list"))
        self.cli("update", "KB-2", "--blockers")
        self.assertIn("Dependent", self.cli("next"))

    def test_review(self):
        source = self.root / "design/test.md"
        source.parent.mkdir()
        source.write_text("one")
        self.cli("new", "Review", "--reviewed", "design/test.md")
        source.write_text("two")
        self.assertIn("CHANGED", self.cli("check", "KB-1"))
        source.unlink()
        self.assertIn("UNAVAILABLE", self.cli("check", "KB-1"))

    def test_engine_errors(self):
        tests = self.root / "game/tests"
        tests.mkdir(parents=True)
        (tests / "example.gd").write_text("extends SceneTree\n")
        (tests / "preview.gd").write_text("extends Node2D\n")
        (tests / "support").mkdir()
        (tests / "support/process.gd").write_text("extends SceneTree\n")
        engine = self.root / "engine"
        engine.write_text('#!/bin/sh\ncase "$*" in *--script*) echo "SCRIPT ERROR: broken";; esac\n')
        engine.chmod(0o755)
        self.assertEqual(self.cli("--list", tool="game-test").strip(), "example")
        self.cli("typo", tool="game-test", ok=False)
        result = self.cli("--godot", engine, "--clean", tool="game-test", ok=False)
        self.assertIn("0/1", result)
        self.assertIn("broken", result)

    def test_baseline_failures(self):
        result = self.cli("--enemies", "0", tool="horde-baseline", ok=False)
        self.assertIn("enemies must be", result)
        engine = self.root / "engine"
        engine.write_text('#!/bin/sh\ncase "$*" in *--version*) echo "4.7.fake";; esac\n')
        engine.chmod(0o755)
        result = self.cli("--godot", engine, tool="horde-baseline", ok=False)
        self.assertIn("Godot 4.8 required", result)
        engine.write_text('#!/bin/sh\ncase "$*" in *--version*) echo "4.8.fake";; '
                          '*--script*) echo "SCRIPT ERROR: broken";; esac\n')
        result = self.cli("--godot", engine, tool="horde-baseline", ok=False)
        self.assertIn("measurement failed", result)
        self.assertIn("broken", result)
        engine.write_text('#!/bin/sh\ncase "$*" in *--version*) echo "4.8.fake";; esac\n')
        result = self.cli("--godot", engine, tool="horde-baseline", ok=False)
        self.assertIn("Missing benchmark report", result)


if __name__ == "__main__":
    unittest.main()
