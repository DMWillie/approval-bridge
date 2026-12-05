import Foundation

/// Test-only MCP subprocess. Accepts one fixed payload and a bundled, local fixture.
enum MCPProbeClient {
    static func invoke(arguments: String, rejectRequest: Bool = false) throws -> Bool {
        guard let data = arguments.data(using: .utf8),
              let args = try JSONSerialization.jsonObject(with: data) as? [String: String],
              args == ["message": MCPProfileTests.marker] else { throw BridgeFailure.invalidResponse }
        let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let options = [directory.appendingPathComponent("readonly_mcp_probe.py"),
                       directory.appendingPathComponent("Tests/readonly_mcp_probe.py")]
        guard let script = options.first(where: { FileManager.default.fileExists(atPath: $0.path) }) else { throw BridgeFailure.disconnected }
        let requests: [[String: Any]] = [
            ["jsonrpc": "2.0", "id": 1, "method": "initialize", "params": ["protocolVersion": "2024-11-05", "capabilities": [:], "clientInfo": ["name": "isolated-approval-test", "version": "1"]]],
            ["jsonrpc": "2.0", "method": "notifications/initialized"],
            ["jsonrpc": "2.0", "id": 2, "method": "tools/list"],
            ["jsonrpc": "2.0", "id": 3, "method": "tools/call", "params": ["name": rejectRequest ? "unsupported_probe" : "approval_probe", "arguments": args]]
        ]
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-B", script.path]
        let input = Pipe(), output = Pipe(), errors = Pipe()
        process.standardInput = input; process.standardOutput = output; process.standardError = errors
        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        try process.run()
        var requestBytes = Data()
        for request in requests {
            requestBytes.append(try JSONSerialization.data(withJSONObject: request))
            requestBytes.append(10)
        }
        input.fileHandleForWriting.write(requestBytes)
        try input.fileHandleForWriting.close()
        guard finished.wait(timeout: .now() + 5) == .success else {
            process.terminate()
            _ = finished.wait(timeout: .now() + 2)
            throw BridgeFailure.expired
        }
        guard process.terminationStatus == 0 else { throw BridgeFailure.disconnected }
        let received = output.fileHandleForReading.readDataToEndOfFile()
        guard received.count <= 16384 else { throw BridgeFailure.responseTooLarge }
        let rows = try received.split(separator: 10).map { try JSONSerialization.jsonObject(with: Data($0)) as? [String: Any] }
        guard rows.count == 3, let initReply = rows[0], let listing = rows[1], let execution = rows[2],
              initReply["id"] as? Int == 1, listing["id"] as? Int == 2, execution["id"] as? Int == 3,
              (listing["result"] as? [String: Any])?["tools"] is [[String: Any]] else { throw BridgeFailure.invalidResponse }
        if rejectRequest { return execution["error"] != nil }
        guard let result = execution["result"] as? [String: Any], result["isError"] as? Bool == false,
              let content = result["content"] as? [[String: String]] else { throw BridgeFailure.invalidResponse }
        return content == [["type": "text", "text": MCPProfileTests.marker]]
    }
}
