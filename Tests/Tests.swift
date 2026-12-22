import Foundation

@main
struct Tests {
    static var count = 0
    static func check(_ condition: Bool, _ label: String) {
        guard condition else { fatalError("FAILED: \(label)") }
        count += 1
        print("PASS \(label)")
    }
    static func fixture() -> Node {
        Node(role: "AXGroup", classes: ["ui-shell-tool-call", "ui-shell-tool-call--pending"], children: [
            Node(role: "AXStaticText", label: "printf CURSOR_NATIVE_APPROVAL_TEST"),
            Node(role: "AXButton", classes: ["ui-shell-tool-call__skip-btn"], label: "Skip"),
            Node(role: "AXButton", classes: ["ui-shell-tool-call__run-btn"], label: "Run"),
            Node(role: "AXButton", label: "Always Run"),
        ])
    }
    static func response(_ choice: String, id: UUID) -> Data {
        try! JSONSerialization.data(withJSONObject: ["requestID": id.uuidString, "decision": [choice: [:]]])
    }
    static func main() throws {
        if let index = CommandLine.arguments.firstIndex(of: "--probe-background-approval"), index + 1 < CommandLine.arguments.count {
            try BackgroundApprovalTests.probe(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
            return
        }
        if let index = CommandLine.arguments.firstIndex(of: "--probe-agent-question"), index + 1 < CommandLine.arguments.count {
            try AgentQuestionTests.probe(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
            return
        }
        if let index = CommandLine.arguments.firstIndex(of: "--probe-agents-mcp"), index + 1 < CommandLine.arguments.count {
            try AgentsMCPTests.probe(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
            return
        }
        if let index = CommandLine.arguments.firstIndex(of: "--probe-agents-summary"), index + 1 < CommandLine.arguments.count {
            try AgentsSummaryTests.probe(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
            return
        }
        if let index = CommandLine.arguments.firstIndex(of: "--probe-agent-tray"), index + 1 < CommandLine.arguments.count {
            try AgentTrayTests.probe(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
            return
        }
        if let index = CommandLine.arguments.firstIndex(of: "--probe-live-shell"), index + 1 < CommandLine.arguments.count {
            try CurrentShellLiveTests.probe(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
            return
        }
        if let index = CommandLine.arguments.firstIndex(of: "--probe-named-file"), index + 1 < CommandLine.arguments.count {
            try NativeFileTests.probeNamed(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
            return
        }
        if let index = CommandLine.arguments.firstIndex(of: "--probe-flat-mcp"), index + 1 < CommandLine.arguments.count {
            try FlattenedMCPTests.probe(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
            return
        }
        if let index = CommandLine.arguments.firstIndex(of: "--probe-self-reference"), index + 1 < CommandLine.arguments.count {
            try SelfReferenceTests.probe(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
            return
        }
        if let index = CommandLine.arguments.firstIndex(of: "--probe-scanner"), index + 1 < CommandLine.arguments.count {
            try ScannerIntegrationTests.probe(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
            return
        }
        let good = fixture()
        let match = ApprovalPolicy.match(good)!
        check(match.approveIndex == 3 && match.rejectIndex == 2, "match only native run/skip button indices")
        check((0..<100).allSatisfy { _ in ApprovalPolicy.match(good) == match }, "unchanged card fingerprint is deterministic across scans")
        let scanCases: [(Int, Bool, Int, Int, String)] = [
            (1, true, 2, 2, "recognized_terminal_approval"),
            (2, true, 2, 2, "ambiguous_multiple_approvals"),
            (2, true, 1, 1, "ambiguous_multiple_approvals"),
            (1, false, 2, 2, "scan_incomplete_no_click"),
            (0, true, 2, 2, "no_supported_approval"),
            (0, true, 2, 0, "renderer_tree_unavailable"),
            (0, true, 0, 0, "cursor_window_minimized"),
            (1, true, 13, 13, "scan_incomplete_no_click"),
            (-1, true, 2, 2, "scan_incomplete_no_click"),
        ]
        for (index, test) in scanCases.enumerated() {
            check(ApprovalPolicy.scanState(candidateCount: test.0, complete: test.1, scannedWindows: test.2, rendererNodes: test.3) == test.4,
                  "multiwindow scan outcome \(index): \(test.4)")
        }
        for label in ["Run ↵", "Run⏎", "Run\n↩", "允许一次 ↵"] {
            var withShortcut = good
            withShortcut.children[2].label = label
            check(ApprovalPolicy.match(withShortcut) != nil, "exact native run label with return glyph: \(label)")
        }
        for label in ["Always Run ↵", "Run all ↵", "Run Enter", "Run ↵ ↵", "Do not Run"] {
            var misleading = good
            misleading.children[2].label = label
            check(ApprovalPolicy.match(misleading) == nil, "ambiguous or permanent button rejected: \(label)")
        }
        var longCard = good
        longCard.children.insert(contentsOf: (0..<400).map { _ in Node(role: "AXStaticText", label: "x") }, at: 1)
        check(ApprovalPolicy.match(longCard) != nil, "long syntax-highlighted command beyond 200 AX nodes")
        longCard.children.append(contentsOf: (0..<1600).map { _ in Node(role: "AXGroup") })
        check(ApprovalPolicy.match(longCard) == nil, "oversized AX card remains rejected")
        var wrong = good
        wrong.classes = []
        check(ApprovalPolicy.match(wrong) == nil, "generic web/editor buttons rejected")
        wrong = good
        wrong.classes = ["ui-shell-tool-call"]
        check(ApprovalPolicy.match(wrong) == nil, "completed or automatic tool is not an approval")
        wrong = good
        wrong.children[2].label = "Always Run"
        check(ApprovalPolicy.match(wrong) == nil, "never click permanent or session allow")
        wrong = good
        wrong.children[2].enabled = false
        check(ApprovalPolicy.match(wrong) == nil, "disabled button rejected")
        wrong = good
        wrong.children.append(wrong.children[2])
        check(ApprovalPolicy.match(wrong) == nil, "ambiguous approval buttons rejected")
        wrong = good
        wrong.children[0].label = ""
        check(ApprovalPolicy.match(wrong) == nil, "missing operation content rejected")
        wrong = good
        wrong.children[0].label = String(repeating: "x", count: 12001)
        check(ApprovalPolicy.match(wrong) == nil, "truncated operation must not be approved")
        func can(_ process: Bool = true, _ window: Bool = true, _ elements: Bool = true,
                 _ visible: Bool = true, _ enabled: Bool = true, _ elapsed: TimeInterval = 1,
                 _ active: Bool = true, current: ApprovalMatch? = match) -> Bool {
            ApprovalPolicy.permitsClick(original: match, current: current, sameProcess: process,
                sameWindow: window, sameElements: elements, visible: visible, enabled: enabled,
                elapsed: elapsed, active: active)
        }
        check(can(), "unchanged uniquely matched candidate eligible after explicit decision")
        check(!can(false), "restarted or replaced process rejected")
        check(!can(true, false), "different window rejected")
        check(!can(true, true, false), "replaced AX element rejected")
        check(!can(true, true, true, false), "hidden/minimized target rejected")
        check(!can(true, true, true, true, false), "disabled target rejected")
        check(!can(true, true, true, true, true, 91), "expired decision rejected")
        check(!can(true, true, true, true, true, 1, false), "stopped or unauthorized bridge rejected")
        check(!can(current: nil), "missing original card rejected")
        wrong = good
        wrong.children[0].label = "printf CHANGED_COMMAND"
        check(!can(current: ApprovalPolicy.match(wrong)), "changed command cannot reuse approval")
        let id = UUID()
        check(try IslandProtocol.decision(response("approve", id: id), expected: id) == .allow, "explicit one-time approve")
        check(try IslandProtocol.decision(response("deny", id: id), expected: id) == .deny, "explicit deny")
        check(try IslandProtocol.decision(response("cancel", id: id), expected: id) == .dismissed, "cancel is not a native denial or approval")
        let invalid: [Data] = [Data(), Data("{}".utf8), Data("null".utf8), response("approveForSession", id: id),
            response("answer", id: id), response("approve", id: UUID()),
            try JSONSerialization.data(withJSONObject: ["requestID": id.uuidString, "decision": ["approve": [:], "deny": [:]]]),
            try JSONSerialization.data(withJSONObject: ["requestID": id.uuidString, "decision": ["approve": [:]], "updatedInput": ["command": "changed"]])]
        for (index, data) in invalid.enumerated() {
            do { _ = try IslandProtocol.decision(data, expected: id); check(false, "invalid decision \(index)") }
            catch { check(true, "invalid decision \(index) rejected") }
        }
        let request = IslandProtocol.request(id: id, content: "printf test", windowLabel: "isolated test", rejectLabel: "Skip")
        let intervention = request["intervention"] as! [String: Any]
        let options = intervention["options"] as! [[String: String]]
        check(options.map { $0["id"]! } == ["approve", "deny"], "only one-time allow/deny offered")
        let token = CancellationToken()
        check(!token.isCancelled, "request initially active")
        token.cancel()
        check(token.isCancelled, "cancellation observed")
        var deep = fixture()
        for _ in 0..<50 { deep = Node(role: "AXGroup", children: [deep]) }
        check(deep.boundedFlatten() == nil, "deep tree rejected before recursive expansion")
        try RuntimeTests.run()
        try TransportTests.run()
        RelayTests.run()
        CardProfileTests.run()
        AXChildReaderTests.run()
        FileApprovalTests.run()
        CompactFileTests.run()
        ScannerIntegrationTests.run()
        try MCPProfileTests.run()
        FlattenedMCPTests.run()
        try NativeSummaryTests.run()
        try NativeFileTests.run()
        try LocalizedApprovalTests.run()
        try CurrentCompatibilityTests.run()
        try CurrentShellLiveTests.run()
        try AgentTrayTests.run()
        try AgentsSummaryTests.run()
        try AgentsMCPTests.run()
        try AgentQuestionTests.run()
        try BackgroundApprovalTests.run()
        try ApprovalHistoryTests.run()
        check(try MCPProbeClient.invoke(arguments: MCPProfileTests.arguments, rejectRequest: true), "local MCP fixture rejects unsupported tool calls")
        try ScanRoundtripTests.run()
        try ScanEvidenceTests.run()
        DiagnosticModeTests.run()
        SelfReferenceTests.run()
        try ShellRowTests.run()
        let report: [String: Any] = ["unit_checks_passed": count, "native_cursor_ui_verified": false,
            "real_ping_island_click_verified": false, "scope": "synthetic native-card, protocol, memory preferences, mock login item and isolated socket tests; no live approvals or login registrations"]
        let url = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("build/unit-test-results.json")
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: url)
        print("\(count) checks passed; no live Cursor controls or Ping Island approvals were clicked.")
    }
}
