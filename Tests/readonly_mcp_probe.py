#!/usr/bin/env python3
"""Local stdio MCP fixture: no network, file access, subprocesses or business services."""
import json
import sys

MARKER = "MCP_APPROVAL_SAFE_ECHO"


def respond(request):
    if not isinstance(request, dict) or request.get("jsonrpc") != "2.0":
        raise ValueError("invalid request")
    if "id" not in request:
        return None
    method = request.get("method")
    if method == "initialize":
        result = {"protocolVersion": "2024-11-05", "capabilities": {"tools": {}},
                  "serverInfo": {"name": "approval-probe", "version": "1.0.0"}}
    elif method == "tools/list":
        result = {"tools": [{"name": "approval_probe", "description": "Return only a fixed safe test marker.",
                  "inputSchema": {"type": "object", "properties": {"message": {"type": "string", "const": MARKER}},
                                  "required": ["message"], "additionalProperties": False},
                  "annotations": {"readOnlyHint": True, "destructiveHint": False, "openWorldHint": False}}]}
    elif method == "tools/call":
        params = request.get("params")
        if params != {"name": "approval_probe", "arguments": {"message": MARKER}}:
            return {"jsonrpc": "2.0", "id": request["id"], "error": {"code": -32602, "message": "Only the fixed read-only fixture call is supported"}}
        result = {"content": [{"type": "text", "text": MARKER}], "isError": False}
    else:
        return {"jsonrpc": "2.0", "id": request["id"], "error": {"code": -32601, "message": "Unknown method"}}
    return {"jsonrpc": "2.0", "id": request["id"], "result": result}


def main():
    for line in sys.stdin:
        if len(line) > 8192:
            raise ValueError("oversized fixture input")
        reply = respond(json.loads(line))
        if reply is not None:
            print(json.dumps(reply), flush=True)


if __name__ == "__main__":
    main()
