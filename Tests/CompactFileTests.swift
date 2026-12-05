import Foundation

enum CompactFileTests {
    static func fixture(action: String = "Edit", path: String = "/example/outside/test.cjs", childrenVisible: Bool = true) -> Node {
        var row = FileApprovalTests.fixture(action: action, path: path,
            reason: action == "Edit" ? FileApprovalProfile.editReason : FileApprovalProfile.createReason)
        row.children[0] = Node(role: "AXButton", classes: CompactFileHeader.headerClasses.sorted(), label: action + " " + path,
            children: childrenVisible ? [Node(role: "AXStaticText", label: action),
                Node(role: "AXStaticText", label: " "),
                Node(role: "AXStaticText", classes: [CompactFileHeader.pathClass], label: path)] : [])
        return row
    }

    static func match(_ row: Node, version: String? = "3.32.10") -> ApprovalMatch? {
        ApprovalPolicy.match(row, cursorVersion: version)
    }

    static func run() {
        let row = fixture()
        let matched = match(row)!
        let nodes = row.boundedFlatten()!
        Tests.check(nodes.filter { $0.role == "AXButton" }.count == 4, "real-shape compact fixture includes the fourth file-open button")
        Tests.check(FileApprovalProfile.diagnostics(row)["tool_lines"] == 0, "compact fixture has no separated line/action/path markers")
        Tests.check(nodes[matched.approveIndex].label == "Run ⏎" && nodes[matched.rejectIndex].label == "Skip", "compact matching never presses the fourth header button")
        Tests.check(matched.kind == .fileEdit && matched.content.contains("/example/outside/test.cjs"), "compact target preserves file type and entire path")
        Tests.check((0..<25).allSatisfy { _ in match(row) == matched }, "compact snapshot fingerprint stable across scans")
        Tests.check(match(fixture(childrenVisible: false)) != nil, "flattened AX header with exact full accessible label supported")
        for action in ["Write", "Create"] {
            Tests.check(match(fixture(action: action))?.kind == .fileCreate, "compact creation binds warning and action: \(action)")
        }
        for version: String? in [nil, "", "3.32.9", "3.32.11", "4.0.0"] {
            Tests.check(match(row, version: version) == nil, "generated marker compatibility is pinned: \(version ?? "unknown")")
        }
        Tests.check(ApprovalPolicy.match(FileApprovalTests.fixture(), cursorVersion: nil) != nil, "standard semantic profile remains supported independently")
        var changed = row
        changed.children[0].classes.removeLast()
        Tests.check(match(changed) == nil, "header with missing verified class is not treated as file target")
        changed = row
        changed.children[0].classes.append("ui-button")
        Tests.check(match(changed) == nil, "action button cannot masquerade as file-open header")
        changed = row
        changed.children[0].enabled = false
        Tests.check(match(changed) == nil, "disabled compact header rejected")
        changed = row
        changed.children[0].role = "AXGroup"
        Tests.check(match(changed) == nil, "fourth button shape required, not arbitrary group text")
        changed = row
        changed.children[0].label = ""
        Tests.check(match(changed) == nil, "missing full header label never inferred from screenshot")
        changed = row
        changed.children[0].label = "Edit /example/DIFFERENT.cjs"
        Tests.check(match(changed) == nil, "conflicting accessible name and displayed path rejected")
        changed = row
        changed.children[0].children[2].label = "/example/DIFFERENT.cjs"
        Tests.check(match(changed) == nil, "path subnode cannot disagree with full header")
        changed = row
        changed.children[0].children.remove(at: 1)
        Tests.check(match(changed) != nil, "AX may omit separator-only static text without changing target")
        changed = row
        changed.children[0].children.append(Node(role: "AXStaticText", label: "unexpected"))
        Tests.check(match(changed) == nil, "extra ambiguous header text rejected")
        changed = row
        changed.children[0].children.append(Node(role: "AXButton", label: "hidden control"))
        Tests.check(match(changed) == nil, "nested button inside compact header rejected")
        changed = row
        changed.children[0].children.append(Node(role: "AXGroup", label: "/example/DIFFERENT.cjs"))
        Tests.check(match(changed) == nil, "non-static labelled descendant cannot hide contradictory target")
        changed = row
        changed.children[0].children.append(Node(role: "AXImage", label: "another operation"))
        Tests.check(match(changed) == nil, "unknown descendant role cannot be ignored")
        changed = row
        changed.children.append(row.children[0])
        Tests.check(match(changed) == nil, "two compact file headers cannot share one approval")
        changed = row
        changed.children.append(Node(role: "AXButton", label: "other"))
        Tests.check(match(changed) == nil, "unclassified fifth button not ignored")
        changed = row
        changed.children[1].children[1].label = "Always Run"
        Tests.check(match(changed) == nil, "compact profile never treats permanent allow as Run")
        changed = row
        changed.children[1].children[1].enabled = false
        Tests.check(match(changed) == nil, "compact profile refuses disabled Run")
        changed = row
        changed.children[3].classes = []
        Tests.check(match(changed) == nil, "compact profile still requires native safety settings marker")
        changed = row
        changed.children[2].label = "This edits a protected config file."
        Tests.check(match(changed) == nil, "compact profile does not generalize other protection scopes")
        changed = row
        changed.children.append(Node(role: "AXGroup", classes: [FileApprovalProfile.line]))
        Tests.check(match(changed) == nil, "mixed semantic and compact targets cannot be combined")
        for path in ["relative.cjs", "/example/a…cjs", "/example/a.cjs ", "/example/a.cjs\n", "/example/../a.cjs", "/example/\u{202E}a.cjs"] {
            Tests.check(match(fixture(path: path)) == nil, "compact path fidelity check: \(path.debugDescription)")
        }
        Tests.check(match(fixture(path: "/example/合法 路径/test.cjs")) != nil, "compact full Unicode path remains exact")
        let diagnostics = FileApprovalProfile.diagnostics(row, cursorVersion: "3.32.10")
        Tests.check(diagnostics["header_buttons"] == 1 && diagnostics["parse_valid"] == 1, "compact diagnosis distinguishes verified header from three-button profile")
        Tests.check(!String(describing: diagnostics).contains("/example/"), "compact diagnostics do not log file paths or titles")
        Tests.check(match(fixture(path: "/example/new.cjs"))?.fingerprint != matched.fingerprint, "changing compact path invalidates previous request snapshot")
    }
}
