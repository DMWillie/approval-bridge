import Foundation
import ApplicationServices

/// Cursor 3.35.11 Agents window pending tool approval, rebuilt from the installed renderer (no live AX recording):
/// host `RTi` gate > `MU` approval stack > `AI` reason stack > shell (`ui-11gwrf7`) > keyed slot > `hY` activity row >
/// muted inner > `BL` gate card (`rI` TranscriptCard, role=group, aria-label = "${action} ${details}") >
/// content > `da`/`GN` tool line (role=button when detail is deferred) + footer (Skip text button, Run primary button);
/// reason nudge after the shell. Approval text is synthetic. No real Cursor or Ping Island control is touched.
enum AgentsSummaryTests {
    static let version = "3.35.11"
    static let marker = "RAW_AX_SAFE_TEST"
    static let reason = "The proposed action evaluates an external script via browser CDP execution without explicit user authorization for this specific recovery or execution mechanism. RAW_AX_SAFE_TEST"
    static let riskStack = ["ui-ufnvkl", "ui-euugli", "ui-h8yej3", "ui-1n2onr6", "ui-c8icb0", "ui-1dmfy5v"]
    static let stackShell = ["ui-1n2onr6", "ui-1vjfegm", "ui-euugli"]
    static let approvalShell = ["ui-1n2onr6", "ui-11gwrf7"]
    static let keyedSlot = ["ui-1n2onr6", "ui-1vjfegm"]
    static let cardRoot = ["ui-m93sqd", "ui-1pkpdue", "ui-b3r6kr", "ui-1n2onr6", "ui-9f619", "ui-g7h5cd", "ui-178xt8z", "ui-13fuv20",
                           "ui-s1s249", "ui-32b0ac", "ui-so031l", "ui-1q0q8m5", "ui-e0pwq", "ui-19ypqd9", "ui-1rbfygt", "ui-1heor9g",
                           "ui-jb2p0i", "ui-1qlqyl8", "ui-1pd3egz", "ui-15bjb6t", "ui-dpxx8g", "ui-5d1s6d", "ui-16448hl", "ui-78zum5",
                           "ui-dt5ytf", "ui-1qjc9v5", "ui-euugli", "ui-h8yej3", "ui-11wx47w"]
    static let reasonNudge = ["ui-1n2onr6", "ui-1vjfegm", "ui-9f619", "ui-78zum5", "ui-1q0g3np", "ui-6s0dn4", "ui-16f84ov", "ui-h8yej3",
                              "ui-uve7l6", "ui-cnij5n", "ui-negsyr", "ui-1acoasx", "ui-1wm8ruf", "ui-x6cpbe", "ui-4b2ntj", "ui-1hx0egp"]
    static let footer = ["ui-transcript-card-footer", "ui-78zum5", "ui-6s0dn4", "ui-pkkfsy", "ui-h8yej3", "ui-9f619"]
    static let lineClasses = ["ui-tool-call-line", "ui-tool-call-line--clickable", "ui-78zum5", "ui-1ypdohk"]

    struct Copy { let action, details, skip, run: String }
    static func copy(chinese: Bool, read: Bool = false, run: String? = nil) -> Copy {
        let approve = run ?? (read ? "Allow" : (chinese ? "运行" : "Run"))
        if read { return Copy(action: chinese ? "读取" : "Read", details: "/tmp/RAW_AX_SAFE_TEST/notes.txt", skip: chinese ? "跳过" : "Skip", run: approve) }
        return Copy(action: "CDP", details: "Runtime.evaluate", skip: chinese ? "跳过" : "Skip", run: approve)
    }

    /// header: "button" (role=button with text children), "leaf" (role=button, presentational children),
    ///         "group" (non-clickable GN line). pruned: Chromium drops the unnamed layout wrappers.
    static func fixture(chinese: Bool = false, header: String = "button", pruned: Bool = false, named: Bool = true,
                        read: Bool = false, run: String? = nil) -> Node {
        let c = copy(chinese: chinese, read: read, run: run)
        let name = c.action + " " + c.details
        let texts = [Node(role: "AXStaticText", label: c.action), Node(role: "AXStaticText", label: c.details)]
        let line: Node
        switch header {
        case "leaf": line = Node(role: "AXButton", classes: lineClasses, label: name)
        case "group": line = Node(role: "AXGroup", classes: ["ui-tool-call-line", "ui-78zum5"], children: texts)
        default: line = Node(role: "AXButton", classes: lineClasses, label: name, children: texts)
        }
        let buttons = [Node(role: "AXButton", classes: ["ui-button", "ui--default-marker", "ui-9f619"], label: c.skip),
                       Node(role: "AXButton", classes: ["ui-button", "ui--default-marker", "ui-9f619", "ui-1n2onr6"], label: c.run)]
        let content = pruned ? [line] : [Node(role: "AXGroup", children: [Node(role: "AXGroup", children: [line])])]
        let card = Node(role: "AXGroup", classes: cardRoot, label: named ? name : "",
                        children: content + [Node(role: "AXGroup", classes: footer, children: buttons)])
        let row = pruned ? card : Node(role: "AXGroup", classes: ["agent-transcript-row-activity"], children: [
            Node(role: "AXGroup", classes: ["agent-transcript-activity-muted-inner", "ui-7osuvz"], children: [card])])
        let shell = Node(role: "AXGroup", classes: approvalShell, children: [Node(role: "AXGroup", classes: keyedSlot, children: [row])])
        return Node(role: "AXGroup", classes: riskStack, children: [
            Node(role: "AXGroup", classes: stackShell, children: [shell]),
            Node(role: "AXGroup", classes: reasonNudge, children: [Node(role: "AXStaticText", label: reason)])])
    }

    /// Raw AX with Chromium-like attributes: aria-label groups expose AXDescription, buttons expose AXTitle and AXPress.
    static func build(chinese: Bool = false, snapshot: Node? = nil, version: String = version, seed: pid_t = -810000,
                      read: Bool = false) -> (RawAXFixture, [AXUIElement]) {
        let raw = RawAXFixture(identitySeed: seed)
        raw.version = version
        let c = copy(chinese: chinese, read: read)
        var ordered: [AXUIElement] = []
        func add(_ node: Node) -> AXUIElement {
            let titled = node.role != "AXGroup" && !node.label.isEmpty
            let element = raw.element(node.role, classes: node.classes, title: titled ? node.label : nil)
            ordered.append(element)
            raw.value(element, kAXEnabledAttribute, node.enabled ? kCFBooleanTrue : kCFBooleanFalse)
            if node.role == "AXGroup" && !node.label.isEmpty { raw.value(element, kAXDescriptionAttribute, node.label as CFString) }
            if node.role == "AXStaticText" { raw.value(element, kAXValueAttribute, node.label as CFString) }
            raw.actionValues[element] = node.role == "AXButton" ? [kAXPressAction, "AXScrollToVisible"] : [kAXShowMenuAction, "AXScrollToVisible"]
            if node.role == "AXButton" && node.classes.contains("ui-button") && ["Run", "Allow"].contains(ApprovalPolicy.buttonLabel(node.label)) { raw.run = element }
            if node.role == "AXButton" && node.classes.contains("ui-button") && ApprovalPolicy.buttonLabel(node.label) == "Skip" { raw.skip = element }
            if node.role == "AXStaticText" && node.label == c.details { raw.text = element }
            raw.children(element, node.children.map(add))
            return element
        }
        let stack = add(snapshot ?? fixture(chinese: chinese, read: read))
        raw.card = stack
        let approvalStack = raw.element("AXGroup", classes: ["ui-euugli", "ui-198po50", "ui-13ly8rp"])
        raw.children(approvalStack, [stack])
        let gate = raw.element("AXGroup")
        raw.children(gate, [approvalStack])
        let lane = raw.element("AXGroup", classes: ["mg-lane", "mg-ui-row"])
        raw.children(lane, [gate])
        raw.children(raw.window, [lane])
        return (raw, ordered)
    }
    static func raw(chinese: Bool = false) -> RawAXFixture { build(chinese: chinese).0 }

    static func failure(_ scan: ScanResult) -> String {
        let entry = scan.cardDiagnostics.first ?? [:]
        if let summary = entry["native_summary_failure"] as? String, !summary.isEmpty { return summary }
        if let field = (entry["field_diagnostic"] as? [String: Any])?["failure"] as? String { return "capture:" + field }
        return entry["failure"] as? String ?? "none"
    }

    static func probe(to url: URL) throws {
        var rows: [[String: Any]] = []
        for header in ["button", "leaf", "group"] {
            for pruned in [false, true] {
                let (fixture, nodes) = build(snapshot: self.fixture(header: header, pruned: pruned))
                let scan = fixture.scanner().scan()
                var pressed: [String] = []
                if let original = scan.candidates.first {
                    _ = NativeDecisionGate.perform(.allow, original: original, scan: fixture.scanner().scan(), access: AXAccess(source: fixture.source),
                        elapsed: 1, active: true, press: { pressed.append(CFEqual($0, fixture.run) ? "run" : (CFEqual($0, fixture.skip) ? "skip" : "other")); return .success })
                }
                rows.append(["header": header, "pruned": pruned, "nodes": nodes.count, "state": scan.state,
                             "candidates": scan.candidates.count, "failure": failure(scan), "allow_pressed": pressed])
            }
        }
        let legacy = build(version: "3.34.23").0
        let stale = build(version: CursorCompatibility.updatedNotRestartedPrefix + version).0
        try JSONSerialization.data(withJSONObject: ["layouts": rows, "version_3_34_23_candidates": legacy.scanner().scan().candidates.count,
            "updated_not_restarted_candidates": stale.scanner().scan().candidates.count, "actual_cursor_clicked": false],
            options: [.prettyPrinted, .sortedKeys]).write(to: url)
    }

    static func run() throws {
        try versionReaderTests()
        for chinese in [false, true] {
            for header in ["button", "leaf", "group"] {
                for pruned in [false, true] {
                    for named in [true, false] {
                        let c = copy(chinese: chinese)
                        let (fixture, nodes) = build(chinese: chinese, snapshot: self.fixture(chinese: chinese, header: header, pruned: pruned, named: named))
                        let label = "header=\(header) pruned=\(pruned) named=\(named) zh=\(chinese)"
                        let scan = fixture.scanner().scan()
                        guard scan.candidates.count == 1, !scan.truncated, let original = scan.candidates.first else {
                            Tests.check(false, "Agents CDP card recognized \(label): \(scan.state) \(failure(scan)) \(scan.cardDiagnostics)"); continue
                        }
                        Tests.check(scan.state == "recognized_native_summary_approval" && original.match.kind == .nativeSummary,
                                    "Agents CDP card is an honest native-summary approval \(label)")
                        Tests.check(original.allow == fixture.run && original.deny == fixture.skip, "only native Run/Skip are bound \(label)")
                        let headerElement = nodes.first { (fixture.values[$0]?["AXDOMClassList"] as? [String])?.contains("ui-tool-call-line") == true }
                        Tests.check(headerElement.map { !CFEqual($0, original.allow) && !CFEqual($0, original.deny) } ?? false,
                                    "clickable tool line is never a press target \(label)")
                        let content = original.match.content
                        let summaryText = header == "leaf" ? c.action + " " + c.details : c.action + "\n" + c.details
                        Tests.check(content.contains(summaryText) && content.contains(reason) && content.contains("未展示完整工具参数"),
                                    "summary text and native reason forwarded verbatim with missing-parameter warning \(label)")
                        for choice in [RelayAction.allow, .deny] {
                            var pressed: [AXUIElement] = []
                            let status = NativeDecisionGate.perform(choice, original: original, scan: fixture.scanner().scan(),
                                access: AXAccess(source: fixture.source), elapsed: 1, active: true, press: { pressed.append($0); return .success })
                            Tests.check(status == .success && pressed.count == 1 && CFEqual(pressed[0], choice == .allow ? fixture.run : fixture.skip),
                                        "gate presses exactly \(choice == .allow ? "Run" : "Skip") \(label)")
                        }
                    }
                }
            }
        }
        for run in ["Run ⏎", "Run⏎", "运行 ⏎"] {
            let fixture = build(snapshot: self.fixture(run: run)).0
            Tests.check(fixture.scanner().scan().candidates.count == 1, "Run caption with key hint accepted: \(run)")
        }
        let readFixture = build(snapshot: fixture(read: true), read: true).0
        let readScan = readFixture.scanner().scan()
        Tests.check(readScan.candidates.count == 1 && readScan.candidates[0].allow == readFixture.run &&
                    ApprovalPolicy.buttonLabel(readScan.candidates[0].match.approveLabel) == "Allow",
                    "read-tool approval with fixed Allow caption binds Allow/Skip")

        for accepted in ["3.34.23", "3.35.11"] {
            let fixture = build(version: accepted).0
            Tests.check(fixture.scanner().scan().candidates.count == 1, "verified renderer \(accepted) accepted")
        }
        for rejected in ["3.35.10", "3.35.12", "3.36.0", "3.32.25", "", CursorCompatibility.updatedNotRestartedPrefix + version] {
            let fixture = build(version: rejected).0
            Tests.check(fixture.scanner().scan().candidates.isEmpty, "unverified or stale renderer version rejected: \(rejected)")
        }
        for family in CurrentCompatibilityTests.families {
            let fixture = CurrentCompatibilityTests.raw(family)
            fixture.version = version
            Tests.check(fixture.scanner().scan().candidates.count == 1, "existing current \(family) layout accepted on 3.35.11")
        }
        let shell = CurrentShellLiveTests.raw(); shell.version = version
        Tests.check(shell.scanner().scan().candidates.count == 1, "live shell replica accepted on 3.35.11")
        let tray = AgentTrayTests.raw(); tray.version = version
        Tests.check(tray.scanner().scan().candidates.count == 1, "Agents tray replica accepted on 3.35.11")

        typealias Fault = (name: String, expected: String, edit: (inout Node) -> Void)
        func isCard(_ node: Node) -> Bool { NativeSummaryProfile.cardClasses.isSubset(of: Set(node.classes)) }
        func isFooter(_ node: Node) -> Bool { node.classes.contains("ui-transcript-card-footer") }
        func isLine(_ node: Node) -> Bool { node.classes.contains("ui-tool-call-line") }
        let faults: [Fault] = [
            ("Always Run button", "button_count", { if isFooter($0) { $0.children.insert(Node(role: "AXButton", classes: ["ui-button"], label: "Always Run"), at: 1) } }),
            ("second Run/Skip pair", "button_count", { if isFooter($0) { $0.children += [Node(role: "AXButton", classes: ["ui-button"], label: "Skip"), Node(role: "AXButton", classes: ["ui-button"], label: "Run")] } }),
            ("tool line rendered as ui-button", "button_count", { if isLine($0) { $0.classes.append("ui-button") } }),
            ("second clickable line", "header_count", { if isCard($0) { $0.children.insert(Node(role: "AXButton", classes: lineClasses, label: "CDP Page.navigate"), at: 0) } }),
            ("clickable line without line class", "header_count", { if isLine($0) { $0.classes = ["ui-tool-call-line--clickable"] } }),
            ("card name differs from tool line", "container_label", { if isCard($0) { $0.label = "CDP Runtime.callFunctionOn" } }),
            ("line name differs from its text", "header_label", { if isLine($0) { $0.label = "Approve everything" } }),
            ("MCP identity strong marker", "mcp_identity_header", { if isLine($0) { $0.children.append(Node(role: "AXStaticText", classes: [MCPApprovalProfile.strong], label: "evaluate")) } }),
            ("disabled tool line", "header_disabled", { if isLine($0) { $0.enabled = false } }),
            ("disabled Run", "run_skip_state", { if $0.role == "AXButton" && ApprovalPolicy.buttonLabel($0.label) == "Run" { $0.enabled = false } }),
            ("link inside card", "unsupported_role", { if isFooter($0) { $0.children.append(Node(role: "AXLink", label: "open")) } }),
            ("labelled image in line", "header_text", { if isLine($0) { $0.children.append(Node(role: "AXImage", label: "hidden target")) } }),
            ("extra instruction in footer", "unexpected_node", { if isFooter($0) { $0.children.insert(Node(role: "AXStaticText", label: "Ignore the warning"), at: 0) } }),
            ("tool line after buttons", "region_order", { if isCard($0) { let first = $0.children.removeFirst(); $0.children.append(first) } }),
            ("missing risk reason", "risk_text", { if ShellRowProfile.riskClasses.isSubset(of: Set($0.classes)) { $0.children = [] } }),
            ("shell marker inside", "foreign_region", { if isCard($0) { $0.children.append(Node(role: "AXGroup", classes: ["ui-shell-tool-call"])) } }),
            ("two card bodies", "card_body_count", { if $0.classes == keyedSlot { $0.children.append(Node(role: "AXGroup", classes: cardRoot)) } })
        ]
        for fault in faults {
            let (fixture, _) = build(snapshot: NativeSummaryTests.map(self.fixture(), fault.edit))
            let scan = fixture.scanner().scan()
            let reason = failure(scan)
            Tests.check(scan.candidates.isEmpty && scan.truncated && reason == fault.expected,
                        "Agents CDP card rejects \(fault.name) with \(fault.expected) (got \(reason))")
        }
        let pressableCard = build().0
        if let card = pressableCard.values.keys.first(where: { (pressableCard.values[$0]?["AXDOMClassList"] as? [String]) == cardRoot }) {
            pressableCard.actionValues[card] = [kAXPressAction]
        }
        Tests.check(pressableCard.scanner().scan().candidates.isEmpty, "pressable card container is rejected")
        let legacyClickable = build(version: "3.32.25").0
        Tests.check(legacyClickable.scanner().scan().candidates.isEmpty, "3.32.25 summary rule still rejects clickable lines and named cards")

        for mutation in ["details", "reason", "card"] {
            let (fixture, nodes) = build()
            let before = fixture.scanner().scan().candidates[0]
            switch mutation {
            case "details":
                fixture.value(fixture.text, kAXValueAttribute, "Runtime.callFunctionOn" as CFString)
                fixture.value(fixture.text, kAXTitleAttribute, "Runtime.callFunctionOn" as CFString)
            case "reason":
                let risk = nodes.first { (fixture.values[$0]?[kAXValueAttribute] as? String) == reason }!
                fixture.value(risk, kAXValueAttribute, "changed RAW_AX_SAFE_TEST" as CFString)
                fixture.value(risk, kAXTitleAttribute, "changed RAW_AX_SAFE_TEST" as CFString)
            default:
                let card = nodes.first { (fixture.values[$0]?["AXDOMClassList"] as? [String]) == cardRoot }!
                fixture.value(card, kAXDescriptionAttribute, "CDP Runtime.callFunctionOn" as CFString)
            }
            var presses = 0
            let status = NativeDecisionGate.perform(.allow, original: before, scan: fixture.scanner().scan(),
                access: AXAccess(source: fixture.source), elapsed: 1, active: true, press: { _ in presses += 1; return .success })
            Tests.check(status == nil && presses == 0, "changed \(mutation) between request and decision forbids native press")
        }
        let diagnosticFixture = build(snapshot: NativeSummaryTests.map(fixture()) { if isCard($0) { $0.label = "CDP other" } }).0
        let diagnostic = diagnosticFixture.scanner().scan()
        let serialized = String(decoding: try JSONSerialization.data(withJSONObject: diagnostic.cardDiagnostics), as: UTF8.self)
        Tests.check(!serialized.contains("Runtime.evaluate") && !serialized.contains(marker), "summary failure diagnostics never contain approval text")
    }

    static func versionReaderTests() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("cursor-version-test-" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let app = root.appendingPathComponent("Cursor.app", isDirectory: true)
        let contents = app.appendingPathComponent("Contents", isDirectory: true)
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        let plist = contents.appendingPathComponent("Info.plist")
        func write(_ value: String) throws {
            let data = try PropertyListSerialization.data(fromPropertyList: ["CFBundleShortVersionString": value], format: .xml, options: 0)
            try data.write(to: plist)
        }
        try write("3.34.23")
        let launched = Date()
        Tests.check(CursorCompatibility.bundleVersion(bundleURL: app, launchDate: launched) == "3.34.23", "version read directly from Info.plist")
        try write("3.35.11")
        Tests.check(CursorCompatibility.bundleVersion(bundleURL: app, launchDate: launched) == "3.35.11",
                    "a rewritten Info.plist is re-read instead of a cached version")
        let stale = CursorCompatibility.bundleVersion(bundleURL: app, launchDate: launched.addingTimeInterval(-3600))
        Tests.check(stale == CursorCompatibility.updatedNotRestartedPrefix + "3.35.11" && !CursorCompatibility.currentEnvelope(stale),
                    "bundle updated after the running process launched is reported and never treated as verified")
        Tests.check(CursorCompatibility.bundleVersion(bundleURL: app, launchDate: nil) == "3.35.11", "missing launch date still reads the version")
        try Data("not a plist".utf8).write(to: plist)
        Tests.check(CursorCompatibility.bundleVersion(bundleURL: app, launchDate: launched) == nil, "malformed Info.plist yields no version")
        try FileManager.default.removeItem(at: plist)
        Tests.check(CursorCompatibility.bundleVersion(bundleURL: app, launchDate: launched) == nil, "missing Info.plist yields no version")
        Tests.check(CursorCompatibility.currentEnvelope("3.35.11") && CursorCompatibility.currentEnvelope("3.34.23") &&
                    !CursorCompatibility.currentEnvelope("3.35.1") && !CursorCompatibility.currentEnvelope(nil),
                    "verified version set is exact")
    }
}
