#!/usr/bin/env python3
"""Read-only diagnostics and explicit launch for the Approval Bridge macOS client."""
import argparse
import datetime as dt
import json
import os
from pathlib import Path
import plistlib
import stat
import subprocess
import sys

VERSION = "0.3.0"
BUNDLE_ID = "org.approvalbridge.desktop"
MAX_STATUS = 256 * 1024
STATE_FIELDS = {
    "app_version": str, "build_profile": str, "state": str,
    "accessibility_trusted": bool, "saved_monitoring_enabled": bool,
    "monitoring_enabled": bool, "waiting_for_accessibility": bool,
    "diagnostics_only": bool, "diagnostic_sampling_enabled": bool, "diagnostic_sampling_active": bool,
    "login_item_status": str, "menu_bar_running": bool, "status_window_visible": bool,
    "pending": bool, "forwarded_requests": int, "native_button_actions": int,
    "recognized_candidates": int, "scan_truncated": bool, "nodes_visited": int,
    "window_count": int, "scanned_window_count": int, "contents_self_aliases": int,
    "relay_phase": str, "request_renewals": int, "retry_in_seconds": (int, float),
    "per_request_lease_seconds": (int, float), "pending_total_time_limit": bool,
}


def default_status():
    return Path.home() / "Library/Application Support/ApprovalBridge/status.json"


def read_status(path, now=None):
    """Never output arbitrary status fields, tool contents, paths or error strings."""
    fd = os.open(path, os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0))
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_size > MAX_STATUS:
            raise ValueError("Status must be a bounded regular file owned by the current user")
        with os.fdopen(fd, "rb", closefd=False) as stream:
            raw = stream.read(MAX_STATUS + 1)
        if len(raw) > MAX_STATUS:
            raise ValueError("Status exceeds size limit")
    finally:
        os.close(fd)
    data = json.loads(raw)
    if not isinstance(data, dict) or data.get("app_bundle_id") != BUNDLE_ID:
        raise ValueError("Unexpected application identity")
    stamp = dt.datetime.fromisoformat(data["updated_at"].replace("Z", "+00:00"))
    if stamp.tzinfo is None:
        raise ValueError("Status timestamp must include timezone")
    now = now or dt.datetime.now(dt.timezone.utc)
    age = (now - stamp).total_seconds()
    summary = {key: data[key] for key, expected in STATE_FIELDS.items()
               if type(data.get(key)) in (expected if isinstance(expected, tuple) else (expected,))}
    summary["fresh"] = -5 <= age <= 30 and data.get("state") != "stopped"
    summary["age_seconds"] = round(age, 1)
    summary["login_item_has_error"] = bool(data.get("login_item_error"))
    return summary, data


def redact_details(data):
    def safe_rows(rows, schema):
        if not isinstance(rows, list):
            return []
        return [{k: row[k] for k, expected in schema.items() if type(row.get(k)) is expected}
                for row in rows[:24] if isinstance(row, dict)]
    return {
        "windows": safe_rows(data.get("window_diagnostics"), {
            "window_index": int, "focused": bool, "nodes": int, "candidates": int,
            "pending_cards": int, "web_areas": int,
        }),
        "cards": safe_rows(data.get("card_diagnostics"), {
            "window_index": int, "nodes": int, "matched": bool, "visible": bool,
        }),
        "buttons": safe_rows(data.get("button_hints"), {
            "window_index": int, "native_run_button": bool, "native_skip_button": bool,
        }),
    }


def socket_status(path):
    try:
        info = Path(path).lstat()
        return {"exists": True, "socket": stat.S_ISSOCK(info.st_mode),
                "same_user": info.st_uid == os.getuid()}
    except FileNotFoundError:
        return {"exists": False, "socket": False, "same_user": False}


def checked_app(path):
    path = Path(path).expanduser().resolve(strict=True)
    with (path / "Contents/Info.plist").open("rb") as stream:
        info = plistlib.load(stream)
    if info.get("CFBundleIdentifier") != BUNDLE_ID or info.get("CFBundleExecutable") != "ApprovalBridge":
        raise ValueError("Selected bundle is not Approval Bridge")
    result = subprocess.run(["/usr/bin/codesign", "--verify", "--strict", str(path)],
                            capture_output=True, timeout=15, check=False)
    if result.returncode:
        raise ValueError("Application signature verification failed")
    return path


def print_result(data, as_json):
    if as_json:
        print(json.dumps(data, ensure_ascii=False, indent=2))
    else:
        for key, value in data.items():
            print(f"{key}: {json.dumps(value, ensure_ascii=False) if isinstance(value, (dict, list)) else value}")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", action="version", version=VERSION)
    sub = parser.add_subparsers(dest="command", required=True)
    for name in ("status", "doctor", "inspect"):
        command = sub.add_parser(name)
        command.add_argument("--json", action="store_true", help="machine-readable, redacted output")
        command.add_argument("--status-file", type=Path, default=None, help="override for an offline local fixture")
        if name == "doctor":
            command.add_argument("--app", type=Path, help="optionally verify this locally built application")
            command.add_argument("--socket", default=os.environ.get("APPROVAL_BRIDGE_SOCKET", "/tmp/island.sock"))
    launch = sub.add_parser("open", help="explicitly launch/show the built client; never grants permissions")
    launch.add_argument("--app", type=Path, required=True)
    args = parser.parse_args(argv)
    if sys.platform != "darwin" and not getattr(args, "status_file", None):
        parser.error("Live diagnostics and app launch require macOS; offline --status-file works elsewhere")
    if args.command == "open":
        try:
            app = checked_app(args.app)
            subprocess.run(["/usr/bin/open", str(app), "--args", "--show-status"], check=True, timeout=15)
            print("Requested application launch. Monitoring and login startup are opt-in in its menu.")
            return 0
        except (OSError, ValueError, plistlib.InvalidFileException, subprocess.SubprocessError) as error:
            print("Application launch failed: " + type(error).__name__, file=sys.stderr)
            return 2
    path = args.status_file or default_status()
    try:
        summary, data = read_status(path)
    except FileNotFoundError:
        print_result({"status_available": False, "fresh": False, "hint": "Start the built client explicitly; no settings were changed."}, args.json)
        return 1
    except (OSError, ValueError, TypeError, KeyError, AttributeError):
        print_result({"status_available": False, "fresh": False, "error": "invalid_or_untrusted_status_file"}, args.json)
        return 2
    report = {"status_available": True, **summary}
    if args.command == "inspect":
        report["diagnostics"] = redact_details(data)
    if args.command == "doctor":
        try:
            report["island_socket"] = socket_status(args.socket)
        except (OSError, ValueError):
            report["error"] = "socket_check_failed"
            report["ready_for_supported_native_cards"] = False
            print_result(report, args.json)
            return 2
        if args.app:
            try:
                checked_app(args.app)
                report["app_signature_valid"] = True
            except (OSError, ValueError, plistlib.InvalidFileException, subprocess.SubprocessError):
                report["app_signature_valid"] = False
        report["ready_for_supported_native_cards"] = all([
            summary["fresh"], summary.get("accessibility_trusted") is True,
            summary.get("monitoring_enabled") is True,
            summary.get("scan_truncated") is False,
            all(report["island_socket"].values()), report.get("app_signature_valid", True),
            summary.get("state") in {"recognized_terminal_approval", "recognized_file_approval", "recognized_mcp_approval", "recognized_native_summary_approval", "no_supported_approval"},
        ])
        print_result(report, args.json)
        return 0 if report["ready_for_supported_native_cards"] else 1
    print_result(report, args.json)
    return 0 if summary["fresh"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
