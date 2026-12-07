"""Cover failure feedback, review feedback and protected-path rejection."""
from pathlib import Path
from types import SimpleNamespace
import json
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import loop
from worktree import Entry


class FeedbackLoopTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        (self.root / ".harness").mkdir()
        self.output = self.root / "run"
        self.output.mkdir()
        self.args = SimpleNamespace(scope="ai", dry_run=False, max_rounds=3, stage_timeout=30)
        self.enterContext(patch.object(loop, "ROOT", self.root))
        self.enterContext(patch.object(loop.shutil, "which", return_value="fixture-codex"))
        self.enterContext(patch.object(loop, "index_identity", return_value=(b"head", "index")))

    def test_feeds_back_check_then_review_and_expands_scope(self):
        base = {"demo/preexisting.java": Entry("old", ("before task",))}
        changed = {**base, "demo/feature.java": Entry("new", ("after task",))}
        invocations = []
        outcomes = iter(["ready", "done", "done", "changes_requested", "done", "approved"])

        def invoke(executable, stage, prompt, folder, timeout):
            invocations.append((stage, prompt))
            return {"status": next(outcomes), "summary": "fixture", "items": []}

        with (patch.object(loop, "snapshot", side_effect=[base, changed, changed, changed, changed, changed]),
              patch.object(loop, "invoke", side_effect=invoke),
              patch.object(loop, "verify", side_effect=[{"status": value}
                           for value in ("pass", "fail", "pass", "pass")]) as verify):
            self.assertEqual(loop.run(self.args, "feature task", self.output), 0)

        self.assertEqual([stage for stage, _ in invocations],
                         ["plan", "edit", "edit", "review", "edit", "review"])
        self.assertIn("round-1", invocations[2][1])
        self.assertIn("verify.json", invocations[2][1])
        self.assertIn("round-2", invocations[4][1])
        self.assertIn("review.json", invocations[4][1])
        self.assertEqual([call.args[0] for call in verify.call_args_list], ["ai", "all", "all", "all"])
        diff = (self.output / "round-3/task.diff").read_text(encoding="utf-8")
        self.assertIn("demo/feature.java", diff)
        self.assertNotIn("demo/preexisting.java", diff)
        result = json.loads((self.output / "result.json").read_text(encoding="utf-8"))
        self.assertEqual(result["status"], "pass")

    def test_blocks_when_agent_modifies_the_feedback_gate(self):
        changed = {"evals/cases/chat.json": Entry("tampered", ("new",))}
        with (patch.object(loop, "snapshot", side_effect=[{}, changed]),
              patch.object(loop, "invoke", side_effect=[{"status": "ready"}, {"status": "done"}]),
              patch.object(loop, "verify", return_value={"status": "pass"}) as verify):
            self.assertEqual(loop.run(self.args, "feature task", self.output), 2)
        self.assertEqual(verify.call_count, 1)
        self.assertFalse((self.output / "round-1/task.diff").exists())


if __name__ == "__main__":
    unittest.main()
