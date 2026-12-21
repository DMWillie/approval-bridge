import Foundation
import ApplicationServices
import Darwin

private final class ScanDecisionServer: @unchecked Sendable {
    let path: String
    private let fd: Int32
    private let finished = DispatchSemaphore(value: 0)
    private let requestLock = NSLock()
    private var capturedRequest: [String: Any]?
    var receivedRequest: [String: Any]? {
        requestLock.lock()
        defer { requestLock.unlock() }
        return capturedRequest
    }

    init(choice: String, wrongID: Bool = false) throws {
        path = FileManager.default.currentDirectoryPath + "/.gate-" + String(UUID().uuidString.prefix(6))
        fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw BridgeFailure.disconnected }
        var address = sockaddr_un()
        let bytes = Array(path.utf8) + [UInt8(0)]
        guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else { close(fd); throw BridgeFailure.untrustedSocket }
        address.sun_family = sa_family_t(AF_UNIX)
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
        let result = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard result == 0, listen(fd, 1) == 0 else { close(fd); throw BridgeFailure.disconnected }
        _ = chmod(path, 0o600)
        DispatchQueue.global().async { [self] in
            defer { finished.signal() }
            var item = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            guard poll(&item, 1, 3000) > 0 else { return }
            let connection = accept(fd, nil, nil)
            guard connection >= 0 else { return }
            defer { close(connection) }
            var ignore: Int32 = 1
            _ = setsockopt(connection, SOL_SOCKET, SO_NOSIGPIPE, &ignore, socklen_t(MemoryLayout<Int32>.size))
            var timeout = timeval(tv_sec: 2, tv_usec: 0)
            _ = setsockopt(connection, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
            var data = Data(), buffer = [UInt8](repeating: 0, count: 8192)
            while true {
                let count = recv(connection, &buffer, buffer.count, 0)
                if count < 0 { return }
                if count == 0 { break }
                data.append(contentsOf: buffer.prefix(count))
                if data.count > 262144 { return }
            }
            guard let request = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let id = request["id"] as? String,
                  request["eventType"] as? String == "PermissionRequest",
                  let preview = request["preview"] as? String,
                  preview.contains("RAW_AX_SAFE_TEST") || preview.contains("/example/test.txt") || preview.contains(MCPProfileTests.marker),
                  let reply = try? JSONSerialization.data(withJSONObject: ["requestID": wrongID ? UUID().uuidString : id, "decision": [choice: [:]]]) else { return }
            requestLock.lock()
            capturedRequest = request
            requestLock.unlock()
            var offset = 0
            while offset < reply.count {
                let count = reply.withUnsafeBytes { send(connection, $0.baseAddress!.advanced(by: offset), reply.count - offset, 0) }
                if count <= 0 { return }
                offset += count
            }
        }
    }
    func stop() {
        _ = finished.wait(timeout: .now() + 4)
        close(fd)
        unlink(path)
    }
}

enum ScanRoundtripTests {
    static func receivedMatches(_ request: [String: Any]?, original: LiveCandidate, id: UUID) -> Bool {
        guard let request, let intervention = request["intervention"] as? [String: Any],
              let metadata = request["metadata"] as? [String: String],
              let context = intervention["rawContext"] as? [String: String] else { return false }
        let session = "claude:cursor-native-" + id.uuidString
        return request["id"] as? String == id.uuidString && request["sessionKey"] as? String == session &&
            request["eventType"] as? String == "PermissionRequest" && request["preview"] as? String == original.match.content &&
            intervention["id"] as? String == id.uuidString && intervention["sessionID"] as? String == session &&
            intervention["title"] as? String == "Cursor " + original.match.kind.title + " · 仅本次" &&
            intervention["message"] as? String == "窗口：\(original.windowLabel)\n\(original.match.content)\n拒绝将操作原按钮：\(original.match.rejectLabel)" &&
            intervention["options"] as? [[String: String]] == [["id": "approve", "title": "允许一次"], ["id": "deny", "title": "拒绝／跳过"]] &&
            metadata["approval_kind"] == original.match.kind.rawValue && metadata["tool_use_id"] == id.uuidString &&
            context == metadata
    }

    static func run() throws {
        var mcpEvidence: [[String: Any]] = []
        var summaryEvidence: [[String: Any]] = []
        var nativeFileEvidence: [[String: Any]] = []
        var localizedEvidence: [[String: Any]] = []
        var currentEvidence: [[String: Any]] = []
        let variants = ["terminal", "file", "mcp", "shell_row", "flattened_mcp", "native_summary", "native_file"] + LocalizedApprovalTests.families.map { "zh_" + $0 } + (CurrentCompatibilityTests.families + ["named_file", "live_shell", "agent_tray", "agents_summary", "agents_mcp"]).flatMap { ["current_" + $0, "current_zh_" + $0] }
        for variant in variants {
            let latest = variant.hasPrefix("current_")
            let localized = latest ? String(variant.dropFirst(8)) : variant
            let chinese = localized.hasPrefix("zh_")
            let family = chinese ? String(localized.dropFirst(3)) : localized
            let file = family == "file" || family == "compact_file"
            let mcp = family == "mcp" || family == "flattened_mcp"
            for scenario in ["allow", "deny", "dismissed", "wrong_id", "changed", "hidden", "expired", "disabled", "press_failure"] {
                let fixture: RawAXFixture
                if family == "named_file" { fixture = CurrentCompatibilityTests.raw("native_file", chinese: chinese, snapshot: NativeFileTests.namedFixture(chinese: chinese)) }
                else if family == "live_shell" { fixture = CurrentShellLiveTests.raw(chinese: chinese) }
                else if family == "agent_tray" { fixture = AgentTrayTests.raw(chinese: chinese) }
                else if family == "agents_summary" { fixture = AgentsSummaryTests.raw(chinese: chinese) }
                else if family == "agents_mcp" { fixture = AgentsMCPTests.raw(chinese: chinese) }
                else if latest { fixture = CurrentCompatibilityTests.raw(family, chinese: chinese) }
                else if chinese { fixture = LocalizedApprovalTests.raw(family) }
                else {
                    switch family {
                    case "native_file": fixture = NativeFileTests.raw()
                    case "native_summary": fixture = NativeSummaryTests.raw()
                    case "shell_row": fixture = ShellRowTests.raw()
                    case "flattened_mcp": fixture = FlattenedMCPTests.raw()
                    case "mcp": fixture = MCPProfileTests.raw()
                    default: fixture = RawAXFixture(file: file, splitContents: true)
                    }
                }
                fixture.contents(fixture.window, [fixture.window, fixture.card])
                fixture.contents(fixture.card, [fixture.card])
                let scanner = fixture.scanner()
                let initial = scanner.scan()
                guard !initial.truncated, let original = initial.candidates.first, initial.candidates.count == 1 else {
                    Tests.check(false, "roundtrip failed at raw scanning stage"); return
                }
                var relay = ApprovalRelay<LiveCandidate>()
                let attempt = relay.observe(card: original, reliable: ApprovalPolicy.reliableScan(state: initial.state, truncated: initial.truncated), enabled: true, now: 0).start!
                let request = IslandProtocol.request(id: attempt.id, content: original.match.content,
                    windowLabel: original.windowLabel, rejectLabel: original.match.rejectLabel, kind: original.match.kind)
                let choice = scenario == "deny" ? "deny" : (scenario == "dismissed" ? "cancel" : "approve")
                let server = try ScanDecisionServer(choice: choice, wrongID: scenario == "wrong_id")
                let bytes: Data
                do {
                    bytes = try IslandClient.exchange(request, timeout: 2, token: CancellationToken(), socketPath: server.path)
                    server.stop()
                } catch { server.stop(); throw error }
                let receivedContentVerified = receivedMatches(server.receivedRequest, original: original, id: attempt.id)
                Tests.check(receivedContentVerified, "socket receiver preserves full preview, intervention, options, kind and request identity: \(variant) \(scenario)")
                if latest && scenario == "allow", let captured = server.receivedRequest {
                    for field in ["preview", "message", "title", "kind", "id", "options"] {
                        var changed = captured
                        var intervention = changed["intervention"] as! [String: Any]
                        if field == "preview" { changed["preview"] = "RAW_AX_SAFE_TEST" }
                        else if field == "id" { changed["id"] = UUID().uuidString }
                        else if field == "kind" { var metadata = changed["metadata"] as! [String: String]; metadata["approval_kind"] = "wrong-kind"; changed["metadata"] = metadata }
                        else if field == "options" { intervention["options"] = [["id": "approve", "title": "始终允许"]] }
                        else { intervention[field] = "RAW_AX_SAFE_TEST" }
                        changed["intervention"] = intervention
                        Tests.check(!receivedMatches(changed, original: original, id: attempt.id), "receiver verification detects marker-preserving corruption: \(field)")
                    }
                }
                let decision: RelayOutcome
                do {
                    switch try IslandProtocol.decision(bytes, expected: attempt.id) {
                    case .allow: decision = .allow
                    case .deny: decision = .deny
                    case .dismissed: decision = .dismissed
                    }
                } catch { decision = .unavailable }
                if scenario == "changed" {
                    if mcp {
                        let changed = "{\"message\":\"CHANGED\"}" as CFString
                        fixture.value(fixture.text, kAXTitleAttribute, changed)
                        fixture.value(fixture.text, kAXValueAttribute, changed)
                    } else if family == "native_file" || family == "named_file" {
                        fixture.value(fixture.text, kAXValueAttribute, "/example/CHANGED.txt" as CFString)
                        fixture.value(fixture.text, kAXTitleAttribute, "/example/CHANGED.txt" as CFString)
                    } else if family == "native_summary" {
                        fixture.value(fixture.text, kAXValueAttribute, "changed summary" as CFString)
                        fixture.value(fixture.text, kAXTitleAttribute, "changed summary" as CFString)
                    } else if family == "shell_row" {
                        fixture.value(fixture.text, kAXValueAttribute, "'CHANGED'" as CFString)
                        fixture.value(fixture.text, kAXTitleAttribute, "'CHANGED'" as CFString)
                    } else {
                        let text = (file ? "/example/CHANGED.txt" : "printf CHANGED") as CFString
                        fixture.value(fixture.text, kAXTitleAttribute, text)
                        fixture.value(fixture.text, kAXValueAttribute, text)
                    }
                }
                if scenario == "hidden" { fixture.value(fixture.window, kAXMinimizedAttribute, kCFBooleanTrue) }
                if scenario == "disabled" { fixture.value(fixture.run, kAXEnabledAttribute, kCFBooleanFalse) }
                let fresh = scanner.scan()
                let elapsed = scenario == "expired" ? 100.0 : 1.0
                let access = AXAccess(source: fixture.source)
                let eligible = NativeDecisionGate.valid(original: original, scan: fresh, access: access, elapsed: elapsed, active: true)
                let current = fresh.candidates.count == 1 ? fresh.candidates.first : nil
                let action = relay.resolve(id: attempt.id, outcome: decision, currentCard: current, eligible: eligible, now: elapsed)
                var pressed: [AXUIElement] = []
                var status: AXError?
                var safeFixtureCalls = 0
                var safeFixtureOutput = false
                if let action {
                    status = NativeDecisionGate.perform(action, original: original, scan: fresh, access: access,
                        elapsed: elapsed, active: true, press: { button in
                            pressed.append(button)
                            if mcp && CFEqual(button, fixture.run) && scenario != "press_failure" {
                                safeFixtureCalls += 1
                                safeFixtureOutput = (try? MCPProbeClient.invoke(arguments: fixture.values[fixture.text]?[kAXValueAttribute] as? String ?? "")) == true
                                return safeFixtureOutput ? .success : .cannotComplete
                            }
                            return scenario == "press_failure" ? .cannotComplete : .success
                        })
                }
                if scenario == "allow" || scenario == "deny" {
                    let expected = scenario == "allow" ? fixture.run! : fixture.skip!
                    Tests.check(pressed.count == 1 && CFEqual(pressed[0], expected) && status == .success,
                                "scan→real isolated socket→rescan→production gate selects exact \(scenario) (file=\(file))")
                } else if scenario == "press_failure" {
                    Tests.check(pressed.count == 1 && status == .cannotComplete,
                                "failed native action is exposed, not reported as execution success (file=\(file))")
                } else {
                    Tests.check(pressed.isEmpty && status == nil, "roundtrip \(scenario) produces zero native actions (file=\(file))")
                }
                if mcp {
                    Tests.check(safeFixtureCalls == (scenario == "allow" ? 1 : 0) && safeFixtureOutput == (scenario == "allow"),
                        "real read-only MCP stdio executes only for explicit matching allow: \(scenario)")
                    mcpEvidence.append(["family": family, "locale": chinese ? "zh-CN" : "en", "cursor_version": fixture.version, "scenario": scenario, "matched_kind": original.match.kind.rawValue,
                        "mock_native_actions": pressed.count, "stdio_fixture_calls": safeFixtureCalls,
                        "fixed_marker_returned": safeFixtureOutput, "actual_cursor_clicked": false])
                }
                if family == "native_summary" {
                    Tests.check(safeFixtureCalls == 0, "summary does not synthesize hidden MCP arguments or execute a tool")
                    summaryEvidence.append(["locale": chinese ? "zh-CN" : "en", "cursor_version": fixture.version, "scenario": scenario, "matched_kind": original.match.kind.rawValue,
                        "mock_native_actions": pressed.count, "business_calls": 0, "actual_cursor_clicked": false])
                }
                if family == "native_file" || family == "named_file" {
                    Tests.check(safeFixtureCalls == 0, "native file bridge never edits a file directly")
                    nativeFileEvidence.append(["locale": chinese ? "zh-CN" : "en", "cursor_version": fixture.version, "scenario": scenario, "matched_kind": original.match.kind.rawValue,
                        "mock_native_actions": pressed.count, "business_calls": 0, "actual_cursor_clicked": false])
                }
                if latest {
                    currentEvidence.append(["family": family, "locale": chinese ? "zh-CN" : "en", "cursor_version": fixture.version,
                        "scenario": scenario, "matched_kind": original.match.kind.rawValue,
                        "mock_native_actions": pressed.count, "stdio_fixture_calls": safeFixtureCalls,
                        "actual_cursor_clicked": false, "transport_content_unchanged": receivedContentVerified])
                }
                if chinese && !latest {
                    localizedEvidence.append(["family": family, "scenario": scenario, "kind": original.match.kind.rawValue,
                        "mock_native_actions": pressed.count, "stdio_fixture_calls": safeFixtureCalls,
                        "actual_cursor_clicked": false, "transport_content_unchanged": receivedContentVerified])
                }
                if scenario == "press_failure" || scenario == "allow" || scenario == "deny" {
                    Tests.check(relay.observe(card: current, reliable: true, enabled: true, now: 2).start == nil,
                                "consumed decision does not automatically repeat AXPress (file=\(file), \(scenario))")
                }
            }
        }
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let inPublicProject = FileManager.default.fileExists(atPath: root.appendingPathComponent("Tests/readonly_mcp_probe.py").path)
        let destination = root.appendingPathComponent(inPublicProject ? "build/mcp-roundtrip-results.json" : "dist/mcp-roundtrip-results.json")
        let report: [String: Any] = ["scenarios": mcpEvidence, "summary_scenarios": summaryEvidence, "native_file_scenarios": nativeFileEvidence, "localized_scenarios": localizedEvidence, "current_version_scenarios": currentEvidence, "real_stdio_fixture": true,
            "actual_cursor_or_ping_island_ui": false, "tapd_called": false,
            "boundary": "Injected raw AX responses, production scanner/gate, real isolated approval socket, mock native button, real local read-only MCP stdio."]
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: destination)
    }
}
