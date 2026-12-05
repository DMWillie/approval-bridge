import Foundation
import ApplicationServices

enum ShellRowTests {
    static let command = "printf 'RAW_AX_SAFE_TEST\\n'"
    static let reason = "This harmless test requests explicit confirmation."

    static func fixture() -> Node {
        let code = Node(role: "AXGroup", classes: ShellRowProfile.commandClasses.sorted(), children: [
            Node(role: "AXStaticText", label: "$"), Node(role: "AXStaticText", label: " "),
            Node(role: "AXStaticText", label: "printf"), Node(role: "AXStaticText", label: " "),
            Node(role: "AXStaticText", label: "'RAW_AX_SAFE_TEST\\n'")
        ])
        let controls = Node(role: "AXGroup", children: [
            Node(role: "AXPopUpButton", label: "Auto-review"),
            Node(role: "AXPopUpButton", label: "with Sandbox"),
            Node(role: "AXButton", classes: ["ui-button", CardProfiles.skip], label: "Skip"),
            Node(role: "AXButton", classes: ["ui-button", CardProfiles.run], label: "Run ⏎")
        ])
        return Node(role: "AXGroup", classes: [FileApprovalProfile.row, FileApprovalProfile.transcriptRow], children: [
            Node(role: "AXGroup", classes: ShellRowProfile.riskStackClasses.sorted(), children: [
                Node(role: "AXGroup", children: [Node(role: "AXStaticText", label: "Safe test summary"), code, controls]),
                Node(role: "AXGroup", classes: ShellRowProfile.riskClasses.sorted(), children: [Node(role: "AXStaticText", label: reason)])
            ])
        ])
    }

    static func match(_ node: Node, version: String? = "3.32.24") -> ApprovalMatch? {
        ApprovalPolicy.match(node, cursorVersion: version)
    }

    static func raw(seed: pid_t = -50000) -> RawAXFixture {
        let f = RawAXFixture(identitySeed: seed)
        f.version = "3.32.24"
        func create(_ node: Node) -> AXUIElement {
            let result = f.element(node.role, classes: node.classes, title: node.label.isEmpty ? nil : node.label)
            f.value(result, kAXEnabledAttribute, node.enabled ? kCFBooleanTrue : kCFBooleanFalse)
            if node.role == "AXStaticText" { f.value(result, kAXValueAttribute, node.label as CFString) }
            if node.classes.contains(CardProfiles.run) { f.run = result }
            if node.classes.contains(CardProfiles.skip) { f.skip = result }
            if node.label == "'RAW_AX_SAFE_TEST\\n'" { f.text = result }
            f.children(result, node.children.map(create))
            return result
        }
        f.card = create(fixture())
        let toolbar = f.element("AXToolbar")
        f.children(f.window, [toolbar])
        f.contents(f.window, [f.window, f.card])
        return f
    }

    static func run() throws {
        let root = fixture()
        let matched = match(root)!
        let nodes = root.boundedFlatten()!
        Tests.check(matched.kind == .terminal, "shell native transcript row is not misclassified as MCP or file")
        Tests.check(!nodes.contains(where: { $0.classes.contains(CardProfiles.shellRoot) || $0.classes.contains(CardProfiles.toolCard) }), "regression fixture reproduces absent shell/tool-card outer markers")
        Tests.check(matched.content.contains(command) && matched.content.contains(reason), "full command whitespace and risk warning preserved verbatim")
        Tests.check(nodes[matched.approveIndex].classes.contains(CardProfiles.run) && nodes[matched.rejectIndex].classes.contains(CardProfiles.skip), "native allow/deny target only the exact shell pair")
        Tests.check(![matched.approveIndex, matched.rejectIndex].contains(where: { nodes[$0].role == "AXPopUpButton" }), "mode and sandbox selectors never become approval targets")
        Tests.check((0..<25).allSatisfy { _ in match(root) == matched }, "row snapshot fingerprint remains stable")
        for version: String? in [nil, "3.32.10", "3.32.25"] {
            Tests.check(match(root, version: version) == nil, "style-based extraction pinned to checked renderer version")
        }
        var changed = root
        changed.classes = []
        Tests.check(match(changed) == nil, "arbitrary container with Run/Skip rejected")
        changed = root; changed.children[0].classes = []
        Tests.check(match(changed) == nil, "missing native risk wrapper prevents guessing reason association")
        changed = root; changed.children[0].children[0].children[1].classes = []
        Tests.check(match(changed) == nil, "missing native code region prevents reconstructing command from summary")
        changed = root; changed.children[0].children[1].classes = []
        Tests.check(match(changed) == nil, "missing risk region cannot be replaced by nearby chat text")
        changed = root; changed.children[0].children[0].children[1].children[0].label = "#"
        Tests.check(match(changed) == nil, "no known shell prompt means unknown rendered command shape")
        changed = root; changed.children[0].children[0].children[1].children[4].label = "'TRUNCATED…'"
        Tests.check(match(changed) == nil, "explicit truncation cannot be approved")
        changed = root; changed.children[0].children[1].children[0].label = ""
        Tests.check(match(changed) == nil, "empty native risk reason rejected")
        changed = root; changed.children[0].children[1].children[0].label = String(repeating: "x", count: 4097)
        Tests.check(match(changed) == nil, "oversized risk text not cut down silently")
        changed = root; changed.children[0].children[0].children[1].children.append(Node(role: "AXButton", label: "extra"))
        Tests.check(match(changed) == nil, "command containing hidden interactive control fails closed")
        changed = root; changed.children[0].children[0].children[1].children[4].label = "'CHANGED'"
        Tests.check(match(changed)?.fingerprint != matched.fingerprint, "command change invalidates original decision")
        changed = root; changed.children[0].children[1].children[0].label = "New risk statement"
        Tests.check(match(changed)?.fingerprint != matched.fingerprint, "risk change invalidates original decision")
        changed = root; changed.children[0].children[0].children[2].children[0].label = "Ask every time"
        Tests.check(match(changed)?.fingerprint != matched.fingerprint, "mode selector changes also invalidate snapshot")
        changed = root; changed.children[0].children[0].children[2].children[3].enabled = false
        Tests.check(match(changed) == nil, "disabled Run cannot be activated")
        changed = root; changed.children[0].children[0].children[2].children[3].label = "Always Run"
        Tests.check(match(changed) == nil, "permanent permission never selected")
        changed = root; changed.children[0].children[0].children[2].children.append(Node(role: "AXButton", classes: [CardProfiles.run], label: "Run", enabled: false))
        Tests.check(match(changed) == nil, "even disabled duplicate Run makes identity ambiguous")
        changed = root; changed.children.append(root)
        Tests.check(match(changed) == nil, "nested transcript rows cannot share approval")
        changed = root; let code = changed.children[0].children[0].children.remove(at: 1); changed.children.append(code)
        Tests.check(match(changed) == nil, "code outside native risk wrapper is not associated by position")
        changed = root; let risk = changed.children[0].children.removeLast(); changed.children.append(risk)
        Tests.check(match(changed) == nil, "risk in neighboring region cannot be borrowed")
        changed = root; let run = changed.children[0].children[0].children[2].children.removeLast(); changed.children.append(run)
        Tests.check(match(changed) == nil, "native Run outside wrapper cannot control this command")
        changed = root; changed.children.append(Node(role: "AXMenuItem", label: "Open menu"))
        Tests.check(match(changed) == nil, "open selector menu suspends matching rather than clicking through")
        changed = root; changed.children.append(Node(role: "AXStaticText", classes: ["ui-shell-tool-call__output"], label: "old output"))
        Tests.check(match(changed) == nil, "completed output not mixed with pending input")
        let diagnostic = ShellRowProfile.diagnostics(root, cursorVersion: "3.32.24")
        Tests.check(diagnostic["code_regions"] == 1 && diagnostic["risk_stacks"] == 1, "failure diagnostics describe observed native regions, not command content")
        Tests.check(!String(describing: diagnostic).contains("RAW_AX_SAFE_TEST"), "structure evidence excludes command text")

        let fixture = raw()
        let scan = fixture.scanner().scan()
        Tests.check(!scan.truncated && scan.candidates.count == 1, "production scanner finds shell row from actual Run ancestry without old root markers")
        Tests.check(scan.candidates.first?.match.content.contains(command) == true, "raw AX capture retains command exact whitespace")
        Tests.check(scan.candidates.first?.allow == fixture.run && scan.candidates.first?.deny == fixture.skip, "production capture chooses same Run/Skip objects, not popup menus")
        for role in ["AXCheckBox", "AXRadioButton", "AXComboBox"] {
            var unsupported = root
            unsupported.children[0].children[0].children[2].children.append(Node(role: role, label: "unknown execution option"))
            Tests.check(match(unsupported) == nil, "unknown execution option cannot be omitted from approval: \(role)")
        }
        let groupText = raw(seed: -68000)
        groupText.value(groupText.text, kAXRoleAttribute, "AXGroup" as CFString)
        let incomplete = groupText.scanner().scan()
        Tests.check(incomplete.truncated && incomplete.candidates.isEmpty, "actual capture preserves a labelled Group and refuses lost command fragments")
        let conflicting = raw(seed: -69000)
        if let codeElement = conflicting.values.keys.first(where: { node in
            let cls = conflicting.values[node]?["AXDOMClassList"] as? [String] ?? []
            return ShellRowProfile.commandClasses.isSubset(of: Set(cls))
        }) { conflicting.value(codeElement, kAXTitleAttribute, "different command" as CFString) }
        let mismatch = conflicting.scanner().scan()
        Tests.check(mismatch.truncated && mismatch.candidates.isEmpty, "actual capture does not erase conflicting command-container label")
        let second = raw(seed: -71000)
        fixture.values.merge(second.values) { old, _ in old }
        fixture.contents(fixture.window, [fixture.window, fixture.card, second.card])
        let multiple = fixture.scanner().scan()
        Tests.check(multiple.state == "ambiguous_multiple_approvals" && multiple.candidates.count == 2, "two actual rows remain ambiguous, never choose by proximity")
    }
}
