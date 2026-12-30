#!/usr/bin/env python3
"""Helper contract tests for io.github.machadoah.prs.

Runs bin/prs-helper against a fake `gh` on PATH and an isolated state dir.
No network, no real GitHub account, no real PR is touched.
"""

import json
import os
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HELPER = ROOT / "bin" / "prs-helper"

FAKE_GH = r'''#!/usr/bin/env python3
import json, os, sys

log_path = os.environ.get("FAKE_GH_LOG")
scenario_path = os.environ.get("FAKE_GH_SCENARIO")
scenario = {}
if scenario_path and os.path.exists(scenario_path):
    with open(scenario_path, "r", encoding="utf-8") as fh:
        scenario = json.load(fh)

stdin_text = ""
if not sys.stdin.isatty():
    try:
        stdin_text = sys.stdin.read()
    except Exception:
        stdin_text = ""

entry = {
    "argv": sys.argv[1:],
    "stdin": stdin_text,
}
if log_path:
    with open(log_path, "a", encoding="utf-8") as fh:
        fh.write(json.dumps(entry) + "\n")

args = sys.argv[1:]
if args[:2] == ["api", "graphql"]:
    if scenario.get("graphql_error"):
        sys.stderr.write(scenario["graphql_error"] + "\n")
        sys.exit(1)
    query = ""
    try:
        query = json.loads(stdin_text).get("query", "")
    except Exception:
        pass
    if "fragment Pr on PullRequest" in query:
        print(json.dumps({"data": scenario.get("list", {"viewer": {"login": "tester"}})}))
    else:
        print(json.dumps({"data": scenario.get("detail", {})}))
    sys.exit(0)

if args[:2] == ["pr", "merge"]:
    if scenario.get("action_error"):
        sys.stderr.write(scenario["action_error"] + "\n")
        sys.exit(1)
    print("Merged pull request #1")
    sys.exit(0)

if args[:2] == ["pr", "close"]:
    if scenario.get("action_error"):
        sys.stderr.write(scenario["action_error"] + "\n")
        sys.exit(1)
    print("Closed pull request #1")
    sys.exit(0)

if args[:2] == ["pr", "review"]:
    if scenario.get("action_error"):
        sys.stderr.write(scenario["action_error"] + "\n")
        sys.exit(1)
    print("Approved pull request #1")
    sys.exit(0)

sys.stderr.write("unexpected gh invocation: %s\n" % " ".join(args))
sys.exit(1)
'''


def pr_node(number, title="A pull request", repo="acme/app", *, draft=False,
            private=False, review="REVIEW_REQUIRED", mergeable="MERGEABLE",
            merge_state="CLEAN", checks=None, head="a" * 40, updated="2026-12-29T10:00:00Z",
            author="alice"):
    if checks is None:
        checks = [{"__typename": "CheckRun", "name": "ci", "status": "COMPLETED", "conclusion": "SUCCESS"}]
    return {
        "number": number,
        "title": title,
        "url": "https://example.invalid/ignored",
        "isDraft": draft,
        "state": "OPEN",
        "reviewDecision": review,
        "mergeable": mergeable,
        "mergeStateStatus": merge_state,
        "headRefName": "feature",
        "baseRefName": "main",
        "createdAt": "2026-12-20T10:00:00Z",
        "updatedAt": updated,
        "repository": {"nameWithOwner": repo, "isPrivate": private},
        "author": {"login": author},
        "commits": {"nodes": [{"commit": {
            "oid": head,
            "statusCheckRollup": {"state": "SUCCESS", "contexts": {"nodes": checks}},
        }}]},
    }


class HelperTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.base = Path(self.tmp.name)
        self.fake_bin = self.base / "bin"
        self.fake_bin.mkdir()
        gh = self.fake_bin / "gh"
        gh.write_text(FAKE_GH, encoding="utf-8")
        gh.chmod(gh.stat().st_mode | stat.S_IXUSR)
        wl_copy = self.fake_bin / "wl-copy"
        wl_copy.write_text("#!/bin/sh\ncat >/dev/null\nexit 0\n", encoding="utf-8")
        wl_copy.chmod(wl_copy.stat().st_mode | stat.S_IXUSR)
        self.state_dir = self.base / "state"
        self.scenario_path = self.base / "scenario.json"
        self.log_path = self.base / "gh.log"
        self.env = dict(os.environ)
        self.env["PATH"] = str(self.fake_bin) + os.pathsep + "/usr/bin:/bin"
        self.env["OMARCHY_PRS_STATE_DIR"] = str(self.state_dir)
        self.env["FAKE_GH_SCENARIO"] = str(self.scenario_path)
        self.env["FAKE_GH_LOG"] = str(self.log_path)

    def tearDown(self):
        self.tmp.cleanup()

    def set_scenario(self, data):
        self.scenario_path.write_text(json.dumps(data), encoding="utf-8")

    def run_helper(self, *args, env=None):
        proc = subprocess.run(
            [sys.executable, str(HELPER), *args],
            text=True, capture_output=True, env=env or self.env, timeout=20,
        )
        self.assertEqual(proc.returncode, 0, proc.stderr)
        return json.loads(proc.stdout)

    def gh_calls(self):
        if not self.log_path.exists():
            return []
        return [json.loads(line) for line in self.log_path.read_text(encoding="utf-8").splitlines() if line.strip()]

    def list_response(self, authored=None, reviews=None):
        return {
            "viewer": {"login": "tester"},
            "authored": {"issueCount": len(authored or []), "nodes": authored or []},
            "reviews": {"issueCount": len(reviews or []), "nodes": reviews or []},
        }

    def test_list_parses_prs_and_ignores_github_url(self):
        private_pr = pr_node(
            1, "Fix <img src=x> login", private=True,
            checks=[
                {"__typename": "CheckRun", "name": "unit", "status": "COMPLETED", "conclusion": "FAILURE"},
                {"__typename": "CheckRun", "name": "lint", "status": "IN_PROGRESS", "conclusion": None},
                {"__typename": "StatusContext", "context": "build", "state": "SUCCESS"},
            ],
        )
        public_pr = pr_node(2, "Plain title", repo="acme/other",
                            checks=[{"__typename": "CheckRun", "name": "ci", "status": "COMPLETED", "conclusion": "SUCCESS"}])
        self.set_scenario({"list": self.list_response([private_pr], [public_pr])})
        result = self.run_helper("list", "--limit", "10", "--cache-seconds", "0")
        self.assertTrue(result["ok"])
        self.assertEqual(result["viewer"], "tester")
        self.assertEqual(len(result["authored"]), 1)
        item = result["authored"][0]
        self.assertEqual(item["url"], "https://github.com/acme/app/pull/1")
        self.assertTrue(item["isPrivate"])
        self.assertEqual(item["title"], "Fix <img src=x> login")
        self.assertEqual(item["checks"], {"state": "failure", "total": 3, "passed": 1, "failed": 1, "pending": 1})
        self.assertEqual(result["reviewRequests"][0]["url"], "https://github.com/acme/other/pull/2")
        self.assertEqual(result["events"], [])
        self.assertFalse(result["cacheHit"])

    def test_list_events_transitions_and_no_replay_on_start(self):
        first = pr_node(1, "One", checks=[{"__typename": "CheckRun", "name": "ci", "status": "COMPLETED", "conclusion": "SUCCESS"}])
        self.set_scenario({"list": self.list_response([first], [])})
        self.assertEqual(self.run_helper("list", "--cache-seconds", "0")["events"], [])

        # New review request and a CI failure on the authored PR.
        broken = pr_node(1, "One", checks=[{"__typename": "CheckRun", "name": "ci", "status": "COMPLETED", "conclusion": "FAILURE"}])
        review = pr_node(7, "Review me", private=True, author="bob")
        self.set_scenario({"list": self.list_response([broken], [review])})
        second = self.run_helper("list", "--cache-seconds", "0")
        kinds = sorted(event["kind"] for event in second["events"])
        self.assertEqual(kinds, ["ci_failed", "review_request"])
        review_event = next(e for e in second["events"] if e["kind"] == "review_request")
        self.assertTrue(review_event["private"])
        self.assertEqual(review_event["repo"], "acme/app")

        # No change -> no repeat event.
        third = self.run_helper("list", "--cache-seconds", "0")
        self.assertEqual(third["events"], [])

        # Approved + green + clean -> ready event once.
        ready = pr_node(1, "One", review="APPROVED",
                        checks=[{"__typename": "CheckRun", "name": "ci", "status": "COMPLETED", "conclusion": "SUCCESS"}])
        self.set_scenario({"list": self.list_response([ready], [])})
        fourth = self.run_helper("list", "--cache-seconds", "0")
        self.assertEqual([e["kind"] for e in fourth["events"]], ["ready"])
        fifth = self.run_helper("list", "--cache-seconds", "0")
        self.assertEqual(fifth["events"], [])

    def test_cache_serves_second_monitor_without_new_call_or_events(self):
        pr = pr_node(1, "Cached")
        self.set_scenario({"list": self.list_response([pr], [])})
        first = self.run_helper("list", "--cache-seconds", "60")
        self.assertTrue(first["ok"])
        calls_after_first = len(self.gh_calls())
        second = self.run_helper("list", "--cache-seconds", "60")
        self.assertTrue(second["cacheHit"])
        self.assertEqual(second["events"], [])
        self.assertEqual(len(self.gh_calls()), calls_after_first)

    def test_auth_and_missing_gh_errors(self):
        self.set_scenario({"graphql_error": "To get started with GitHub CLI, please run:  gh auth login"})
        result = self.run_helper("list", "--cache-seconds", "0")
        self.assertFalse(result["ok"])
        self.assertEqual(result["error"], "not_authenticated")

        empty_bin = self.base / "empty-bin"
        empty_bin.mkdir()
        env = dict(self.env)
        env["PATH"] = str(empty_bin)
        missing = self.run_helper("list", "--cache-seconds", "0", env=env)
        self.assertFalse(missing["ok"])
        self.assertEqual(missing["error"], "gh_missing")

    def test_events_capped_with_more_count(self):
        # First run initializes the state and stays quiet.
        self.set_scenario({"list": self.list_response([], [])})
        self.assertEqual(self.run_helper("list", "--cache-seconds", "0")["events"], [])
        prs = [pr_node(i, "PR %d" % i) for i in range(1, 9)]
        self.set_scenario({"list": self.list_response([], prs)})
        result = self.run_helper("list", "--cache-seconds", "0")
        self.assertEqual(len(result["events"]), 5)
        self.assertEqual(result["eventsMore"], 3)
        self.assertTrue(all(e["kind"] == "review_request" for e in result["events"]))

    def test_detail_parses_checks_reviews_and_merge_methods(self):
        detail = {
            "repository": {
                "squashMergeAllowed": True,
                "mergeCommitAllowed": False,
                "rebaseMergeAllowed": True,
                "pullRequest": {
                    "number": 12,
                    "title": "Detail PR",
                    "url": "https://evil.invalid/x",
                    "body": "Line 1\r\n\u202eLine 2",
                    "isDraft": False,
                    "state": "OPEN",
                    "createdAt": "2026-12-20T10:00:00Z",
                    "updatedAt": "2026-12-29T10:00:00Z",
                    "headRefName": "feature",
                    "baseRefName": "main",
                    "headRefOid": "b" * 40,
                    "mergeable": "MERGEABLE",
                    "mergeStateStatus": "CLEAN",
                    "reviewDecision": "REVIEW_REQUIRED",
                    "additions": 10,
                    "deletions": 2,
                    "changedFiles": 3,
                    "repository": {"nameWithOwner": "acme/app", "isPrivate": True},
                    "author": {"login": "alice"},
                    "labels": {"nodes": [{"name": "bug"}, {"name": "ui"}]},
                    "comments": {"totalCount": 4},
                    "reviewRequests": {"nodes": [
                        {"requestedReviewer": {"__typename": "User", "login": "bob"}},
                        {"requestedReviewer": {"__typename": "Team", "name": "core"}},
                    ]},
                    "reviews": {"nodes": [
                        {"state": "APPROVED", "author": {"login": "carol"}},
                        {"state": "CHANGES_REQUESTED", "author": {"login": "dave"}},
                        {"state": "APPROVED", "author": {"login": "dave"}},
                        {"state": "DISMISSED", "author": {"login": "erin"}},
                    ]},
                    "commits": {"nodes": [{"commit": {
                        "oid": "b" * 40,
                        "statusCheckRollup": {"contexts": {"nodes": [
                            {"__typename": "CheckRun", "name": "tests", "status": "COMPLETED", "conclusion": "SUCCESS", "detailsUrl": "https://github.com/acme/app/runs/1"},
                            {"__typename": "CheckRun", "name": "lint", "status": "COMPLETED", "conclusion": "FAILURE", "detailsUrl": "javascript:alert(1)"},
                        ]}},
                    }}]},
                },
            }
        }
        self.set_scenario({"detail": detail})
        result = self.run_helper("detail", "--repo", "acme/app", "--number", "12")
        self.assertTrue(result["ok"])
        pr = result["pr"]
        self.assertEqual(pr["url"], "https://github.com/acme/app/pull/12")
        self.assertEqual(pr["mergeMethods"], ["squash", "rebase"])
        self.assertEqual(pr["labels"], ["bug", "ui"])
        self.assertEqual(pr["comments"], 4)
        self.assertEqual(pr["reviewRequests"], ["bob", "team:core"])
        self.assertEqual(pr["reviewers"], [{"login": "carol", "state": "APPROVED"}, {"login": "dave", "state": "APPROVED"}])
        self.assertEqual(pr["checks"]["state"], "failure")
        self.assertEqual(pr["checks"]["items"][0]["name"], "lint")
        self.assertEqual(pr["checks"]["items"][0]["url"], "")
        self.assertEqual(pr["checks"]["items"][1]["url"], "https://github.com/acme/app/runs/1")
        self.assertNotIn("\u202e", pr["body"])

    def test_detail_not_found_and_bad_request(self):
        self.set_scenario({"detail": {"repository": None}})
        result = self.run_helper("detail", "--repo", "acme/app", "--number", "1")
        self.assertFalse(result["ok"])
        self.assertEqual(result["error"], "not_found")
        bad = self.run_helper("detail", "--repo", "acme/app;rm -rf /", "--number", "1")
        self.assertEqual(bad["error"], "bad_request")

    def test_merge_uses_head_pin_and_validates_input(self):
        self.set_scenario({})
        ok = self.run_helper(
            "merge", "--repo", "acme/app", "--number", "9",
            "--method", "squash", "--head-sha", "c" * 40, "--delete-branch",
        )
        self.assertTrue(ok["ok"])
        call = self.gh_calls()[-1]["argv"]
        self.assertEqual(call[:4], ["pr", "merge", "9", "--repo"])
        self.assertIn("--squash", call)
        self.assertIn("--match-head-commit", call)
        self.assertIn("c" * 40, call)
        self.assertIn("--delete-branch", call)
        self.assertNotIn("--admin", call)

        bad_sha = self.run_helper("merge", "--repo", "acme/app", "--number", "9", "--method", "squash", "--head-sha", "zzz")
        self.assertEqual(bad_sha["error"], "bad_request")
        bad_method = self.run_helper("merge", "--repo", "acme/app", "--number", "9", "--method", "admin", "--head-sha", "c" * 40)
        self.assertEqual(bad_method["error"], "bad_request")

        self.set_scenario({"action_error": "Pull request is not mergeable: conflicts"})
        failed = self.run_helper("merge", "--repo", "acme/app", "--number", "9", "--method", "squash", "--head-sha", "c" * 40)
        self.assertFalse(failed["ok"])
        self.assertEqual(failed["error"], "action_failed")
        self.assertIn("not mergeable", failed["message"])

    def test_close_approve_open_copy_validation(self):
        self.set_scenario({})
        closed = self.run_helper("close", "--repo", "acme/app", "--number", "3")
        self.assertTrue(closed["ok"])
        self.assertEqual(self.gh_calls()[-1]["argv"][:4], ["pr", "close", "3", "--repo"])

        approved = self.run_helper("approve", "--repo", "acme/app", "--number", "3")
        self.assertTrue(approved["ok"])
        self.assertEqual(self.gh_calls()[-1]["argv"][:4], ["pr", "review", "3", "--repo"])

        bad_open = self.run_helper("open", "--url", "https://evil.example/x")
        self.assertEqual(bad_open["error"], "bad_request")
        bad_copy = self.run_helper("copy", "--url", "file:///etc/passwd")
        self.assertEqual(bad_copy["error"], "bad_request")

        copy = self.run_helper("copy", "--url", "https://github.com/acme/app/pull/3")
        self.assertTrue(copy["ok"])

    def test_cache_files_are_private(self):
        pr = pr_node(1, "Private metadata")
        self.set_scenario({"list": self.list_response([pr], [])})
        self.run_helper("list", "--cache-seconds", "60")
        self.assertEqual(stat.S_IMODE(self.state_dir.stat().st_mode), 0o700)
        for name in ("list-cache.json", "state.json"):
            path = self.state_dir / name
            self.assertTrue(path.exists(), name)
            self.assertEqual(stat.S_IMODE(path.stat().st_mode), 0o600, name)


if __name__ == "__main__":
    unittest.main()
