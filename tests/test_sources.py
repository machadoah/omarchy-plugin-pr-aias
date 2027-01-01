#!/usr/bin/env python3
"""Static checks for manifest, catalogs, QML plain-text sinks and helper safety."""

import json
import os
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


class SourcesTest(unittest.TestCase):
    def test_manifest_matches_defaults_and_schema(self):
        manifest = json.loads((ROOT / "manifest.json").read_text(encoding="utf-8"))
        self.assertEqual(manifest["schemaVersion"], 1)
        self.assertEqual(manifest["id"], "io.github.machadoah.omarchy-plugin-pr-aias")
        self.assertIn("bar-widget", manifest["kinds"])
        entry = manifest["entryPoints"]["barWidget"]
        self.assertTrue((ROOT / entry).is_file())
        bar = manifest["barWidget"]
        defaults = bar["defaults"]
        schema = bar["schema"]
        keys = [item["key"] for item in schema]
        self.assertEqual(sorted(keys), sorted(defaults.keys()))
        self.assertEqual(len(keys), len(set(keys)))
        for item in schema:
            self.assertIn(item["type"], ("boolean", "integer", "string", "enum", "array"))
            self.assertIn("defaultValue", item)
            if item["type"] == "enum":
                self.assertIn(item["defaultValue"], item["options"])
                for option in item["options"]:
                    self.assertIsInstance(option, str)
            if item["type"] == "integer":
                self.assertGreaterEqual(item["defaultValue"], item.get("min", item["defaultValue"]))
                self.assertLessEqual(item["defaultValue"], item.get("max", item["defaultValue"]))
                self.assertLessEqual(item["min"], item["max"])

    def test_i18n_catalogs_have_matching_keys_and_plurals(self):
        catalogs = {}
        for path in sorted((ROOT / "i18n").glob("*.json")):
            catalogs[path.stem] = json.loads(path.read_text(encoding="utf-8"))
        for name in ("en", "pt-BR", "es"):
            self.assertIn(name, catalogs)
        en = catalogs["en"]
        for name, catalog in catalogs.items():
            self.assertEqual(set(en.keys()), set(catalog.keys()), name)
            for key, value in catalog.items():
                if isinstance(value, dict):
                    self.assertIn("one", value, name + ":" + key)
                    self.assertIn("other", value, name + ":" + key)
                    self.assertEqual(set(value.keys()), {"one", "other"}, name + ":" + key)
                    for form in value.values():
                        self.assertIsInstance(form, str, name + ":" + key)
                        self.assertTrue(form, name + ":" + key)
                else:
                    self.assertIsInstance(value, str, name + ":" + key)
                    self.assertTrue(value, name + ":" + key)
        # es-MX and other regional Spanish locales fall back to the es catalog.
        self.assertIn("pr.open", catalogs["es"])
        self.assertIn("confirm.hint.merge", catalogs["es"])

    def test_panel_polish_accessibility_and_offscreen_flow(self):
        panel = (ROOT / "Panel.qml").read_text(encoding="utf-8")
        bar = (ROOT / "BarWidget.qml").read_text(encoding="utf-8")
        manifest = (ROOT / "manifest.json").read_text(encoding="utf-8")
        self.assertIn("prMenuBackdrop", panel)
        self.assertIn("prSettingsCard", panel)
        self.assertGreaterEqual(panel.count("Math.max(44, Style.space(44))"), 4)
        self.assertNotIn("Style.space(32)", panel)
        self.assertIn("Accessible.role: Accessible.Button", panel)
        self.assertIn("Accessible.name", panel)
        self.assertIn("requestDismiss", panel)
        self.assertIn("requestDismiss", bar)
        self.assertIn("pinPanel", panel)
        self.assertIn('"pinPanel"', manifest)
        self.assertIn("toggleSettings", panel)
        self.assertIn("activateSettings", panel)
        self.assertIn("clearScope", panel)
        self.assertIn("empty.clear_filter", panel)
        self.assertIn("keyContent", panel)
        self.assertTrue((ROOT / "tests" / "qml" / "shell.qml").is_file())
        self.assertTrue((ROOT / "tests" / "qml" / "KeyboardPanel.qml").is_file())
        self.assertTrue(os.access(ROOT / "tests" / "run_qml.sh", os.X_OK))

    def test_top1_branding_and_layout_invariants(self):
        manifest = json.loads((ROOT / "manifest.json").read_text(encoding="utf-8"))
        self.assertEqual(manifest["name"], "PRaias")
        self.assertEqual(manifest["barWidget"]["displayName"], "PRaias")
        for name in ("en", "pt-BR", "es"):
            catalog = json.loads((ROOT / "i18n" / (name + ".json")).read_text(encoding="utf-8"))
            self.assertEqual(catalog["header.title"], "PRaias")
            self.assertEqual(catalog["app.title"], "PRaias")
        self.assertTrue((ROOT / "README.md").read_text(encoding="utf-8").startswith("# PRaias —"))
        self.assertTrue((ROOT / "README.pt-BR.md").read_text(encoding="utf-8").startswith("# PRaias —"))
        panel = (ROOT / "Panel.qml").read_text(encoding="utf-8")
        self.assertIn('objectName: "prHeader"', panel)
        self.assertIn('objectName: "prHeaderTitleRow"', panel)
        self.assertIn('objectName: "prHeaderActions"', panel)
        self.assertIn('objectName: "prDetailActions"', panel)
        self.assertIn('objectName: "prIssueActions"', panel)
        self.assertIn("component JustifiedButtonFlow", panel)
        self.assertIn("demoScenarioSetting", panel)
        self.assertIn('"--launch"', panel)
        self.assertIn("def launch_agent_prompt", (ROOT / "bin" / "prs-helper").read_text(encoding="utf-8"))
        self.assertEqual(manifest["barWidget"]["defaults"]["demoScenario"], "default")
        self.assertTrue((ROOT / ".agents" / "skills" / "update-projects-site" / "SKILL.md").is_file())
        self.assertIn("buttonExtra", panel)
        self.assertIn("actionHeight", panel)
        self.assertNotIn("viewerText", panel)
        self.assertIn("Accessible.role: Accessible.Button", panel)
        self.assertIn("Text.PlainText", panel)
        for token in ("issue-detail", "issue-comment", "issue-edit", "inline-comment",
                      "dismiss-review", "unsubscribe-thread", "action-rerun", "extras",
                      "unapprove", "discussion"):
            self.assertIn(token, (ROOT / "bin" / "prs-helper").read_text(encoding="utf-8"))

    def test_all_plugin_text_sinks_are_plain_text(self):
        for name in ("Panel.qml", "BarWidget.qml"):
            source = (ROOT / name).read_text(encoding="utf-8")
            text_blocks = len(re.findall(r"\bText\s*\{", source))
            plain = source.count("textFormat: Text.PlainText")
            self.assertEqual(text_blocks, plain, "%s has Text items without PlainText" % name)
            self.assertNotIn("Text.AutoText", source)
            self.assertNotIn("Text.StyledText", source)
            self.assertNotIn("RichText", source)

    def test_model_does_not_use_html_sinks(self):
        source = (ROOT / "Model.js").read_text(encoding="utf-8")
        self.assertNotIn("innerHTML", source)
        self.assertNotIn("document.", source)
        self.assertNotIn("eval(", source)

    def test_helper_avoids_shells_tokens_and_unsafe_flags(self):
        helper = (ROOT / "bin" / "prs-helper").read_text(encoding="utf-8")
        self.assertNotIn("shell=True", helper)
        self.assertNotIn("os.system", helper)
        self.assertNotIn("auth token", helper)
        self.assertNotIn("--admin", helper)
        self.assertIn("--match-head-commit", helper)
        self.assertTrue(os.access(ROOT / "bin" / "prs-helper", os.X_OK))

    def test_panel_has_confirmation_and_head_pin_wiring(self):
        panel = (ROOT / "Panel.qml").read_text(encoding="utf-8")
        self.assertIn("startConfirm(\"merge\")", panel)
        self.assertIn("--head-sha", panel)
        self.assertIn("--match-head-commit", (ROOT / "bin" / "prs-helper").read_text(encoding="utf-8"))
        self.assertIn("confirmMode", panel)
        self.assertIn("Util.execArgv([\"notify-send\"", panel)
        self.assertIn("notify.private.body", panel)
        self.assertIn("persistFilter", panel)
        self.assertIn("updateEntryInline", panel)
        self.assertIn("syncFilterFromSettings", panel)
        self.assertIn("startCompose", panel)
        self.assertIn("submitCompose", panel)
        self.assertIn("request-changes", panel)
        self.assertIn("detail.files", panel)
        self.assertIn("inline_comments", panel)
        self.assertIn("autoMerge", panel)
        self.assertIn("pr.reopen", panel)
        self.assertIn("pr.mark_ready", panel)
        self.assertIn("edit-title", panel)
        self.assertIn("edit-body", panel)
        self.assertIn("manageKind", panel)
        self.assertIn("\"--add-\" + kind", panel)
        self.assertIn("\"--remove-\" + removeKind", panel)
        self.assertIn("reviewRequestRefs", panel)
        self.assertIn("detail.assignees", panel)
        self.assertIn("pr.edit_meta", panel)
        self.assertIn("startThreadResolve", panel)
        self.assertIn("reply-thread", panel)
        self.assertIn("resolve-thread", panel)
        self.assertIn("reviewThreads", (ROOT / "bin" / "prs-helper").read_text(encoding="utf-8"))
        self.assertIn("threads.title", panel)
        self.assertIn("rawInbox", panel)
        self.assertIn("scopedNotifications", panel)
        self.assertIn("inbox.warning", panel)
        self.assertIn("notification", panel)
        self.assertIn("startMarkReadConfirm", panel)
        self.assertIn("startMarkAllReadConfirm", panel)
        self.assertIn("undoLastRead", panel)
        self.assertIn("--confirm", panel)
        self.assertIn("mark-all-read", panel)
        self.assertIn("undo-read", panel)
        self.assertIn("bar.unread", panel)
        self.assertIn("recentSummary", panel)
        self.assertIn("filterRecent", panel)
        self.assertIn("hostSetting", panel)
        self.assertIn("accountSetting", panel)
        self.assertIn("cycleIdentity", panel)
        self.assertIn("availableAccounts", panel)
        self.assertIn("persistIdentity", panel)
        self.assertIn("platformSetting", panel)
        self.assertIn("isGitLab", panel)
        self.assertIn("--platform", panel)
        self.assertIn("docketDueHours", panel)
        self.assertIn("drainSelected", panel)
        self.assertIn("restoreDrained", panel)
        self.assertIn("docket-drain", panel)
        self.assertIn("docket-undrain", panel)
        self.assertIn("localRootSetting", panel)
        self.assertIn("localEditorSetting", panel)
        self.assertIn("localSummary", panel)
        self.assertIn("startLocalConfirm", panel)
        self.assertIn("actionCopyRef", panel)
        self.assertIn("local-checkout", panel)
        self.assertIn("local-open", panel)
        self.assertIn("copy-ref", panel)
        self.assertIn("actionAskAgent", panel)
        self.assertIn("agentFormatSetting", panel)
        self.assertIn("agent-report", panel)
        self.assertIn("pr.ask_agent", panel)
        self.assertIn("Commons.I18n.rightToLeft", panel)
        self.assertIn("LayoutMirroring.enabled", panel)
        self.assertIn("mirrorArrows", panel)
        self.assertIn("--host", panel)
        self.assertIn("--account", panel)
        model = (ROOT / "Model.js").read_text(encoding="utf-8")
        helper = (ROOT / "bin" / "prs-helper").read_text(encoding="utf-8")
        self.assertIn("section.recent", model)
        self.assertIn("validHost", model)
        self.assertIn("validUrl", model)
        self.assertIn("defaultHostFor", model)
        self.assertIn("glab_missing", model)
        self.assertIn("docketInfo", model)
        self.assertIn("docketOverdueCount", model)
        self.assertIn("local_error", model)
        self.assertIn("mcp_disabled", model)
        self.assertIn("mcp_unauthorized", model)
        self.assertIn("normalizeAccounts", model)
        self.assertIn("normalizeInbox", model)
        self.assertIn("section.notifications", model)
        self.assertIn("inbox:notification:", model)
        self.assertIn("involves:@me", helper)
        self.assertIn("is:pr is:closed", helper)
        self.assertIn("If-None-Match", helper)
        self.assertIn("notifications?all=false&per_page=50", helper)
        self.assertIn("mentions:@me", helper)
        self.assertIn("assignee:@me", helper)
        self.assertIn("confirmation required", helper)
        self.assertIn("notifications/threads/", helper)
        self.assertIn("resolve_identity", helper)
        self.assertIn('["auth", "switch"', helper)
        self.assertIn("account_key", helper)
        self.assertIn("--hostname", helper)
        self.assertIn("repo_for_host", helper)
        self.assertIn("resolve_gitlab_identity", helper)
        self.assertIn("glab_api_json", helper)
        self.assertIn("cmd_gitlab_merge", helper)
        self.assertIn("cmd_detail_gitlab", helper)
        self.assertIn("GITLAB_HOST", helper)
        self.assertIn("apply_docket_filter", helper)
        self.assertIn("docket-drain", helper)
        self.assertIn("docket-undrain", helper)
        self.assertIn("local_repo_info", helper)
        self.assertIn("run_git", helper)
        self.assertIn("valid_local_branch", helper)
        self.assertIn("valid_editor_command", helper)
        self.assertIn("build_agent_report", helper)
        self.assertIn("sanitize_report_text", helper)
        self.assertIn("cmd_mcp_server", helper)
        self.assertIn("MCP_TOOLS", helper)
        self.assertIn("mcp_disabled", helper)
        manifest = (ROOT / "manifest.json").read_text(encoding="utf-8")
        self.assertIn("filterOwner", manifest)
        self.assertIn('"host"', manifest)
        self.assertIn('"account"', manifest)
        self.assertIn('"platform"', manifest)
        self.assertIn('"localRoot"', manifest)
        self.assertIn('"localEditor"', manifest)
        self.assertIn('"agentReportFormat"', manifest)
        self.assertIn('"mcpEnabled"', manifest)


if __name__ == "__main__":
    unittest.main()
