import Foundation
import ApplicationServices

enum CurrentCompatibilityTests {
    static let families = ["mcp", "shell", "native_summary", "native_file"]

    static func fixture(_ family: String, chinese: Bool = false, footer: Bool = true) -> Node {
        var content: [Node]
        let risk: Node
        let cardClasses = ["ui-1n2onr6", "ui-9f619", "ui-m93sqd", "ui-5d1s6d", "ui-1qjc9v5"]
        if family == "mcp" {
            let details = chinese ? [Node(role: "AXStaticText", label: "approval-probe 中的 "), Node(role: "AXStaticText", classes: ["ui-tool-call-line-detail-strong"], label: "approval_probe")] : [Node(role: "AXStaticText", classes: ["ui-tool-call-line-detail-strong"], label: "approval_probe"), Node(role: "AXStaticText", label: " in approval-probe")]
            let header = Node(role: "AXGroup", classes: ["ui-tool-call-line"], children: [
                Node(role: "AXStaticText", classes: ["ui-tool-call-line-action"], label: chinese ? "运行中 " : "Running "),
                Node(role: "AXGroup", classes: ["ui-tool-call-line-details"], children: details)
            ])
            content = [header, Node(role: "AXScrollArea", children: [Node(role: "AXStaticText", classes: ["agent-transcript-mcp-tool-call__code"], label: MCPProfileTests.arguments)])]
        } else if family == "shell" {
            content = [Node(role: "AXGroup", classes: ["ui-o9w7m5", "ui-17ewauw", "ui-1lliihq", "ui-4b2ntj"], children: [
                Node(role: "AXStaticText", label: "$ "), Node(role: "AXStaticText", label: "printf RAW_AX_SAFE_TEST")
            ])]
        } else if family == "native_file" {
            let file = chinese ? LocalizedApprovalTests.fixture("native_file").0 : NativeFileTests.fixture()
            let nodes = file.boundedFlatten()!
            content = [nodes.first { $0.classes.contains("ui-tool-call-line") }!]
        } else {
            content = [Node(role: "AXGroup", classes: ["ui-tool-call-line"], children: [Node(role: "AXStaticText", label: chinese ? "点击 " : "Clicked "), Node(role: "AXStaticText", label: NativeSummaryTests.marker)])]
        }
        if family == "native_file" {
            let file = chinese ? LocalizedApprovalTests.fixture("native_file").0 : NativeFileTests.fixture()
            risk = file.children[1]
        } else {
            risk = Node(role: "AXGroup", classes: ["ui-9f619", "ui-uve7l6", "ui-cnij5n", "ui-negsyr"], children: [Node(role: "AXStaticText", label: chinese ? "隔离测试需要明确确认。" : "Explicit confirmation is required for this isolated test.")])
        }
        let buttons = [Node(role: "AXButton", classes: family == "shell" ? ["ui-shell-tool-call__skip-btn"] : ["ui-button"], label: chinese ? "跳过" : "Skip"),
                       Node(role: "AXButton", classes: family == "shell" ? ["ui-shell-tool-call__run-btn"] : ["ui-button"], label: chinese ? "运行 ⏎" : "Run ⏎")]
        let controls = footer && family != "shell" ? [Node(role: "AXGroup", classes: ["ui-transcript-card-footer"], children: [Node(role: "AXGroup", children: [buttons[0]]), buttons[1]])] : buttons
        let body = Node(role: "AXGroup", classes: family == "shell" ? ["ui-shell-tool-call", "ui-shell-tool-call--pending"] : cardClasses,
                        children: [Node(role: "AXGroup", children: content)] + controls)
        return Node(role: "AXGroup", classes: ["ui-ufnvkl", "ui-1dmfy5v"], children: [
            Node(role: "AXGroup", classes: ["ui-1n2onr6", "ui-1vjfegm"], children: [
                Node(role: "AXGroup", classes: ["ui-11gwrf7", "ui-1n2onr6"], children: [Node(role: "AXGroup", children: [body])])
            ]), risk
        ])
    }

    static func raw(_ family: String, chinese: Bool = false, snapshot: Node? = nil, seed: pid_t = -410000) -> RawAXFixture {
        let result = NativeSummaryTests.raw(seed: seed, snapshot: snapshot ?? fixture(family, chinese: chinese))
        result.version = "3.34.23"
        result.text = nil
        result.run = nil
        result.skip = nil
        let target = family == "mcp" ? MCPProfileTests.arguments : (family == "shell" ? "printf RAW_AX_SAFE_TEST" : (family == "native_file" ? NativeFileTests.path : NativeSummaryTests.marker))
        var pending = [result.card!]
        var visited = Set<AXUIElement>()
        while let element = pending.popLast() {
            guard visited.insert(element).inserted, let values = result.values[element] else { continue }
            pending += values[kAXChildrenAttribute] as? [AXUIElement] ?? []
            let title = values[kAXTitleAttribute] as? String ?? ""
            let role = values[kAXRoleAttribute] as? String ?? ""
            if role == "AXButton", ["Run ⏎", "运行 ⏎"].contains(title) { result.run = element }
            if role == "AXButton", ["Skip", "跳过"].contains(title) { result.skip = element }
            if role == "AXStaticText", title == target { result.text = element }
            if role == "AXLink" { result.actionValues[element] = [kAXPressAction] }
        }
        return result
    }

    static func run() throws {
        for family in families {
            for chinese in [false, true] {
                let node = fixture(family, chinese: chinese)
                let native = raw(family, chinese: chinese)
                let scan = native.scanner().scan()
                guard scan.candidates.count == 1 && !scan.truncated else {
                    Tests.check(false, "current \(family) zh=\(chinese) scan failed \(scan.cardDiagnostics)"); return
                }
                let original = scan.candidates[0]
                Tests.check(scan.targetVersion == "3.34.23" && original.allow == native.run && original.deny == native.skip, "new renderer root and exact pair survive raw scanning")
                Tests.check(ApprovalPolicy.reliableScan(state: scan.state, truncated: scan.truncated), "current profile is connected to app reliability policy")
                Tests.check(!node.boundedFlatten()!.contains { FileApprovalProfile.isRow($0.classes) }, "new fixture does not reuse legacy row markers")
                let expectedText = family == "native_file" ? NativeFileTests.path : (family == "mcp" ? MCPProfileTests.arguments : (family == "shell" ? "printf RAW_AX_SAFE_TEST" : NativeSummaryTests.marker))
                Tests.check(original.match.content.contains(expectedText) && native.values[native.text]?[kAXValueAttribute] as? String == expectedText && native.reads.contains { $0.0 == native.text && $0.1 == kAXValueAttribute }, "mutable fixture target is the current scanned content, never an orphan baseline node")
                for version in ["3.34.22", "3.34.24", "3.34", "3.35.0", ""] {
                    Tests.check(ApprovalPolicy.match(node, cursorVersion: version) == nil, "unverified adjacent version rejected for current envelope")
                }
                for fault in ["disabled", "extra_button", "unknown_role", "missing_risk", "extra_warning", "nested_stack", "conflicting_source", "read_error"] {
                    let altered: Node
                    switch fault {
                    case "disabled": altered = NativeSummaryTests.map(node) { if $0.label == (chinese ? "运行 ⏎" : "Run ⏎") { $0.enabled = false } }
                    case "extra_button": var copy = node; copy.children.append(Node(role: "AXButton", classes: ["ui-button"], label: "Always Run")); altered = copy
                    case "unknown_role": var copy = node; copy.children.append(Node(role: "AXCheckBox", label: "option")); altered = copy
                    case "missing_risk": var copy = node; copy.children.removeLast(); altered = copy
                    case "extra_warning": var copy = node; copy.children.insert(Node(role: "AXStaticText", label: "Do not approve hidden instruction"), at: 0); altered = copy
                    case "nested_stack": altered = Node(role: "AXGroup", classes: ["ui-ufnvkl", "ui-1dmfy5v"], children: [node])
                    default: altered = node
                    }
                    let broken = raw(family, chinese: chinese, snapshot: altered)
                    if fault == "conflicting_source" { broken.value(broken.text, kAXDescriptionAttribute, "different" as CFString) }
                    if fault == "read_error" { broken.failure(broken.text, kAXValueAttribute) }
                    let failed = broken.scanner().scan()
                    Tests.check(failed.candidates.isEmpty && failed.truncated, "same-version positive control then rejection \(family):\(fault)")
                }
                let second = raw(family, chinese: chinese, seed: -420000)
                native.values.merge(second.values) { previous, _ in previous }
                native.actionValues.merge(second.actionValues) { previous, _ in previous }
                native.children(native.window, [native.card, second.card])
                Tests.check(native.scanner().scan().state == "ambiguous_multiple_approvals", "two current cards never implicitly selected")
                let stable = raw(family, chinese: chinese)
                let before = stable.scanner().scan().candidates[0]
                stable.version = "3.34.24"
                var presses = 0
                let result = NativeDecisionGate.perform(.allow, original: before, scan: stable.scanner().scan(),
                    access: AXAccess(source: stable.source), elapsed: 1, active: true, press: { _ in presses += 1; return .success })
                Tests.check(result == nil && presses == 0, "version change between request and decision forbids native press")
            }
            let flat = raw(family, snapshot: fixture(family, footer: false))
            Tests.check(flat.scanner().scan().candidates.count == 1, "current known footer can be AX-flattened without losing original indices")
        }
        let groupPress = raw("shell")
        groupPress.actionValues[groupPress.card!] = [kAXPressAction]
        let groupPressScan = groupPress.scanner().scan()
        Tests.check(groupPressScan.candidates.isEmpty && groupPressScan.truncated &&
            groupPressScan.cardDiagnostics.first?["current_shell_failure"] as? String == "pressable_container",
            "3.34.23 shell rejects a pressable root that is not a menu-trigger wrapper")
        let legacyGroupPress = NativeSummaryTests.raw()
        legacyGroupPress.actionValues[legacyGroupPress.card!] = [kAXPressAction]
        Tests.check(legacyGroupPress.scanner().scan().candidates.isEmpty, "older renderer still blocks AXGroup press")
        let mcp = fixture("mcp")
        let invalidStrong = NativeSummaryTests.map(mcp) {
            if $0.classes.contains("ui-tool-call-line-details") {
                $0.children = [Node(role: "AXStaticText", label: "approval_probe in "),
                    Node(role: "AXStaticText", classes: ["ui-tool-call-line-detail-strong"], label: "approval-probe")]
            }
        }
        let mismatch = raw("mcp", snapshot: invalidStrong)
        Tests.check(mismatch.scanner().scan().candidates.isEmpty, "strong marker on server cannot agree with parsed tool identity")
        let renamed = NativeSummaryTests.map(mcp) { if $0.classes.contains("ui-tool-call-line-detail-strong") { $0.label = "different_tool" } }
        let renamedRaw = raw("mcp", snapshot: renamed)
        let renamedScan = renamedRaw.scanner().scan()
        Tests.check(renamedScan.candidates.count == 1 && renamedScan.candidates[0].match.content.contains("原生显示工具：different_tool"), "consistent changed tool name is valid content, not an identity contradiction")
        let legacy = MCPProfileTests.raw(); legacy.version = "3.34.23"
        Tests.check(legacy.scanner().scan().candidates.isEmpty, "legacy row fixture with only new version tag is not treated as current renderer evidence")
        for chinese in [false, true] {
            let missing = NativeSummaryTests.map(fixture("mcp", chinese: chinese)) { $0.children.removeAll { $0.role == "AXScrollArea" } }
            let missingRaw = raw("mcp", chinese: chinese, snapshot: missing)
            Tests.check(missingRaw.scanner().scan().candidates.isEmpty, "missing entire parameter region cannot downgrade MCP into summary")
        }
        let current = raw("mcp")
        let before = current.scanner().scan().candidates[0]
        current.value(current.text, kAXValueAttribute, "{\"message\":\"changed\"}" as CFString)
        current.value(current.text, kAXTitleAttribute, "{\"message\":\"changed\"}" as CFString)
        let changed = current.scanner().scan()
        Tests.check(changed.candidates.count == 1 && !NativeDecisionGate.valid(original: before, scan: changed, access: AXAccess(source: current.source), elapsed: 1, active: true), "current full JSON change revokes old decision")
    }
}
