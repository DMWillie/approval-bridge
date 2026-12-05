import Foundation
import ApplicationServices

enum FlattenedMCPTests {
    static func fixture() -> Node {
        Node(role: "AXGroup", classes: [FileApprovalProfile.row, FileApprovalProfile.transcriptRow], children: [
            Node(role: "AXGroup", classes: [MCPApprovalProfile.line], children: [
                Node(role: "AXStaticText", label: "Running "),
                Node(role: "AXStaticText", label: "approval_probe in approval-probe")
            ]),
            Node(role: "AXStaticText", classes: [MCPApprovalProfile.code], label: MCPProfileTests.arguments),
            Node(role: "AXGroup", children: [
                Node(role: "AXButton", classes: ["ui-button"], label: "Skip"),
                Node(role: "AXButton", classes: ["ui-button"], label: "Run ⏎")
            ]),
            Node(role: "AXStaticText", label: "Explicit confirmation is required for this isolated test.")
        ])
    }

    static func match(_ root: Node, version: String? = "3.32.24") -> ApprovalMatch? {
        ApprovalPolicy.match(root, cursorVersion: version)
    }
    static func raw(seed: pid_t = -50000) -> RawAXFixture {
        MCPProfileTests.raw(identitySeed: seed, snapshot: fixture())
    }

    static func probe(to url: URL) throws {
        let fixture = raw()
        let scan = fixture.scanner().scan()
        let row: [String: Any] = ["case": "native MCP header and pending JSON retained, decorative tool/footer wrappers absent",
            "matched": scan.candidates.count == 1 && !scan.truncated, "scan_state": scan.state,
            "candidates": scan.candidates.count, "card_diagnostics": scan.cardDiagnostics,
            "boundary": "production scanner with isolated raw AX; no real Cursor, Ping Island or iWiki"]
        try JSONSerialization.data(withJSONObject: row, options: [.prettyPrinted, .sortedKeys]).write(to: url)
        print(String(data: try JSONSerialization.data(withJSONObject: row, options: [.sortedKeys]), encoding: .utf8)!)
    }

    static func run() {
        let good = fixture()
        guard let matched = match(good) else { Tests.check(false, "flattened native MCP fixture must match"); return }
        let nodes = good.boundedFlatten()!
        Tests.check(nodes.filter { $0.classes.contains(MCPApprovalProfile.strong) }.isEmpty && nodes.filter { $0.classes.contains(MCPApprovalProfile.footer) }.isEmpty, "regression reproduces both absent wrappers, not a fully marked ideal fixture")
        Tests.check(nodes[matched.approveIndex].label == "Run ⏎" && nodes[matched.rejectIndex].label == "Skip", "flattened profile binds exact native controls")
        Tests.check(matched.content.contains(MCPProfileTests.arguments) && matched.content.contains(good.children[3].label), "arguments and original warning remain exact")
        Tests.check((0..<20).allSatisfy { _ in match(good) == matched }, "flattened profile fingerprint deterministic")
        var modified = good
        modified.children[0].children[0].label = "Running"
        Tests.check(match(modified) != nil, "known AX text boundary may omit one visual separator but not tool or service")
        modified = good
        modified.children[0] = Node(role: "AXStaticText", classes: [MCPApprovalProfile.line], label: "Running approval_probe in approval-probe")
        Tests.check(match(modified) != nil, "merged full accessible header is parsed without inner span markers")
        for version: String? in [nil, "3.32.25", "", "3.32.10"] {
            Tests.check(match(good, version: version) == nil, "flattened profile remains pinned to verified renderer version")
        }
        for title in ["Completed approval_probe in approval-probe", "Running  approval_probe in approval-probe", "Running approval_probe in approval-probe extra", "Running approval_probe in bad server", "Running approval_probe in approval-probe in other", "Runningevil in server"] {
            modified = good
            modified.children[0] = Node(role: "AXStaticText", classes: [MCPApprovalProfile.line], label: title)
            Tests.check(match(modified) == nil, "ambiguous or nonpending flattened header rejected")
        }
        modified = good; modified.classes = []
        Tests.check(match(modified) == nil, "arbitrary webpage text cannot become a pending MCP row")
        modified = good; modified.children[0].classes = []
        Tests.check(match(modified) == nil, "outer native header is still mandatory")
        modified = good; modified.children[1].classes = []
        Tests.check(match(modified) == nil, "native pending parameter marker is still mandatory")
        for content in ["", "{}", "[]", "null", "{\"m\":", "{\"m\":1}trailing"] {
            modified = good; modified.children[1].label = content
            Tests.check(match(modified) == nil, "invalid or incomplete MCP parameters cannot be approved")
        }
        modified = good; modified.children[2].children[1].enabled = false
        Tests.check(match(modified) == nil, "disabled Run remains blocked")
        modified = good; modified.children[2].children[0].enabled = false
        Tests.check(match(modified) == nil, "disabled Skip remains blocked")
        modified = good; modified.children[2].children[1].label = "Always Run"
        Tests.check(match(modified) == nil, "permanent allow never substitutes for Run")
        modified = good; modified.children[2].children.append(modified.children[2].children[1])
        Tests.check(match(modified) == nil, "duplicate Run cannot be selected arbitrarily")
        modified = good; let run = modified.children[2].children.removeLast(); modified.children[0].children.append(run)
        Tests.check(match(modified) == nil, "button inside header cannot act as approval")
        modified = good; modified.children.swapAt(1, 2)
        Tests.check(match(modified) == nil, "controls preceding arguments do not match known native pending layout")
        modified = good; modified.children.removeLast()
        Tests.check(match(modified) == nil, "risk explanation must remain visible and complete")
        modified = good; modified.children.swapAt(2, 3)
        Tests.check(match(modified) == nil, "explanation from before the approval gate cannot be borrowed")
        modified = good; modified.children[3].label = String(repeating: "x", count: 8193)
        Tests.check(match(modified) == nil, "warning is not silently truncated")
        modified = good; modified.children.append(good)
        Tests.check(match(modified) == nil, "two nested requests cannot share one grant")
        modified = good; modified.children.append(good.children[1])
        Tests.check(match(modified) == nil, "two distinct parameter blocks rejected")
        modified = good; modified.children[2].children.append(Node(role: "AXPopUpButton", label: "scope"))
        Tests.check(match(modified) == nil, "unknown permission scope control rejected")
        modified = good; modified.children[0].label = "Running conflicting in service"
        Tests.check(match(modified) == nil, "parent header and child text conflict rejected")
        modified = good; modified.children[2].label = "unreadable instruction"
        Tests.check(match(modified) == nil, "text not accounted for in original row cannot be silently dropped")
        modified = good; modified.children[1].label = "{\"message\":\"changed\"}"
        Tests.check(match(modified)?.fingerprint != matched.fingerprint, "changed JSON revokes previous grant")
        modified = good; modified.children[3].label = "Different security warning"
        Tests.check(match(modified)?.fingerprint != matched.fingerprint, "changed native risk explanation revokes grant")
        modified = good
        modified.children[3] = Node(role: "AXGroup", children: [Node(role: "AXStaticText", label: "Do not"), Node(role: "AXStaticText", label: "approve")])
        let segmented = match(modified)
        Tests.check(segmented?.content.contains("Do not\napprove") == true, "segmented risk text preserves leaf boundaries without joining words")
        Tests.check(segmented?.content.contains("Do notapprove") == false, "risk fragments are not silently concatenated")
        modified = good
        modified.children[1] = Node(role: "AXGroup", classes: [MCPApprovalProfile.code], label: "different parameters", children: [Node(role: "AXStaticText", label: MCPProfileTests.arguments)])
        Tests.check(match(modified) == nil, "parameter container and children must agree exactly")
        let raw = raw()
        let scan = raw.scanner().scan()
        Tests.check(scan.candidates.count == 1 && scan.state == "recognized_mcp_approval" && !scan.truncated, "raw AX capture reaches production MCP matching without wrappers")
        Tests.check(scan.candidates.first?.allow == raw.run && scan.candidates.first?.deny == raw.skip, "production matching keeps exact button identities")
        let privacy = String(describing: FlattenedMCPProfile.diagnostics(good))
        Tests.check(!privacy.contains(MCPProfileTests.marker) && !privacy.contains("approval-probe"), "shape-only diagnostics contain no parameters or server text")
    }
}
