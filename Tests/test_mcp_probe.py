import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location("readonly_mcp_probe", Path(__file__).with_name("readonly_mcp_probe.py"))
probe = importlib.util.module_from_spec(spec)
spec.loader.exec_module(probe)


class ProbeTests(unittest.TestCase):
    def request(self, method, params=None):
        return {"jsonrpc": "2.0", "id": 7, "method": method, "params": params}

    def test_initialize(self):
        result = probe.respond(self.request("initialize"))
        self.assertEqual(result["id"], 7)
        self.assertEqual(result["result"]["protocolVersion"], "2024-11-05")

    def test_notification_silent(self):
        self.assertIsNone(probe.respond({"jsonrpc": "2.0", "method": "notifications/initialized"}))

    def test_single_readonly_tool(self):
        tools = probe.respond(self.request("tools/list"))["result"]["tools"]
        self.assertEqual(len(tools), 1)
        self.assertTrue(tools[0]["annotations"]["readOnlyHint"])
        self.assertFalse(tools[0]["annotations"]["openWorldHint"])
        self.assertFalse(tools[0]["annotations"]["destructiveHint"])

    def test_fixed_echo(self):
        result = probe.respond(self.request("tools/call", {"name": "approval_probe", "arguments": {"message": probe.MARKER}}))
        self.assertEqual(result["result"]["content"], [{"type": "text", "text": probe.MARKER}])

    def test_other_tool_rejected(self):
        result = probe.respond(self.request("tools/call", {"name": "other", "arguments": {"message": probe.MARKER}}))
        self.assertEqual(result["error"]["code"], -32602)

    def test_nonfixed_message_rejected(self):
        result = probe.respond(self.request("tools/call", {"name": "approval_probe", "arguments": {"message": "not the fixed marker"}}))
        self.assertIn("error", result)

    def test_additional_parameters_rejected(self):
        result = probe.respond(self.request("tools/call", {"name": "approval_probe", "arguments": {"message": probe.MARKER, "path": "/not-used"}}))
        self.assertIn("error", result)

    def test_unknown_method_rejected(self):
        self.assertEqual(probe.respond(self.request("execute"))["error"]["code"], -32601)

    def test_invalid_envelope_rejected(self):
        for value in (None, [], {"method": "tools/list"}):
            with self.assertRaises(ValueError):
                probe.respond(value)


if __name__ == "__main__":
    unittest.main()
