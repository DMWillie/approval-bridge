import Foundation
import ApplicationServices

enum NativeSummaryTests {
    static let marker = "RAW_AX_SAFE_TEST summary only"
    static func fixture(risk: Bool = true) -> Node {
        let line = Node(role: "AXGroup", classes: ["ui-tool-call-line"], children: [
            Node(role: "AXStaticText", label: "Clicked "), Node(role: "AXStaticText", label: marker)
        ])
        let card = Node(role: "AXGroup", classes: ["ui-1n2onr6", "ui-9f619", "ui-m93sqd", "ui-5d1s6d", "ui-1qjc9v5"], children: [
            Node(role: "AXGroup", children: [line]),
            Node(role: "AXButton", classes: ["ui-button"], label: "Skip"),
            Node(role: "AXButton", classes: ["ui-button"], label: "Run ⏎")
        ])
        let shell = Node(role: "AXGroup", classes: ["ui-11gwrf7", "ui-1n2onr6"], children: [
            Node(role: "AXGroup", children: [card])
        ])
        if !risk { return shell }
        return Node(role: "AXGroup", classes: ["ui-ufnvkl", "ui-1dmfy5v"], children: [
            Node(role: "AXGroup", children: [shell]),
            Node(role: "AXGroup", classes: ["ui-9f619", "ui-uve7l6", "ui-cnij5n", "ui-negsyr"], children: [Node(role: "AXStaticText", label: "smartMode")])
        ])
    }

    static func raw(seed: pid_t = -110000, snapshot: Node? = nil) -> RawAXFixture {
        let fixture = RawAXFixture(identitySeed: seed)
        fixture.version = "3.32.25"
        func add(_ node: Node) -> AXUIElement {
            let element = fixture.element(node.role, classes: node.classes, title: node.label.isEmpty ? nil : node.label)
            fixture.value(element, kAXEnabledAttribute, node.enabled ? kCFBooleanTrue : kCFBooleanFalse)
            if node.role == "AXStaticText" { fixture.value(element, kAXValueAttribute, node.label as CFString) }
            if node.label == marker { fixture.text = element }
            if node.role == "AXButton" && node.label == "Run ⏎" { fixture.run = element }
            if node.role == "AXButton" && node.label == "Skip" { fixture.skip = element }
            fixture.children(element, node.children.map(add))
            return element
        }
        fixture.card = add(snapshot ?? self.fixture())
        fixture.children(fixture.window, [fixture.card])
        return fixture
    }

    static func map(_ root: Node, _ edit: (inout Node) -> Void) -> Node {
        var node = root
        node.children = root.children.map { map($0, edit) }
        edit(&node)
        return node
    }

    static func match(_ root: Node, version: String? = "3.32.25") -> ApprovalMatch? {
        ApprovalPolicy.match(root, cursorVersion: version)
    }

    static func captureSafetyTests() throws {
        let outer = Node(role: "AXGroup", classes: ["ui-ufnvkl", "ui-1dmfy5v"], children: [
            fixture(), Node(role: "AXGroup", classes: ["ui-9f619", "ui-uve7l6", "ui-cnij5n", "ui-negsyr"], children: [Node(role: "AXStaticText", label: "outer warning")])
        ])
        let nestedFixture = raw(snapshot: outer)
        let nested = nestedFixture.scanner().scan()
        Tests.check(nested.truncated && nested.candidates.isEmpty && nested.cardDiagnostics.contains { $0["failure"] as? String == "nested_summary_boundary" }, "raw scanner rejects nested outer reason boundary rather than capturing a smaller subtree")
        var stripped = fixture(); stripped.classes = []
        let outsideRisk = raw(snapshot: stripped)
        Tests.check(outsideRisk.scanner().scan().candidates.isEmpty, "removing only risk-stack classes cannot hide an existing outer warning")
        let good = raw(), unknown = raw(seed: -130000, snapshot: map(fixture()) {
            if NativeSummaryProfile.isRoot($0.classes) { $0.classes = [] }
        })
        Tests.check(good.scanner().scan().candidates.count == 1, "mixed test begins with independently valid summary")
        good.values.merge(unknown.values) { previous, _ in previous }
        good.children(good.window, [good.card, unknown.card])
        let mixed = good.scanner().scan()
        Tests.check(mixed.truncated && mixed.candidates.isEmpty, "unknown second approval cannot be silently excluded")
        let conflict = raw()
        conflict.value(conflict.text, kAXDescriptionAttribute, "different target" as CFString)
        Tests.check(conflict.scanner().scan().candidates.isEmpty, "conflicting public AX descriptions are not dropped")
        let actionable = raw()
        actionable.actionValues[actionable.card] = [kAXPressAction]
        Tests.check(actionable.scanner().scan().candidates.isEmpty, "AXGroup with an unknown executable action is blocked")
        let unavailable = raw()
        unavailable.actionErrors[unavailable.card] = .cannotComplete
        Tests.check(unavailable.scanner().scan().candidates.isEmpty, "action metadata read failure is blocked")
        let sameSources = raw()
        let before = sameSources.scanner().scan().candidates[0]
        sameSources.value(sameSources.text, kAXDescriptionAttribute, marker as CFString)
        let after = sameSources.scanner().scan()
        Tests.check(after.candidates.count == 1 && after.candidates[0].match.fingerprint != before.match.fingerprint, "added consistent public source remains readable but invalidates old snapshot")
        for part in ["root", "run", "skip"] {
            let current = raw()
            let baseline = current.scanner().scan().candidates[0]
            let old = part == "root" ? current.card! : (part == "run" ? current.run! : current.skip!)
            let replacement = current.element(part == "root" ? "AXGroup" : "AXButton")
            current.values[replacement] = current.values[old]
            for element in Array(current.values.keys) {
                if let children = current.values[element]?[kAXChildrenAttribute] as? [AXUIElement], children.contains(old) {
                    current.children(element, children.map { $0 == old ? replacement : $0 })
                }
            }
            let rescan = current.scanner().scan()
            Tests.check(rescan.candidates.count == 1 && rescan.candidates[0].window == baseline.window && rescan.candidates[0].match == baseline.match, "replacement changes only the same-window \(part) object, not content")
            Tests.check(!NativeDecisionGate.valid(original: baseline, scan: rescan, access: AXAccess(source: current.source), elapsed: 1, active: true), "replacing only \(part) revokes the decision")
        }
    }

    static func run() throws {
        let good = fixture()
        guard let original = match(good) else { Tests.check(false, "native summary fixture must match"); return }
        let nodes = good.boundedFlatten()!
        Tests.check(original.kind == .nativeSummary && original.content.contains("未展示完整工具参数"), "summary is honest about absent parameters")
        Tests.check(original.content.contains(marker) && original.content.contains("smartMode"), "summary and native risk text both retained")
        Tests.check(nodes[original.approveIndex].label == "Run ⏎" && nodes[original.rejectIndex].label == "Skip", "summary binds exact native pair")
        Tests.check(match(fixture(risk: false)) == nil, "unproven outer boundary cannot claim absence of native risk text")
        Tests.check((0..<10).allSatisfy { _ in match(good) == original }, "summary fingerprint is deterministic")
        for version: String? in [nil, "", "3.32.24", "3.32.26"] {
            Tests.check(match(good, version: version) == nil, "summary cannot enable an unverified renderer version")
        }
        let edits: [(String, (inout Node) -> Void)] = [
            ("missing root", { if NativeSummaryProfile.isRoot($0.classes) { $0.classes = [] } }),
            ("missing card classes", { if NativeSummaryProfile.cardClasses.isSubset(of: Set($0.classes)) { $0.classes = [] } }),
            ("missing header", { if $0.classes.contains(MCPApprovalProfile.line) { $0.classes = [] } }),
            ("disabled Run", { if $0.label == "Run ⏎" { $0.enabled = false } }),
            ("disabled Skip", { if $0.label == "Skip" { $0.enabled = false } }),
            ("permanent grant", { if $0.label == "Run ⏎" { $0.label = "Always Run" } }),
            ("third button", { if NativeSummaryProfile.cardClasses.isSubset(of: Set($0.classes)) { $0.children.append(Node(role: "AXButton", classes: ["ui-button"], label: "Always Run")) } }),
            ("extra editable option", { if NativeSummaryProfile.cardClasses.isSubset(of: Set($0.classes)) { $0.children.append(Node(role: "AXCheckBox", label: "option")) } }),
            ("conflicting parent", { if $0.classes.contains(MCPApprovalProfile.line) { $0.label = "different" } }),
            ("clickable summary", { if $0.classes.contains(MCPApprovalProfile.line) { $0.classes.append("ui-tool-call-line--clickable") } }),
            ("nested card boundary", { if $0.classes.contains(MCPApprovalProfile.line) { $0.classes += NativeSummaryProfile.cardClasses.sorted() } }),
            ("MCP code cannot downgrade", { if $0.label == marker { $0.classes = [MCPApprovalProfile.code] } }),
            ("missing reason from reason stack", { if ShellRowProfile.riskClasses.isSubset(of: Set($0.classes)) { $0.children = [] } }),
            ("unknown external text", { if NativeSummaryProfile.cardClasses.isSubset(of: Set($0.classes)) { $0.children.append(Node(role: "AXStaticText", label: "extra instruction")) } }),
            ("labelled image", { if $0.classes.contains(MCPApprovalProfile.line) { $0.children.append(Node(role: "AXImage", label: "unreadable target")) } }),
            ("oversized summary", { if $0.label == marker { $0.label = String(repeating: "x", count: 8193) } }),
            ("buttons in different parents", { if NativeSummaryProfile.cardClasses.isSubset(of: Set($0.classes)) { let button = $0.children.removeLast(); $0.children.append(Node(role: "AXGroup", children: [button])) } })
        ]
        for (label, edit) in edits { Tests.check(match(map(good, edit)) == nil, "summary rejects \(label)") }
        var doubled = good; doubled.children.append(good)
        Tests.check(match(doubled) == nil, "stacked duplicate cards are not selected by proximity")
        let changed = map(good) { if $0.label == marker { $0.label = "changed summary" } }
        Tests.check(match(changed).map { $0.kind == .nativeSummary && $0.fingerprint != original.fingerprint } == true, "changed summary remains valid but revokes old grant")
        let riskChanged = map(good) { if $0.label == "smartMode" { $0.label = "different risk" } }
        Tests.check(match(riskChanged).map { $0.kind == .nativeSummary && $0.fingerprint != original.fingerprint } == true, "changed reason remains valid but revokes old grant")
        let segmented = map(good) { if ShellRowProfile.riskClasses.isSubset(of: Set($0.classes)) {
            $0.children = [Node(role: "AXStaticText", label: "Do not"), Node(role: "AXStaticText", label: "approve")]
        } }
        Tests.check(match(segmented)?.content.contains("Do not\napprove") == true, "reason leaf boundaries never merge words")
        let raw = raw()
        let scan = raw.scanner().scan()
        Tests.check(scan.state == "recognized_native_summary_approval" && scan.candidates.count == 1 && !scan.truncated, "raw AX with no legacy row reaches production summary matching")
        Tests.check(scan.candidates.first?.allow == raw.run && scan.candidates.first?.deny == raw.skip, "production scanner retains exact summary native object identities")
        Tests.check(ApprovalPolicy.reliableScan(state: scan.state, truncated: scan.truncated), "summary state reaches production relay")
        for role in ["AXCheckBox", "AXRadioButton", "AXComboBox"] {
            let node = self.raw(snapshot: map(good) { if NativeSummaryProfile.cardClasses.isSubset(of: Set($0.classes)) { $0.children.append(Node(role: role)) } })
            Tests.check(node.scanner().scan().candidates.isEmpty, "production capture rejects unknown summary control \(role)")
        }
        let error = self.raw(); error.failure(error.text, kAXValueAttribute)
        Tests.check(error.scanner().scan().candidates.isEmpty, "AX text read failure cannot become an empty approved field")
        let other = self.raw(seed: -120000)
        let otherScan = other.scanner().scan()
        Tests.check(!NativeDecisionGate.valid(original: scan.candidates[0], scan: otherScan, access: AXAccess(source: other.source), elapsed: 1, active: true), "identical summary on a new AX card cannot inherit old approval")
        raw.values.merge(other.values) { previous, _ in previous }
        raw.children(raw.window, [raw.card, other.card])
        let ambiguous = raw.scanner().scan()
        Tests.check(ambiguous.state == "ambiguous_multiple_approvals" && ambiguous.candidates.count == 2, "two real raw summary roots are ambiguous")
        let diagnostic = BridgeRunMode(arguments: ["app", "--diagnostics-only"])
        var presses = 0
        let result = NativeDecisionGate.perform(.allow, original: otherScan.candidates[0], scan: otherScan,
            access: AXAccess(source: other.source), elapsed: 1, active: diagnostic.mayForward(requested: true, trusted: true),
            press: { _ in presses += 1; return .success })
        Tests.check(result == nil && presses == 0, "diagnostic mode cannot act on summary cards")
        try captureSafetyTests()
        let request = IslandProtocol.request(id: UUID(), content: original.content, windowLabel: "isolated", rejectLabel: "Skip", kind: original.kind)
        Tests.check((request["metadata"] as? [String: String])?["approval_kind"] == "nativeSummary", "summary type survives island protocol")
        Tests.check((request["preview"] as? String)?.contains("未展示完整工具参数") == true, "parameter warning is not lost in island payload")
    }
}
