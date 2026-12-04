#!/usr/bin/env python3
"""Offline tests for the `git-resolute` wrapper script (Q21.6)."""

import os
import subprocess
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPTS_DIR = os.path.abspath(os.path.join(HERE, "..", "..", "scripts"))
WRAPPER = os.path.join(SCRIPTS_DIR, "git-resolute")


def run_wrapper(*args, cwd=None):
    return subprocess.run(
        ["bash", WRAPPER] + list(args),
        capture_output=True,
        text=True,
        cwd=cwd,
    )


class GitResoluteWrapperTest(unittest.TestCase):
    def test_wrapper_help_exits_zero(self):
        result = run_wrapper("--help")
        self.assertEqual(result.returncode, 0)

    def test_wrapper_resolves_side_in_temp_repo(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = os.path.join(tmp, "repo")
            os.makedirs(repo)
            subprocess.run(["git", "init", "-q", repo], check=True)
            conflicted = os.path.join(repo, "conflict.txt")
            with open(conflicted, "w", encoding="utf-8") as handle:
                handle.write("<<<<<<< HEAD\na\n=======\nb\n>>>>>>> branch\n")
            result = run_wrapper("--mode", "right", conflicted)
            self.assertEqual(result.returncode, 0)
            with open(conflicted, "r", encoding="utf-8") as handle:
                content = handle.read()
        self.assertEqual(content, "b\n")
        self.assertNotIn("<<<<<<<", content)
        self.assertNotIn("=======", content)
        self.assertNotIn(">>>>>>>", content)

    def test_wrapper_outside_repo_exits_one(self):
        with tempfile.TemporaryDirectory() as tmp:
            result = run_wrapper(cwd=tmp)
            self.assertEqual(result.returncode, 1)
            self.assertIn("not inside a git repository", result.stderr)


if __name__ == "__main__":
    unittest.main()
