import Foundation
import ApplicationServices

enum MCPProfileTests {
    static let marker = "MCP_APPROVAL_SAFE_ECHO"
    static let arguments = "{\n  \"message\": \"MCP_APPROVAL_SAFE_ECHO\"\n}"
    static func fixture() -> Node {
        Node(role: "AXGroup", classes: [FileApprovalProfile.row, FileApprovalProfile.transcriptRow], children: [
            Node(role: "AXGroup", classes: [MCPApprovalProfile.line], children: [
                Node(role: "AXStaticText", classes: [MCPApprovalProfile.action], label: "Running"),
                Node(role: "AXGroup", classes: [MCPApprovalProfile.details], children: [
                    Node(role: "AXStaticText", classes: [MCPApprovalProfile.strong], label: "approval_probe"),
                    Node(role: "AXStaticText", label: " in approval-probe")
                ])
            ]),
            Node(role: "AXStaticText", classes: [MCPApprovalProfile.code], label: arguments),
            Node(role: "AXGroup", classes: [MCPApprovalProfile.footer], children: [
                Node(role: "AXButton", classes: ["ui-button"], label: "Skip"),
                Node(role: "AXButton", classes: ["ui-button"], label: "Run ⏎")
            ]),
            Node(role: "AXStaticText", label: "Explicit confirmation is required for this isolated test.")
        ])
    }

    static func raw(identitySeed: pid_t = -50000, snapshot: Node? = nil) -> RawAXFixture {
        let fixture = RawAXFixture(identitySeed: identitySeed)
        fixture.version = "3.32.24"
        func add(_ node: Node) -> AXUIElement {
            let element = fixture.element(node.role, classes: node.classes, title: node.label.isEmpty ? nil : node.label)
            fixture.value(element, kAXEnabledAttribute, node.enabled ? kCFBooleanTrue : kCFBooleanFalse)
            if node.role == "AXStaticText" { fixture.value(element, kAXValueAttribute, node.label as CFString) }
            if node.classes.contains(MCPApprovalProfile.code) { fixture.text = element }
            if node.role == "AXButton" && node.label == "Run ⏎" { fixture.run = element }
            if node.role == "AXButton" && node.label == "Skip" { fixture.skip = element }
            fixture.children(element, node.children.map(add))
            return element
        }
        fixture.card = add(snapshot ?? self.fixture())
        let toolbar = fixture.element("AXToolbar")
        fixture.children(fixture.window, [toolbar])
        fixture.contents(fixture.window, [fixture.card])
        return fixture
    }

    static func match(_ node: Node, version: String? = "3.32.24") -> ApprovalMatch? {
        ApprovalPolicy.match(node, cursorVersion: version)
    }

    static func run() throws {
        let good = fixture()
        let result = match(good)!
        let flat = good.boundedFlatten()!
        Tests.check(result.kind == .mcp, "MCP pending input is not classified as terminal or Edit")
        Tests.check(flat[result.approveIndex].label == "Run ⏎" && flat[result.rejectIndex].label == "Skip", "MCP gate binds to its exact native footer buttons")
        Tests.check(result.content.contains(arguments), "MCP arguments preserved verbatim without normalization or omission")
        Tests.check(result.content.contains("approval_probe") && result.content.contains("approval-probe"), "island message identifies visible service and tool")
        Tests.check((0..<30).allSatisfy { _ in match(good) == result }, "MCP snapshot and payload stable across scans")
        for version: String? in [nil, "3.32.10", "3.32.25", ""] {
            Tests.check(match(good, version: version) == nil, "MCP renderer profile is pinned to the supported version")
        }
        var changed = good
        changed.classes = []
        Tests.check(match(changed) == nil, "generic chat group is not an MCP approval")
        changed = good; changed.role = "AXWebArea"
        Tests.check(match(changed) == nil, "entire page cannot become one approval")
        changed = good; changed.children[0].classes = []
        Tests.check(match(changed) == nil, "MCP header marker is mandatory")
        changed = good; changed.children[0].children[0].label = "Completed"
        Tests.check(match(changed) == nil, "completed status not reused as pending")
        changed = good; changed.children[0].children[1].children[0].classes = []
        Tests.check(match(changed) == nil, "display tool name must come from its own native strong marker")
        changed = good; changed.children[0].children[1].children[1].label = " in approval-probe: ERROR"
        Tests.check(match(changed) == nil, "MCP error text is not silently ignored in header")
        changed = good; changed.children[1].classes = []
        Tests.check(match(changed) == nil, "Running and Run/Skip without pending argument marker is insufficient")
        for invalid in ["", "{}", "[]", "null", "{\"message\":", "{\"a\":1} trailing", "{\"a\":1}{\"b\":2}", String(repeating: "x", count: 17000)] {
            changed = good; changed.children[1].label = invalid
            Tests.check(match(changed) == nil, "missing truncated or malformed MCP arguments fail closed")
        }
        changed = good; changed.children[1].role = "AXTextArea"
        Tests.check(match(changed) == nil, "editable argument input cannot be treated as immutable approval")
        changed = good; changed.children[2].classes = []
        Tests.check(match(changed) == nil, "approval-specific transcript footer is mandatory")
        changed = good; changed.children[2].children[1].enabled = false
        Tests.check(match(changed) == nil, "disabled or queued MCP Run is not clickable")
        changed = good; changed.children[2].children[0].enabled = false
        Tests.check(match(changed) == nil, "disabled Skip rejects the whole pair")
        changed = good; changed.children[2].children[1].label = "Always Run"
        Tests.check(match(changed) == nil, "permanent allow is never the target")
        changed = good; changed.children[2].children.append(Node(role: "AXButton", classes: ["ui-button"], label: "Always Run"))
        Tests.check(match(changed) == nil, "additional permission scope button makes layout unsupported")
        changed = good; let outsideRun = changed.children[2].children.removeLast(); changed.children.append(outsideRun)
        Tests.check(match(changed) == nil, "Run outside footer cannot substitute for gated action")
        changed = good; changed.children.append(good)
        Tests.check(match(changed) == nil, "two nested requests cannot be batch-approved")
        changed = good; changed.children.append(good.children[1])
        Tests.check(match(changed) == nil, "multiple argument blocks cannot share one confirmation")
        changed = good; changed.children[0].children[1].children[0].label = "changed_tool"
        Tests.check(match(changed)?.fingerprint != result.fingerprint, "tool name change invalidates original approval")
        changed = good; changed.children[0].children[1].children[1].label = " in different-server"
        Tests.check(match(changed)?.fingerprint != result.fingerprint, "server change invalidates original approval")
        changed = good; changed.children[1].label = "{\"message\":\"different\"}"
        Tests.check(match(changed)?.fingerprint != result.fingerprint, "argument change invalidates original approval")
        changed = good; changed.children[3].label = "Different native risk reason"
        Tests.check(match(changed)?.fingerprint != result.fingerprint, "native warning change invalidates original approval")
        Tests.check(result.content.contains(good.children[3].label), "island message includes original native risk warning verbatim")
        changed = good; changed.children.removeLast()
        Tests.check(match(changed) == nil, "missing native warning is not silently omitted")
        changed = good; changed.children[3].role = "AXLink"
        Tests.check(match(changed) == nil, "unreadable warning structure fails closed")
        changed = good; changed.children[3].label = String(repeating: "x", count: 8193)
        Tests.check(match(changed) == nil, "oversized risk warning is not truncated into an approval")
        let labelsOnly = Node(role: "AXGroup", children: good.children)
        Tests.check(match(labelsOnly) == nil, "plain labels cannot impersonate a transcript approval row")
        let diagnostics = MCPApprovalProfile.diagnostics(good, cursorVersion: "3.32.24")
        Tests.check(diagnostics["parameter_blocks"] == 1 && diagnostics["approval_footers"] == 1, "MCP diagnostics identify the specific shape without text")
        Tests.check(!String(describing: diagnostics).contains(marker), "MCP diagnostic fields exclude payload")
        let request = IslandProtocol.request(id: UUID(), content: result.content, windowLabel: "test", rejectLabel: "Skip", kind: result.kind)
        Tests.check((request["metadata"] as? [String: String])?["approval_kind"] == "mcp", "MCP type survives approval transport")
        Tests.check(((request["intervention"] as? [String: Any])?["title"] as? String)?.contains("MCP") == true, "island title honestly identifies MCP request")
        let rawFixture = raw()
        let actualScan = rawFixture.scanner().scan()
        Tests.check(actualScan.candidates.count == 1 && !actualScan.truncated && actualScan.state == "recognized_mcp_approval", "MCP raw AX tree traverses production scanner through Contents")
        Tests.check(actualScan.candidates.first?.allow == rawFixture.run && actualScan.candidates.first?.deny == rawFixture.skip, "production capture indices target exact MCP controls")
        let evidence = try JSONSerialization.data(withJSONObject: actualScan.scanEvidence)
        Tests.check(!String(decoding: evidence, as: UTF8.self).contains(marker), "live-style scan evidence excludes MCP arguments")
        let parameters = "{\"filter\":{\"nested\":[1,true,null,\"x\"]}}"
        var nested = good; nested.children[1].label = parameters
        Tests.check(match(nested)?.content.contains(parameters) == true, "nested objects and arrays preserved as exact visible JSON")
        Tests.check(ApprovalPolicy.reliableScan(state: actualScan.state, truncated: false), "MCP recognized state reaches the same production relay gate used by App")
        Tests.check(!ApprovalPolicy.reliableScan(state: actualScan.state, truncated: true), "MCP type cannot override incomplete scan")
        Tests.check(!ApprovalPolicy.reliableScan(state: "ambiguous_multiple_approvals", truncated: false), "ambiguous MCP queue cannot reach relay")
        let actual = actualScan.candidates[0]
        let diagnostic = BridgeRunMode(arguments: ["app", "--diagnostics-only"])
        var disabledRelay = ApprovalRelay<LiveCandidate>()
        Tests.check(disabledRelay.observe(card: actual, reliable: true, enabled: diagnostic.mayForward(requested: true, trusted: true), now: 0).start == nil, "existing read-only mode never starts MCP approval automatically")
        var diagnosticPresses = 0
        let diagnosticResult = NativeDecisionGate.perform(.allow, original: actual, scan: actualScan, access: AXAccess(source: rawFixture.source), elapsed: 1,
            active: diagnostic.mayForward(requested: true, trusted: true), press: { _ in diagnosticPresses += 1; return .success })
        Tests.check(diagnosticResult == nil && diagnosticPresses == 0, "MCP support cannot bypass diagnostic no-click policy")
        let replaced = raw(identitySeed: -70000)
        replaced.children(replaced.window, [rawFixture.card, replaced.card])
        replaced.values.merge(rawFixture.values) { existing, _ in existing }
        replaced.contents(replaced.window, [replaced.card])
        let ambiguous = replaced.scanner().scan()
        Tests.check(ambiguous.state == "ambiguous_multiple_approvals" && ambiguous.candidates.count == 2, "two distinct visible MCP requests cannot be implicitly batched")
        let other = raw(identitySeed: -80000)
        let otherScan = other.scanner().scan()
        Tests.check(!NativeDecisionGate.valid(original: actual, scan: otherScan, access: AXAccess(source: other.source), elapsed: 1, active: true), "same JSON in a different AX card cannot inherit old approval")
    }
}
