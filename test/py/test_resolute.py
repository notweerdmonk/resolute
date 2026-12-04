#!/usr/bin/env python3
"""Offline unit tests for scripts/resolute.py (Q21)."""

import importlib.util
import os
import subprocess
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
MODULE_PATH = os.path.join(HERE, "..", "..", "scripts", "resolute.py")

spec = importlib.util.spec_from_file_location("resolute", MODULE_PATH)
resolute = importlib.util.module_from_spec(spec)
spec.loader.exec_module(resolute)


class ResolveFileTest(unittest.TestCase):
    def test_outside_git_repo_reports_error(self):
        with tempfile.TemporaryDirectory() as tmp:
            target = os.path.join(tmp, "plain.txt")
            with open(target, "w", encoding="utf-8") as handle:
                handle.write("hello\n")
            new_lines, error = resolute.resolve_file(target, "ai", "", resolute.DEFAULTS)
        self.assertIsNone(new_lines)
        self.assertIn("not inside a git repository", error)

    def test_side_mode_resolves_without_backend(self):
        lines = ["<<<<<<< HEAD", "a", "=======", "b", ">>>>>>> branch", "tail"]
        new_lines = resolute.resolve_side(lines, {"start": 0, "separator": 2, "end": 4, "has_base": False}, "right")
        self.assertEqual(new_lines, ["b", "tail"])
        new_lines = resolute.resolve_side(lines, {"start": 0, "separator": 2, "end": 4, "has_base": False}, "left")
        self.assertEqual(new_lines, ["a", "tail"])

    def test_ai_mode_uses_fake_backend(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = os.path.join(tmp, "repo")
            os.makedirs(repo)
            subprocess.run(["git", "init", "-q", repo], check=True)
            conflicted = os.path.join(repo, "conflict.txt")
            with open(conflicted, "w", encoding="utf-8") as handle:
                handle.write("<<<<<<< HEAD\na\n=======\nb\n>>>>>>> branch\n")
            settings = dict(resolute.DEFAULTS)
            settings["backend"] = "sh -c 'echo resolved-content'"
            new_lines, error = resolute.resolve_file(conflicted, "ai", "", settings)
        self.assertIsNone(error)
        self.assertEqual(new_lines, ["resolved-content"])

    def test_ai_backend_response_with_markers_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = os.path.join(tmp, "repo")
            os.makedirs(repo)
            subprocess.run(["git", "init", "-q", repo], check=True)
            conflicted = os.path.join(repo, "conflict.txt")
            with open(conflicted, "w", encoding="utf-8") as handle:
                handle.write("<<<<<<< HEAD\na\n=======\nb\n>>>>>>> branch\n")
            settings = dict(resolute.DEFAULTS)
            settings["backend"] = "sh -c 'echo \"<<<<<<< HEAD\"'"
            new_lines, error = resolute.resolve_file(conflicted, "ai", "", settings)
        self.assertIsNotNone(error)
        self.assertIn("conflict markers", error)
        self.assertIsNone(new_lines)

    def test_ai_backend_empty_response_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = os.path.join(tmp, "repo")
            os.makedirs(repo)
            subprocess.run(["git", "init", "-q", repo], check=True)
            conflicted = os.path.join(repo, "conflict.txt")
            with open(conflicted, "w", encoding="utf-8") as handle:
                handle.write("<<<<<<< HEAD\na\n=======\nb\n>>>>>>> branch\n")
            settings = dict(resolute.DEFAULTS)
            settings["backend"] = "sh -c 'true'"
            new_lines, error = resolute.resolve_file(conflicted, "ai", "", settings)
        self.assertIsNotNone(error)
        self.assertIn("empty", error)
        self.assertIsNone(new_lines)

    def test_ai_mode_splices_replacement_around_block(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = os.path.join(tmp, "repo")
            os.makedirs(repo)
            subprocess.run(["git", "init", "-q", repo], check=True)
            conflicted = os.path.join(repo, "conflict.txt")
            with open(conflicted, "w", encoding="utf-8") as handle:
                handle.write("context-before\n<<<<<<< HEAD\na\n=======\nb\n>>>>>>> branch\ncontext-after\n")
            settings = dict(resolute.DEFAULTS)
            settings["backend"] = "sh -c 'echo X'"
            new_lines, error = resolute.resolve_file(conflicted, "ai", "", settings)
        self.assertIsNone(error)
        self.assertEqual(new_lines, ["context-before", "X", "context-after"])

    def test_ai_mode_resolves_multiple_blocks_bottom_up(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = os.path.join(tmp, "repo")
            os.makedirs(repo)
            subprocess.run(["git", "init", "-q", repo], check=True)
            conflicted = os.path.join(repo, "conflict.txt")
            with open(conflicted, "w", encoding="utf-8") as handle:
                handle.write("<<<<<<< HEAD\na\n=======\nb\n>>>>>>> f1\nmid\n<<<<<<< HEAD2\nc\n=======\nd\n>>>>>>> f2\n")
            settings = dict(resolute.DEFAULTS)
            settings["backend"] = "sh -c 'echo X'"
            new_lines, error = resolute.resolve_file(conflicted, "ai", "", settings)
        self.assertIsNone(error)
        self.assertEqual(new_lines, ["X", "mid", "X"])


class LoadConfigTest(unittest.TestCase):
    def test_repo_file_supplies_mode(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = os.path.join(tmp, "repo")
            os.makedirs(repo)
            subprocess.run(["git", "init", "-q", repo], check=True)
            with open(os.path.join(repo, ".resoluterc"), "w", encoding="utf-8") as handle:
                handle.write("[resolute]\nmode = left\n")
            config = resolute.load_config(repo, {})
        self.assertEqual(config["mode"], "left")

    def test_cli_overrides_repo_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = os.path.join(tmp, "repo")
            os.makedirs(repo)
            subprocess.run(["git", "init", "-q", repo], check=True)
            with open(os.path.join(repo, ".resoluterc"), "w", encoding="utf-8") as handle:
                handle.write("[resolute]\nmode = left\n")
            config = resolute.load_config(repo, {"mode": "ai"})
        self.assertEqual(config["mode"], "ai")

    def test_git_local_dash_form_keys_resolve(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = os.path.join(tmp, "repo")
            os.makedirs(repo)
            subprocess.run(["git", "init", "-q", repo], check=True)
            subprocess.run(["git", "-C", repo, "config", "--local", "resolute.api-key", "test-key-value"], check=True)
            subprocess.run(["git", "-C", repo, "config", "--local", "resolute.endpoint", "https://example.test/v1"], check=True)
            config = resolute.load_config(repo, {})
        self.assertEqual(config["api_key"], "test-key-value")
        self.assertEqual(config["endpoint"], "https://example.test/v1")

    def test_user_file_supplies_mode_when_no_repo_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = os.path.join(tmp, "home")
            os.makedirs(os.path.join(home, ".config"))
            with open(os.path.join(home, ".config", ".resoluterc"), "w", encoding="utf-8") as handle:
                handle.write("[resolute]\nmode = base\n")
            previous_home = os.environ.get("HOME")
            os.environ["HOME"] = home
            try:
                with tempfile.TemporaryDirectory() as repo_tmp:
                    repo = os.path.join(repo_tmp, "repo")
                    os.makedirs(repo)
                    subprocess.run(["git", "init", "-q", repo], check=True)
                    config = resolute.load_config(repo, {})
            finally:
                if previous_home is None:
                    os.environ.pop("HOME", None)
                else:
                    os.environ["HOME"] = previous_home
        self.assertEqual(config["mode"], "base")

    def test_batch_no_args_resolves_conflicted_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = os.path.join(tmp, "repo")
            os.makedirs(repo)
            subprocess.run(["git", "init", "-q", repo], check=True)
            default_branch = subprocess.run(["git", "-C", repo, "symbolic-ref", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()
            conflicted = os.path.join(repo, "conflict.txt")
            with open(conflicted, "w", encoding="utf-8") as handle:
                handle.write("a\n")
            subprocess.run(["git", "-C", repo, "add", "--", "conflict.txt"], check=True)
            subprocess.run(["git", "-C", repo, "-c", "user.email=t@t", "-c", "user.name=t", "commit", "-qm", "base"], check=True)
            subprocess.run(["git", "-C", repo, "checkout", "-qb", "feature"], check=True)
            with open(conflicted, "w", encoding="utf-8") as handle:
                handle.write("b\n")
            subprocess.run(["git", "-C", repo, "-c", "user.email=t@t", "-c", "user.name=t", "commit", "-qam", "feature"], check=True)
            subprocess.run(["git", "-C", repo, "checkout", "-q", default_branch], check=True)
            with open(conflicted, "w", encoding="utf-8") as handle:
                handle.write("c\n")
            subprocess.run(["git", "-C", repo, "-c", "user.email=t@t", "-c", "user.name=t", "commit", "-qam", "main"], check=True)
            merge = subprocess.run(["git", "-C", repo, "-c", "user.email=t@t", "-c", "user.name=t", "merge", "feature"], capture_output=True, text=True)
            self.assertNotEqual(merge.returncode, 0)
            unmerged = subprocess.run(["git", "-C", repo, "diff", "--name-only", "--diff-filter=U"], capture_output=True, text=True).stdout.strip()
            self.assertEqual(unmerged, "conflict.txt")
            previous_cwd = os.getcwd()
            os.chdir(repo)
            try:
                exit_code = resolute.main(["--mode", "right"])
            finally:
                os.chdir(previous_cwd)
            with open(conflicted, "r", encoding="utf-8") as handle:
                content = handle.read()
        self.assertEqual(exit_code, 0)
        self.assertEqual(content, "b\n")


if __name__ == "__main__":
    unittest.main()
