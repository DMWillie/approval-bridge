import Foundation
import ApplicationServices

/// Cursor 3.34.23 Agents window composer-tray approval (molten `cF` inside `ui-tray`).
/// Class lists are copied from the live v22 capture; text is synthetic. Chromium prunes layout-only wrappers in ways
/// that cannot be read offline, so several nestings consistent with the renderer source are all required to pass.
enum AgentTrayTests {
    static let outerClasses: [[String]] = [["mg-1iyjqo2", "mg-2lwn1j", "mg-78zum5", "mg-dt5ytf", "mg-euugli"], ["mg-1n2onr6", "mg-2lwn1j", "mg-5yr21d", "mg-78zum5", "mg-dt5ytf", "mg-euugli"], ["mg-10l6tqk", "mg-1ey2m1c", "mg-1o0tod", "mg-2lah0s", "mg-47corl", "mg-4lz2z3", "mg-5qilf7", "mg-tijo5x", "mg-zkaem6"], ["mg-13tci4d", "mg-167g77z", "mg-1e0vzwa", "mg-1n2onr6", "mg-1px5tkr", "mg-1s928wv", "mg-78zum5", "mg-9f619", "mg-dt5ytf", "mg-h8yej3", "mg-vueqy4"], ["mg-1n2onr6"]]
    static let trayClasses = ["mg-1iezmje", "ui-10wlt62", "ui-127abfr", "ui-13b0p5u", "ui-13tzes0", "ui-14cu5b6", "ui-18ctxkd", "ui-18ouj0k", "ui-1a5igra", "ui-1ae013r", "ui-1ahifba", "ui-1bucklz", "ui-1c071of", "ui-1dwv3re", "ui-1e17gwy", "ui-1hc1fzr", "ui-1i2zpcm", "ui-1it47dq", "ui-1iygr5g", "ui-1iyh2as", "ui-1j6awrg", "ui-1k48kgn", "ui-1k57tk5", "ui-1m1drc7", "ui-1mq3mr6", "ui-1n2onr6", "ui-1nibmpz", "ui-1pkpdue", "ui-1s928wv", "ui-1t137rt", "ui-1t853zo", "ui-1u6ievf", "ui-1uczgqu", "ui-1unh1gc", "ui-1wfwxd8", "ui-1xrz1ek", "ui-2q1x1w", "ui-4x80kc", "ui-5yr21d", "ui-67bb7w", "ui-6ikm8r", "ui-6pf86u", "ui-78zum5", "ui-86avzo", "ui-dt5ytf", "ui-f1vpex", "ui-h8yej3", "ui-hlp2gg", "ui-itxdhh", "ui-je8c3n", "ui-k6w3k5", "ui-rt83it", "ui-rw823y", "ui-skm7v4", "ui-tray", "ui-unu8xb", "ui-uov7qz", "ui-x7h00c", "ui-ytqsip"]
    static let skipClasses = ["ui--default-marker", "ui-10ch5e", "ui-111ni6s", "ui-11twubx", "ui-11wthnw", "ui-147kwkl", "ui-14iu9ww", "ui-16shgaf", "ui-17og37h", "ui-18d9i69", "ui-1cpbp8e", "ui-1e1xjh9", "ui-1e31so2", "ui-1eont2s", "ui-1fg0g13", "ui-1gwrc9l", "ui-1h31wig", "ui-1i4c3av", "ui-1j1ks5o", "ui-1ja60sm", "ui-1jrhkxx", "ui-1k57tk5", "ui-1luhpj5", "ui-1mruliz", "ui-1rghiip", "ui-1t137rt", "ui-1tajz9i", "ui-1tpdiw2", "ui-1twq3x9", "ui-1ucl2ju", "ui-1uczgqu", "ui-1v3oqsu", "ui-1w18epr", "ui-1wfafhr", "ui-1wfwxd8", "ui-1x77wit", "ui-1xm47i", "ui-1xnt5ni", "ui-1y0btm7", "ui-1ypdohk", "ui-1yupr9i", "ui-28dmf3", "ui-2akfpl", "ui-2b8uid", "ui-2krxs4", "ui-2ngaw7", "ui-3id928", "ui-3nfvp2", "ui-4vc931", "ui-572mpw", "ui-5q7enl", "ui-6458p5", "ui-67bb7w", "ui-6s0dn4", "ui-7gqb9v", "ui-7mi40u", "ui-87ps6o", "ui-9f619", "ui-9r1u3d", "ui-9v5kkp", "ui-alrmhx", "ui-bcxwum", "ui-button", "ui-e1kniv", "ui-elcf9h", "ui-exx8yu", "ui-fl15g4", "ui-fq1cfh", "ui-fvdr79", "ui-fzsr76", "ui-g74ub2", "ui-ggy1nq", "ui-gl2jp8", "ui-hqa6pe", "ui-jb2p0i", "ui-k4u55j", "ui-l56j7k", "ui-lh3980", "ui-lkcsql", "ui-lxpv47", "ui-mdwf68", "ui-mjj3su", "ui-mkeg23", "ui-mzrycd", "ui-oliziy", "ui-pl9jk8", "ui-qalphj", "ui-qfdz8i", "ui-qygd40", "ui-t2ps8i", "ui-uxw1ft", "ui-v6bjuk", "ui-ve8a38", "ui-vmahel", "ui-vp5bk3", "ui-vu1jfw", "ui-vxqr21", "ui-wqjwyh", "ui-zik83n"]
    static let runClasses = ["ui--default-marker", "ui-button", "ui-9f619", "ui-1n2onr6", "ui-c8icb0", "ui-1s928wv", "ui-tg2bn7"]
    static let target = "RAW_AX_SAFE_TEST 确认导入隔离测试记录 A、B 两条"
    static let reason = "This click confirms an import in an isolated RAW_AX_SAFE_TEST fixture; explicit user confirmation is required."

    struct Copy { let action, skip, run: String }
    static func copy(_ chinese: Bool, run: String? = nil) -> Copy {
        chinese ? Copy(action: "点击 ", skip: "跳过", run: run ?? "运行") : Copy(action: "Clicked ", skip: "Skip", run: run ?? "Run")
    }

    /// layout: "pruned" (everything flattened under the tray root), "wrapped" (card/content/footer/reason groups kept),
    /// "named" (wrapped + card group named by aria-label equal to its visible line).
    static func fixture(chinese: Bool = false, layout: String = "pruned", run: String? = nil) -> Node {
        let c = copy(chinese, run: run)
        let skip = Node(role: "AXButton", classes: skipClasses, label: c.skip)
        let runButton = Node(role: "AXButton", classes: runClasses, label: c.run)
        let action = Node(role: "AXStaticText", label: c.action), details = Node(role: "AXStaticText", label: target)
        let risk = Node(role: "AXStaticText", label: reason)
        let children: [Node]
        switch layout {
        case "wrapped", "named":
            let line = Node(role: "AXGroup", children: [Node(role: "AXImage"), action, details])
            let card = Node(role: "AXGroup", label: layout == "named" ? c.action + target : "",
                            children: [Node(role: "AXGroup", children: [line]), Node(role: "AXGroup", children: [skip, runButton])])
            children = [Node(role: "AXGroup", children: [card]), Node(role: "AXGroup", children: [risk])]
        default:
            children = [action, details, skip, runButton, risk]
        }
        return Node(role: "AXGroup", classes: trayClasses, children: children)
    }

    static func build(chinese: Bool = false, snapshot: Node? = nil, seed: pid_t = -710000, version: String = "3.34.23") -> (RawAXFixture, [AXUIElement]) {
        let raw = RawAXFixture(identitySeed: seed)
        raw.version = version
        let c = copy(chinese)
        var ordered: [AXUIElement] = []
        func add(_ node: Node) -> AXUIElement {
            let element = raw.element(node.role, classes: node.classes, title: node.label.isEmpty ? nil : node.label)
            ordered.append(element)
            raw.value(element, kAXEnabledAttribute, node.enabled ? kCFBooleanTrue : kCFBooleanFalse)
            if node.role == "AXStaticText" { raw.value(element, kAXValueAttribute, node.label as CFString) }
            raw.actionValues[element] = node.role == "AXButton" ? [kAXPressAction, "AXScrollToVisible"]
                : (AgentTrayProfile.isRoot(node.classes) ? [kAXPressAction, kAXShowMenuAction, "AXScrollToVisible"] : [kAXShowMenuAction, "AXScrollToVisible"])
            if node.role == "AXButton" && ApprovalPolicy.visibleButtonLabel(node.label) == "Run" { raw.run = element }
            if node.role == "AXButton" && node.label == c.skip { raw.skip = element }
            if node.role == "AXStaticText" && node.label == target { raw.text = element }
            raw.children(element, node.children.map(add))
            return element
        }
        let tray = add(snapshot ?? fixture(chinese: chinese))
        raw.card = tray
        var parent = tray
        for classes in outerClasses.reversed() {
            let group = raw.element("AXGroup", classes: classes)
            raw.children(group, [parent])
            parent = group
        }
        raw.children(raw.window, [parent])
        return (raw, ordered)
    }
    static func raw(chinese: Bool = false) -> RawAXFixture { build(chinese: chinese).0 }

    static func failure(_ scan: ScanResult) -> String {
        let entry = scan.cardDiagnostics.first ?? [:]
        if let tray = entry["agent_tray_failure"] as? String, !tray.isEmpty { return tray }
        if let field = (entry["field_diagnostic"] as? [String: Any])?["failure"] as? String { return "capture:" + field }
        return entry["failure"] as? String ?? "none"
    }

    static func probe(to url: URL) throws {
        var rows: [[String: Any]] = []
        for layout in ["pruned", "wrapped", "named"] {
            let fixture = build(snapshot: self.fixture(layout: layout)).0
            let scan = fixture.scanner().scan()
            var pressed: [String] = []
            if let original = scan.candidates.first {
                _ = NativeDecisionGate.perform(.allow, original: original, scan: fixture.scanner().scan(), access: AXAccess(source: fixture.source),
                    elapsed: 1, active: true, press: { pressed.append(CFEqual($0, fixture.run) ? "run" : (CFEqual($0, fixture.skip) ? "skip" : "other")); return .success })
            }
            rows.append(["layout": layout, "state": scan.state, "candidates": scan.candidates.count, "truncated": scan.truncated,
                         "failure": failure(scan), "allow_pressed": pressed,
                         "content_complete": scan.candidates.first.map { $0.match.content.contains(target) && $0.match.content.contains(reason) } ?? false])
        }
        try JSONSerialization.data(withJSONObject: ["layouts": rows, "actual_cursor_clicked": false], options: [.prettyPrinted, .sortedKeys]).write(to: url)
    }

    static func run() throws {
        for chinese in [false, true] {
            for layout in ["pruned", "wrapped", "named"] {
                let c = copy(chinese)
                let fixture = build(chinese: chinese, snapshot: self.fixture(chinese: chinese, layout: layout)).0
                let scan = fixture.scanner().scan()
                guard scan.candidates.count == 1, !scan.truncated, let original = scan.candidates.first else {
                    Tests.check(false, "agent tray \(layout) zh=\(chinese) recognized: \(scan.state) \(failure(scan)) \(scan.cardDiagnostics)"); continue
                }
                Tests.check(scan.state == "recognized_native_summary_approval" && original.match.kind == .nativeSummary,
                            "agent tray \(layout) is an honest native-summary approval zh=\(chinese)")
                Tests.check(original.allow == fixture.run && original.deny == fixture.skip, "agent tray \(layout) binds only native Run/Skip zh=\(chinese)")
                let content = original.match.content
                Tests.check(content.contains(c.action.trimmingCharacters(in: .whitespaces)) && content.contains(target) && content.contains(reason),
                            "agent tray \(layout) forwards action, full target and risk reason verbatim zh=\(chinese)")
                Tests.check(!content.contains(c.run + "\n") && content.contains("不会点 Always Run"), "agent tray content excludes button captions zh=\(chinese)")
                for choice in [RelayAction.allow, .deny] {
                    var pressed: [AXUIElement] = []
                    let status = NativeDecisionGate.perform(choice, original: original, scan: fixture.scanner().scan(), access: AXAccess(source: fixture.source),
                        elapsed: 1, active: true, press: { pressed.append($0); return .success })
                    Tests.check(status == .success && pressed.count == 1 && CFEqual(pressed[0], choice == .allow ? fixture.run : fixture.skip),
                                "agent tray \(layout) gate presses exactly \(choice == .allow ? "Run" : "Skip") zh=\(chinese)")
                }
            }
        }
        for (name, label) in [("zero-width prefix", "\u{200B}Run"), ("variation selector", "Run\u{FE0F}"), ("return glyph", "Run ⏎"), ("glyph with selector", "Run ↩\u{FE0E}")] {
            let variant = build(snapshot: fixture(run: label)).0
            let scan = variant.scanner().scan()
            Tests.check(scan.candidates.count == 1, "invisible-only Run caption variant accepted: \(name)")
        }
        let wrongWord = build(snapshot: fixture(run: "Run Enter")).0
        let wrongScan = wrongWord.scanner().scan()
        let structure = wrongScan.cardDiagnostics.first?["agent_tray_structure"] as? [String: Any] ?? [:]
        let buttons = structure["buttons"] as? [[String: Any]] ?? []
        Tests.check(wrongScan.candidates.isEmpty && wrongScan.truncated && failure(wrongScan) == "button_set",
                    "visible caption other than Run is rejected (Skip still triggers inspection)")
        Tests.check(buttons.contains { ($0["label_scalars"] as? [String])?.first == "U+0052" && ($0["label_scalars"] as? [String])?.count == 9 },
                    "rejected tray reports exact caption scalars of its buttons")
        let serialized = String(decoding: try JSONSerialization.data(withJSONObject: wrongScan.cardDiagnostics), as: UTF8.self)
        Tests.check(!serialized.contains("RAW_AX_SAFE_TEST") && !serialized.contains("isolated"), "tray diagnostics never contain approval text")

        typealias Fault = (name: String, expected: String, apply: (RawAXFixture, [AXUIElement]) -> Void)
        let faults: [Fault] = [
            ("Always Run button", "button_set", { f, n in
                f.children(n[0], (f.values[n[0]]![kAXChildrenAttribute] as! [AXUIElement]) + [f.element("AXButton", classes: ["ui-button"], title: "Always Run")]) }),
            ("second Run/Skip pair", "button_set", { f, n in
                f.children(n[0], (f.values[n[0]]![kAXChildrenAttribute] as! [AXUIElement]) + [f.element("AXButton", classes: ["ui-button"], title: "Skip"), f.element("AXButton", classes: ["ui-button"], title: "Run")]) }),
            ("Run before Skip", "button_order", { f, n in f.children(n[0], [n[1], n[2], n[4], n[3], n[5]]) }),
            ("disabled Run", "button_disabled", { f, _ in f.value(f.run, kAXEnabledAttribute, kCFBooleanFalse) }),
            ("link in tray", "unsupported_role", { f, n in
                f.children(n[0], (f.values[n[0]]![kAXChildrenAttribute] as! [AXUIElement]) + [f.element("AXLink", title: "open")]) }),
            ("text field in tray", "unsupported_role", { f, n in
                f.children(n[0], (f.values[n[0]]![kAXChildrenAttribute] as! [AXUIElement]) + [f.element("AXTextField")]) }),
            ("labelled image", "labelled_image", { f, n in
                f.children(n[0], (f.values[n[0]]![kAXChildrenAttribute] as! [AXUIElement]) + [f.element("AXImage", title: "hidden target")]) }),
            ("pressable text", "capture:unsupported_action", { f, n in f.actionValues[n[2]] = [kAXPressAction] }),
            ("tray name differs from text", "container_label", { f, n in f.value(n[0], kAXTitleAttribute, "Approve everything" as CFString) }),
            ("conflicting text sources", "capture:conflicting_text_sources", { f, n in f.value(n[2], kAXDescriptionAttribute, "other target" as CFString) }),
            ("no visible text", "no_text", { f, n in f.children(n[0], [n[3], n[4]]) }),
            ("shell marker inside", "foreign_region", { f, n in
                f.children(n[0], (f.values[n[0]]![kAXChildrenAttribute] as! [AXUIElement]) + [f.element("AXGroup", classes: ["ui-shell-tool-call"])]) }),
            ("adjacent version", "", { f, _ in f.version = "3.34.22" })
        ]
        for fault in faults {
            let (fixture, nodes) = build()
            fault.apply(fixture, nodes)
            let scan = fixture.scanner().scan()
            let reason = failure(scan)
            Tests.check(scan.candidates.isEmpty && (fault.expected.isEmpty || (scan.truncated && reason == fault.expected)),
                        "agent tray rejects \(fault.name) with \(fault.expected.isEmpty ? "no candidate" : fault.expected) (got \(reason))")
        }
        let (changed, _) = build()
        let before = changed.scanner().scan().candidates[0]
        changed.value(changed.text, kAXValueAttribute, "RAW_AX_SAFE_TEST different" as CFString)
        changed.value(changed.text, kAXTitleAttribute, "RAW_AX_SAFE_TEST different" as CFString)
        var presses = 0
        let after = changed.scanner().scan()
        Tests.check(NativeDecisionGate.perform(.allow, original: before, scan: after, access: AXAccess(source: changed.source),
            elapsed: 1, active: true, press: { _ in presses += 1; return .success }) == nil && presses == 0 && after.candidates.count == 1,
            "changed tray text revokes an earlier approval")
        Tests.check(ApprovalPolicy.visibleButtonLabel("Run") == "Run" && ApprovalPolicy.visibleButtonLabel("Always Run") == "Always Run" &&
                    ApprovalPolicy.visibleButtonLabel("R\u{200B}un") == "Run" && ApprovalPolicy.visibleButtonLabel("Rūn") == "Rūn",
                    "visible caption normalization only drops invisible scalars")
    }
}
