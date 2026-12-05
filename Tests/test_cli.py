import contextlib
import datetime as dt
import importlib.util
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location("approval_bridge", Path(__file__).resolve().parents[1] / "cli/approval_bridge.py")
cli = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(cli)


class CliTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(dir=Path(__file__).resolve().parents[1] / "build")
        self.path = Path(self.temporary.name) / "status.json"
        self.now = dt.datetime.now(dt.timezone.utc)
        self.value = {"app_bundle_id": cli.BUNDLE_ID, "updated_at": self.now.isoformat(),
                      "state": "no_supported_approval", "monitoring_enabled": True,
                      "accessibility_trusted": True, "scan_truncated": False,
                      "login_item_error": "do-not-leak-error-path", "command": "do-not-leak-command",
                      "process_id": 123, "card_diagnostics": [{"nodes": 10, "label": "private"}]}
        self.save()

    def save(self):
        self.path.write_text(json.dumps(self.value))

    def tearDown(self):
        self.temporary.cleanup()

    def test_redaction(self):
        summary, data = cli.read_status(self.path, self.now)
        output = json.dumps([summary, cli.redact_details(data)])
        self.assertTrue(summary["fresh"])
        self.assertTrue(summary["login_item_has_error"])
        self.assertNotIn("do-not-leak", output)
        self.assertNotIn("private", output)
        self.assertNotIn("process_id", output)

    def test_stale_and_future(self):
        for offset in (-45, 30):
            self.value["updated_at"] = (self.now + dt.timedelta(seconds=offset)).isoformat()
            self.save()
            self.assertFalse(cli.read_status(self.path, self.now)[0]["fresh"])

    def test_stopped(self):
        self.value["state"] = "stopped"
        self.save()
        self.assertFalse(cli.read_status(self.path, self.now)[0]["fresh"])

    def test_reject_wrong_identity(self):
        self.value["app_bundle_id"] = "other.app"
        self.save()
        with self.assertRaises(ValueError):
            cli.read_status(self.path, self.now)

    def test_reject_oversize(self):
        self.path.write_bytes(b"x" * (cli.MAX_STATUS + 1))
        with self.assertRaises(ValueError):
            cli.read_status(self.path, self.now)

    def test_reject_symlink(self):
        alias = self.path.with_name("alias.json")
        alias.symlink_to(self.path)
        with self.assertRaises(OSError):
            cli.read_status(alias, self.now)

    def test_invalid_nested_diagnostics_are_redacted(self):
        self.assertEqual(cli.redact_details({"window_diagnostics": "text", "card_diagnostics": [False]})["windows"], [])

    def test_missing_state_exit_one(self):
        with contextlib.redirect_stdout(io.StringIO()) as output:
            code = cli.main(["status", "--status-file", str(self.path.with_name("missing")), "--json"])
        self.assertEqual(code, 1)
        self.assertFalse(json.loads(output.getvalue())["status_available"])

    def test_invalid_state_exit_two(self):
        self.path.write_text("null")
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(cli.main(["status", "--status-file", str(self.path), "--json"]), 2)

    def test_status_success(self):
        with contextlib.redirect_stdout(io.StringIO()) as output:
            code = cli.main(["inspect", "--status-file", str(self.path), "--json"])
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(output.getvalue())["diagnostics"]["cards"], [{"nodes": 10}])

    def test_relay_status_is_redacted_and_typed(self):
        self.value.update(relay_phase="retry_wait", request_renewals=3, retry_in_seconds=2.5,
                          per_request_lease_seconds=90, pending_total_time_limit=False)
        self.save()
        report, _ = cli.read_status(self.path, self.now)
        self.assertEqual(report["retry_in_seconds"], 2.5)
        self.assertEqual(report["per_request_lease_seconds"], 90)
        self.assertFalse(report["pending_total_time_limit"])
        self.value["retry_in_seconds"] = True
        self.save()
        self.assertNotIn("retry_in_seconds", cli.read_status(self.path, self.now)[0])

    def test_doctor_accepts_verified_file_gate(self):
        self.value.update(state="recognized_file_approval", login_item_error="")
        self.save()
        with patch.object(cli, "socket_status", return_value={"exists": True, "socket": True, "same_user": True}):
            with contextlib.redirect_stdout(io.StringIO()) as output:
                result = cli.main(["doctor", "--status-file", str(self.path), "--json"])
        self.assertEqual(result, 0)
        self.assertTrue(json.loads(output.getvalue())["ready_for_supported_native_cards"])

    def test_doctor_accepts_mcp_gate(self):
        self.value.update(state="recognized_mcp_approval", login_item_error="")
        self.save()
        with patch.object(cli, "socket_status", return_value={"exists": True, "socket": True, "same_user": True}):
            with contextlib.redirect_stdout(io.StringIO()) as output:
                code = cli.main(["doctor", "--status-file", str(self.path), "--json"])
        self.assertEqual(code, 0)
        self.assertTrue(json.loads(output.getvalue())["ready_for_supported_native_cards"])

    def test_doctor_accepts_native_summary_gate(self):
        self.value.update(state="recognized_native_summary_approval", login_item_error="")
        self.save()
        with patch.object(cli, "socket_status", return_value={"exists": True, "socket": True, "same_user": True}):
            with contextlib.redirect_stdout(io.StringIO()) as output:
                code = cli.main(["doctor", "--status-file", str(self.path), "--json"])
        self.assertEqual(code, 0)
        self.assertTrue(json.loads(output.getvalue())["ready_for_supported_native_cards"])

    def test_socket_missing(self):
        self.assertFalse(cli.socket_status(self.path.with_name("none"))["exists"])

    def test_normal_file_is_not_socket(self):
        self.assertFalse(cli.socket_status(self.path)["socket"])

    def test_invalid_socket_path_is_redacted_json_error(self):
        with contextlib.redirect_stdout(io.StringIO()) as output:
            code = cli.main(["doctor", "--status-file", str(self.path), "--socket", "/" + "x" * 1000, "--json"])
        self.assertEqual(code, 2)
        report = json.loads(output.getvalue())
        self.assertEqual(report["error"], "socket_check_failed")
        self.assertNotIn("x" * 1000, output.getvalue())
        self.assertFalse(report["ready_for_supported_native_cards"])


if __name__ == "__main__":
    unittest.main()
