import Foundation
import ApplicationServices

/// Cursor 3.35.11 Agents window questionnaire tray (molten `data-tray="questionnaire"`). Node shape, tray/Skip/ancestor
/// class lists and the numeric checkbox `AXValue` are copied from the live v26 capture
/// (dist/question-live-20261221-214803.json); all text is synthetic. A question is never an approval: it must never
/// become a candidate or a press target. It only yields a read-only Ping Island notice whose click focuses Cursor.
enum AgentQuestionTests {
    static let liveSignature = "-1|0|AXGroup|5|other|ui-tray||1;0|1|AXGroup|1|empty|||1;1|2|AXStaticText|0|other|||1;0|1|AXButton|0|other|||1;0|1|AXGroup|1|empty|||1;4|2|AXGroup|5|other|||1;5|3|AXGroup|1|empty|||1;6|4|AXGroup|1|empty|||1;7|5|AXStaticText|0|other|||1;5|3|other|0|other|||1;5|3|other|0|other|||1;5|3|other|0|other|||1;5|3|AXGroup|1|empty|||1;12|4|other|0|other|||1;0|1|AXButton|0|skip|ui-button||1;0|1|AXButton|0|other|ui-button||0"
    static let outerClasses: [[String]] = [["mg-1iyjqo2", "mg-2lwn1j", "mg-78zum5", "mg-dt5ytf", "mg-euugli"], ["mg-1n2onr6", "mg-2lwn1j", "mg-5yr21d", "mg-78zum5", "mg-dt5ytf", "mg-euugli"], ["mg-10l6tqk", "mg-1ey2m1c", "mg-1hom8rj", "mg-1o0tod", "mg-2lah0s", "mg-47corl", "mg-4lz2z3", "mg-5qilf7", "mg-78zum5", "mg-9f619", "mg-dt5ytf", "mg-mz0i5r", "mg-tijo5x", "mg-zkaem6"], ["mg-13a6bvl", "mg-13tci4d", "mg-167g77z", "mg-1e0vzwa", "mg-1n2onr6", "mg-1px5tkr", "mg-1s928wv", "mg-1vdjht5", "mg-2lwn1j", "mg-78zum5", "mg-9f619", "mg-dt5ytf", "mg-h8yej3", "mg-vueqy4"], ["mg-1n2onr6"]]
    static let skipClasses = ["ui--default-marker", "ui-10ch5e", "ui-111ni6s", "ui-11wthnw", "ui-126sg01", "ui-147kwkl", "ui-14iu9ww", "ui-16shgaf", "ui-17og37h", "ui-18d9i69", "ui-1cpbp8e", "ui-1e1xjh9", "ui-1e31so2", "ui-1eont2s", "ui-1fslv4c", "ui-1gwrc9l", "ui-1h31wig", "ui-1i4c3av", "ui-1j1ks5o", "ui-1ja60sm", "ui-1jrhkxx", "ui-1k57tk5", "ui-1luhpj5", "ui-1mruliz", "ui-1rghiip", "ui-1t137rt", "ui-1tpdiw2", "ui-1twq3x9", "ui-1u8vfza", "ui-1ucl2ju", "ui-1uczgqu", "ui-1v3oqsu", "ui-1w18epr", "ui-1wfafhr", "ui-1wfwxd8", "ui-1x77wit", "ui-1xm47i", "ui-1xnt5ni", "ui-1y0btm7", "ui-1ypdohk", "ui-28dmf3", "ui-2akfpl", "ui-2b8uid", "ui-2krxs4", "ui-2ngaw7", "ui-32l3g2", "ui-3id928", "ui-3nfvp2", "ui-4vc931", "ui-572mpw", "ui-5q7enl", "ui-6458p5", "ui-67bb7w", "ui-6s0dn4", "ui-7gqb9v", "ui-7mi40u", "ui-87ps6o", "ui-9f619", "ui-9r1u3d", "ui-9v5kkp", "ui-alrmhx", "ui-bcxwum", "ui-button", "ui-e1kniv", "ui-elcf9h", "ui-exx8yu", "ui-fl15g4", "ui-fq1cfh", "ui-fvdr79", "ui-g74ub2", "ui-ggy1nq", "ui-gl2jp8", "ui-hqa6pe", "ui-jb2p0i", "ui-k4u55j", "ui-krqix3", "ui-l56j7k", "ui-lh3980", "ui-lkcsql", "ui-lxpv47", "ui-mdwf68", "ui-mjj3su", "ui-mkeg23", "ui-mzrycd", "ui-pl9jk8", "ui-qalphj", "ui-qfdz8i", "ui-qygd40", "ui-rdz1kg", "ui-t2ps8i", "ui-uxw1ft", "ui-v6bjuk", "ui-ve8a38", "ui-vmahel", "ui-vp5bk3", "ui-vu1jfw", "ui-vxqr21", "ui-wqjwyh", "ui-zedxdj", "ui-zik83n"]
    /// The live capture only recorded classes of approval-labelled buttons; the primary button is a synthetic `ui-button`.
    static let primaryClasses = ["ui-button", "ui-9f619", "ui-1n2onr6", "ui-1s928wv"]
    static let prompt = "RAW_AX_SAFE_TEST 要把哪些隔离测试记录同步到预发环境？"
    static let optionLabels = ["A. RAW_AX_OPTION 记录甲", "B. RAW_AX_OPTION 记录乙", "C. RAW_AX_OPTION 记录丙"]
    static let typedAnswer = "RAW_AX_TYPED_ANSWER 不应被读取"
    static let version = "3.35.11"

    /// Mirrors the renderer: tray > header(title) + Minimize + body(step: prompt, lettered options, "Other..." group)
    /// + footer buttons (flattened into the tray by Chromium, as in the live capture).
    static func fixture(header: String = "Question", prompt: String = prompt, options: [String] = optionLabels,
                        role: String = "AXCheckBox", skip: String = "Skip", primary: String = "Continue",
                        primaryEnabled: Bool = false, otherInput: Bool = false, footer: [Node] = [], body: [Node] = []) -> Node {
        let other = Node(role: "AXGroup", children: [Node(role: role, label: "Other...")] + (otherInput ? [Node(role: "AXTextField")] : []))
        let step = Node(role: "AXGroup", label: "Question 1", children:
            [Node(role: "AXGroup", children: [Node(role: "AXGroup", children: [Node(role: "AXStaticText", label: prompt)])])] +
            options.map { Node(role: role, label: $0) } + [other] + body)
        return Node(role: "AXGroup", classes: AgentTrayTests.trayClasses, label: header, children: [
            Node(role: "AXGroup", children: [Node(role: "AXStaticText", label: header)]),
            Node(role: "AXButton", label: "Minimize"),
            Node(role: "AXGroup", children: [step])] + footer + [
            Node(role: "AXButton", classes: skipClasses, label: skip),
            Node(role: "AXButton", classes: primaryClasses, label: primary, enabled: primaryEnabled)])
    }

    static func build(snapshot: Node? = nil, version: String = version, seed: pid_t = -960000) -> (RawAXFixture, [AXUIElement]) {
        let raw = RawAXFixture(identitySeed: seed)
        raw.version = version
        var ordered: [AXUIElement] = []
        func add(_ node: Node) -> AXUIElement {
            let titled = !["AXGroup", "AXTextField"].contains(node.role) && !node.label.isEmpty
            let element = raw.element(node.role, classes: node.classes, title: titled ? node.label : nil)
            ordered.append(element)
            raw.value(element, kAXEnabledAttribute, node.enabled ? kCFBooleanTrue : kCFBooleanFalse)
            if node.role == "AXGroup" && !node.label.isEmpty { raw.value(element, kAXDescriptionAttribute, node.label as CFString) }
            if node.role == "AXStaticText" { raw.value(element, kAXValueAttribute, node.label as CFString) }
            if ["AXCheckBox", "AXRadioButton"].contains(node.role) { raw.value(element, kAXValueAttribute, NSNumber(value: 0)) }
            if node.role == "AXTextField" { raw.value(element, kAXValueAttribute, typedAnswer as CFString) }
            raw.actionValues[element] = ["AXButton", "AXCheckBox", "AXRadioButton"].contains(node.role) ? [kAXPressAction, "AXScrollToVisible"]
                : (AgentTrayProfile.isRoot(node.classes) ? [kAXPressAction, kAXShowMenuAction, "AXScrollToVisible"] : [kAXShowMenuAction, "AXScrollToVisible"])
            if node.role == "AXButton" && ApprovalPolicy.visibleButtonLabel(node.label) == "Skip" { raw.skip = element }
            if node.role == "AXStaticText" && node.label == prompt { raw.text = element }
            raw.children(element, node.children.map(add))
            return element
        }
        let tray = add(snapshot ?? fixture())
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

    static func failure(_ scan: ScanResult) -> String {
        let entry = scan.cardDiagnostics.first ?? [:]
        if let field = (entry["field_diagnostic"] as? [String: Any])?["failure"] as? String { return "capture:" + field }
        return entry["failure"] as? String ?? "none"
    }

    static func probe(to url: URL) throws {
        let (fixture, _) = build()
        let scan = fixture.scanner().scan()
        let question = scan.questions.first
        let token = UUID()
        let notice = question.map { IslandProtocol.questionNotice(token: token, question: $0.snapshot.text, optionCount: $0.snapshot.optionCount,
            windowLabel: $0.windowLabel, link: QuestionLink.url(scheme: "cursorpingbridge", token: token)) } ?? [:]
        let metadata = notice["metadata"] as? [String: String] ?? [:]
        let report: [String: Any] = ["live_shape_identical": CurrentShellLiveTests.signature(Self.fixture()) == liveSignature,
            "state": scan.state, "truncated": scan.truncated, "candidates": scan.candidates.count, "questions": scan.questions.count,
            "read_errors": scan.readErrors, "option_count": question?.snapshot.optionCount ?? 0,
            "notice_event": notice["eventType"] as? String ?? "", "notice_expects_response": notice["expectsResponse"] as? Bool ?? true,
            "notice_has_intervention": notice["intervention"] != nil, "notice_launch_url_scheme": URL(string: metadata["launch_url"] ?? "")?.scheme ?? "",
            "notice_contains_option_text": (metadata["message"] ?? "").contains("RAW_AX_OPTION"), "actual_cursor_clicked": false]
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: url)
    }

    static func key(_ node: Node) -> String? { AgentQuestionProfile.evaluate(node, cursorVersion: version).snapshot?.key }

    static func run() throws {
        Tests.check(CurrentShellLiveTests.signature(fixture()) == liveSignature, "question replica is node-for-node identical to the live 3.35.11 capture (16 nodes)")

        // Live tray: recognized as a question, never as an approval, and no longer makes the whole scan incomplete.
        let (live, nodes) = build()
        let scan = live.scanner().scan()
        guard scan.questions.count == 1, let question = scan.questions.first else {
            Tests.check(false, "live question tray recognized: \(scan.state) \(failure(scan)) \(scan.cardDiagnostics)"); return
        }
        Tests.check(!scan.truncated && scan.candidates.isEmpty && scan.state != "scan_incomplete_no_click",
                    "live question tray no longer blocks the scan (v26: summary_sources_or_actions → scan_incomplete_no_click)")
        Tests.check(scan.readErrors.isEmpty, "question capture never reads the numeric checkbox value (live AXValue:invalid_string gone)")
        Tests.check(question.snapshot.optionCount == 4 && question.snapshot.text == prompt,
                    "question snapshot carries only the prompt and the option count (3 lettered + Other)")
        Tests.check(CFEqual(question.root, live.card) && CFEqual(question.window, live.window) && question.pid == -123 &&
                    question.windowLabel == "isolated scanner test", "question binds the exact tray, window and process used by the jump")
        let entry = scan.cardDiagnostics.first ?? [:]
        Tests.check(entry["profile"] as? String == "agent_question" && entry["matched"] as? Bool == true &&
                    entry["approval_eligible"] as? Bool == false && entry["options"] as? Int == 4, "question diagnostic is explicit and never approval-eligible")
        let optionElements = [9, 10, 11, 13].map { nodes[$0] }
        Tests.check(!live.reads.contains { read in optionElements.contains { CFEqual($0, read.0) } &&
                        [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute].contains(read.1) },
                    "option captions and checked state are never read")
        let serialized = String(decoding: try JSONSerialization.data(withJSONObject: scan.cardDiagnostics), as: UTF8.self)
        Tests.check(!serialized.contains("RAW_AX"), "question diagnostics never contain question or option text")
        Tests.check(ApprovalPolicy.match(fixture(), cursorVersion: version) == nil, "question tray is never an approval match")

        // Renderer variants that must all stay a single, stable question.
        let base = key(fixture())
        let variants: [(String, Node, Int)] = [
            ("answered (Continue enabled)", fixture(primaryEnabled: true), 4),
            ("single choice radios", fixture(role: "AXRadioButton"), 4),
            ("multi-question header + Next + stepper", fixture(header: "Questions from Agent", primary: "Next",
                footer: [Node(role: "AXGroup", children: [Node(role: "AXButton", label: "Previous question"), Node(role: "AXStaticText", label: "1 of 2"),
                                                         Node(role: "AXButton", label: "Next question")])]), 4),
            ("Other... with typed answer field", fixture(otherInput: true), 4),
            ("localized footer", fixture(header: "问题", skip: "跳过", primary: "继续"), 4),
            ("many options", fixture(options: (0..<26).map { "\(Character(UnicodeScalar(65 + $0)!)). RAW_AX_OPTION \($0)" }), 27)
        ]
        for (index, variant) in variants.enumerated() {
            let (fixture, ordered) = build(snapshot: variant.1, seed: pid_t(-1_000_000 - index * 10_000))
            let result = fixture.scanner().scan()
            Tests.check(result.questions.count == 1 && result.candidates.isEmpty && !result.truncated &&
                        result.questions.first?.snapshot.optionCount == variant.2,
                        "question variant recognized: \(variant.0) (\(result.state) \(failure(result)))")
            Tests.check(!(result.questions.first?.snapshot.text.contains("RAW_AX_OPTION") ?? true) &&
                        !(result.questions.first?.snapshot.text.contains("RAW_AX_TYPED") ?? true), "variant snapshot excludes options and typed text: \(variant.0)")
            if variant.0.hasPrefix("Other") {
                let field = ordered.filter { (fixture.values[$0]?[kAXRoleAttribute] as? String) == "AXTextField" }
                Tests.check(field.count == 1 && !fixture.reads.contains { CFEqual($0.0, field[0]) && $0.1 == kAXValueAttribute },
                            "typed free-text answer is never read")
            }
        }
        Tests.check(base != nil && key(fixture(primaryEnabled: true)) == base && key(fixture(role: "AXRadioButton")) == base,
                    "selecting an answer does not re-notify the same question")
        Tests.check(key(fixture(prompt: prompt + " 第二问")) != base && key(fixture(options: Array(optionLabels.prefix(2)))) != base,
                    "a different prompt or option set is a new question")
        let long = AgentQuestionProfile.evaluate(fixture(prompt: String(repeating: "问", count: 1000)), cursorVersion: version).snapshot
        Tests.check(long?.text.count == AgentQuestionProfile.previewLimit && long?.text.hasSuffix("…") == true, "long prompts are truncated for the notice")

        // Rejections: precise profile reasons, and the scan never produces a question or an approval from them.
        func withButton(_ label: String, ui: Bool = true) -> Node {
            fixture(footer: [Node(role: "AXButton", classes: ui ? ["ui-button"] : [], label: label)])
        }
        var nested = fixture()
        nested.children[2].children.append(Node(role: "AXGroup", classes: ["ui-tray"], children: [Node(role: "AXStaticText", label: "inner")]))
        let rejections: [(String, Node, String)] = [
            ("Run inside the tray", withButton("Run"), "approval_button"),
            ("Allow inside the tray", withButton("Allow"), "approval_button"),
            ("plain Always Run button", withButton("Always Run", ui: false), "approval_button"),
            ("second Skip", withButton("Skip"), "skip_count"),
            ("second primary", withButton("Continue"), "primary_count"),
            ("no primary", fixture(primary: "Submit answers"), "primary_count"),
            ("no options", fixture(options: [], role: "AXGroup"), "option_count"),
            ("too many options", fixture(options: (0..<40).map { "RAW_AX_OPTION \($0)" }), "option_count"),
            ("no text", fixture(header: "", prompt: ""), "no_text"),
            ("nested tray", nested, "nested_tray")
        ]
        for (index, rejection) in rejections.enumerated() {
            Tests.check(AgentQuestionProfile.evaluate(rejection.1, cursorVersion: version).failure == rejection.2,
                        "question profile rejects \(rejection.0) with \(rejection.2)")
            let rejected = build(snapshot: rejection.1, seed: pid_t(-1_200_000 - index * 10_000)).0
            let result = rejected.scanner().scan()
            Tests.check(result.questions.isEmpty && result.candidates.isEmpty, "rejected question shape yields no notice and no approval: \(rejection.0)")
        }
        let runFixture = build(snapshot: withButton("Run"), seed: -1_400_000).0
        let runTray = runFixture.scanner().scan()
        Tests.check(runTray.truncated && failure(runTray) == "capture:attribute_read_error",
                    "question-shaped tray with Run falls back to the approval path and stays blocked (the v26 live failure)")
        Tests.check(AgentQuestionProfile.evaluate(AgentTrayTests.fixture(), cursorVersion: version).failure == "approval_button",
                    "Agents approval tray is never mistaken for a question")
        let approvalFixture = AgentTrayTests.build(seed: -1_410_000, version: version).0
        let approval = approvalFixture.scanner().scan()
        Tests.check(approval.candidates.count == 1 && approval.questions.isEmpty, "Agents approval tray stays an approval on 3.35.11")
        Tests.check(AgentQuestionProfile.evaluate(Node(role: "AXGroup", children: fixture().children), cursorVersion: version).failure == "root",
                    "only the composer tray root can hold a question")
        for (index, other) in ["3.34.22", "3.36.0", CursorCompatibility.updatedNotRestartedPrefix + "3.35.11"].enumerated() {
            Tests.check(AgentQuestionProfile.evaluate(fixture(), cursorVersion: other).failure == "version",
                        "question profile is version gated: \(other)")
            let gated = build(version: other, seed: pid_t(-1_500_000 - index * 10_000)).0
            let result = gated.scanner().scan()
            Tests.check(result.questions.isEmpty && result.candidates.isEmpty, "no question notice on unverified Cursor \(other)")
        }

        // A pending question never hides a real approval elsewhere in the same window.
        let mixed = AgentsMCPTests.build(seed: -1_600_000).0
        let (questionOnly, _) = build(seed: -1_700_000)
        mixed.values.merge(questionOnly.values) { existing, _ in existing }
        mixed.actionValues.merge(questionOnly.actionValues) { existing, _ in existing }
        let questionTop = (questionOnly.values[questionOnly.window]![kAXChildrenAttribute] as! [AXUIElement])[0]
        mixed.children(mixed.window, (mixed.values[mixed.window]![kAXChildrenAttribute] as! [AXUIElement]) + [questionTop])
        let both = mixed.scanner().scan()
        Tests.check(both.candidates.count == 1 && both.questions.count == 1 && !both.truncated && both.state == "recognized_mcp_approval",
                    "question and MCP approval coexist: approval still forwarded, question still noticed (\(both.state))")

        // Focus link: only `<scheme>://focus?q=<UUID>`.
        let token = UUID()
        let link = QuestionLink.url(scheme: "cursorpingbridge", token: token)
        Tests.check(link == "cursorpingbridge://focus?q=" + token.uuidString &&
                    QuestionLink.token(from: URL(string: link)!, scheme: "cursorpingbridge") == token, "focus link round-trips its token")
        let t = token.uuidString
        for bad in ["https://focus?q=\(t)", "otherbridge://focus?q=\(t)", "cursorpingbridge://open?q=\(t)", "cursorpingbridge://focus/press?q=\(t)",
                    "cursorpingbridge://focus?q=\(t)&choice=A", "cursorpingbridge://focus?choice=A", "cursorpingbridge://focus?q=not-a-uuid",
                    "cursorpingbridge://focus", "cursorpingbridge://focus?q=\(t)#skip", "cursorpingbridge://user@focus?q=\(t)"] {
            Tests.check(QuestionLink.token(from: URL(string: bad)!, scheme: "cursorpingbridge") == nil, "focus link rejected: \(bad)")
        }
        // Both layouts: prototype keeps Info.plist beside the sources, the open-source package under Resources/.
        let sourceDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let plist = [sourceDirectory, sourceDirectory.appendingPathComponent("Resources"),
                     sourceDirectory.deletingLastPathComponent().appendingPathComponent("Resources")]
            .map { $0.appendingPathComponent("Info.plist") }.first { FileManager.default.fileExists(atPath: $0.path) }
        guard let plist, let plistData = try? Data(contentsOf: plist),
              let plistInfo = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any] else {
            Tests.check(false, "app Info.plist readable for the focus scheme check"); return
        }
        let expectedScheme = plistInfo["CFBundleIdentifier"] as? String == "org.approvalbridge.desktop" ? "approvalbridge" : "cursorpingbridge"
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent("question-link-\(UUID().uuidString)")
        let contents = temporary.appendingPathComponent("Probe.app/Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temporary) }
        try plistData.write(to: contents.appendingPathComponent("Info.plist"))
        let bundle = Bundle(url: temporary.appendingPathComponent("Probe.app"))
        Tests.check(bundle.flatMap { QuestionLink.scheme(bundle: $0) } == expectedScheme && !["http", "https", "file"].contains(expectedScheme),
                    "app bundle declares the private focus scheme (\(expectedScheme))")

        // Notice state machine: one notice per question, grace against flicker, withdrawal when answered.
        let tokens = (0..<6).map { _ in UUID() }
        var next = 0
        func make() -> UUID { defer { next += 1 }; return tokens[next] }
        var notifier = QuestionNotifier()
        typealias Step = (key: String?, enabled: Bool, now: TimeInterval, expected: [QuestionNotifier.Action])
        let steps: [Step] = [
            ("a", true, 0, [.notify(token: tokens[0], key: "a")]),
            ("a", true, 1, []),
            (nil, true, 5.9, []),
            (nil, true, 6, [.end(token: tokens[0])]),
            (nil, true, 20, []),
            ("a", true, 21, [.notify(token: tokens[1], key: "a")]),
            ("b", true, 22, [.end(token: tokens[1]), .notify(token: tokens[2], key: "b")]),
            ("b", false, 23, [.end(token: tokens[2])]),
            ("b", false, 24, []),
            ("c", true, 30, [.notify(token: tokens[3], key: "c")]),
            (nil, true, 31, []),
            ("c", true, 33, []),
            (nil, true, 37, []),
            (nil, true, 38, [.end(token: tokens[3])])
        ]
        for (index, step) in steps.enumerated() {
            let actions = notifier.observe(key: step.key, enabled: step.enabled, now: step.now, makeToken: make)
            Tests.check(actions == step.expected, "question notifier step \(index): \(actions)")
        }
        Tests.check(notifier.notified == 4 && notifier.token == nil && notifier.withdraw().isEmpty, "notifier ends idle after the last question is gone")

        // Ping Island payload: a plain notification, never an approval, routed to the focus link.
        let notice = IslandProtocol.questionNotice(token: token, question: question.snapshot.text, optionCount: question.snapshot.optionCount,
                                                   windowLabel: question.windowLabel, link: link)
        let metadata = notice["metadata"] as? [String: String] ?? [:]
        let message = metadata["message"] ?? ""
        Tests.check(notice["eventType"] as? String == "Notification" && notice["expectsResponse"] as? Bool == false && notice["intervention"] == nil,
                    "question notice is a plain notification: no intervention and no response expected")
        Tests.check((notice["status"] as? [String: String])?["kind"] == "waitingForInput" && notice["provider"] as? String == "claude" &&
                    notice["sessionKey"] as? String == "claude:agent-question-" + t, "question notice asks for attention in its own Ping Island session")
        Tests.check(notice["metadata"] is [String: String] && metadata["launch_url"] == link && metadata["client_kind"] == "agent-question-notice" &&
                    metadata["notification_type"] == "question_prompt" && metadata["tool_use_id"] == t, "question notice carries the focus link")
        Tests.check(metadata["suppress_in_app_prompt"] == "true" && notice["intervention"] == nil && notice["expectsResponse"] as? Bool == false,
                    "question notice asks Ping Island for an attention notification without answer controls")
        Tests.check(!(metadata["client_name"] ?? "cursor").lowercased().contains("cursor") && metadata["client_bundle_id"] == nil &&
                    (notice["terminalContext"] as? [String: String])?.isEmpty == true && notice["cwd"] == nil,
                    "question notice is not routed to Ping Island's Cursor profile (which would ignore the focus link)")
        Tests.check(message.contains(prompt) && message.contains("4 个选项") && notice["preview"] as? String == message &&
                    !message.contains("RAW_AX_OPTION") && !message.contains("Other..."), "question notice shows the prompt and option count, no option captions")
        let encoded = String(decoding: try JSONSerialization.data(withJSONObject: notice), as: UTF8.self)
        Tests.check(!encoded.contains("\"options\"") && !encoded.contains("approve"), "question notice offers nothing to click in Ping Island")
        let unlinked = IslandProtocol.questionNotice(token: token, question: "q", optionCount: 1, windowLabel: "", link: nil)
        Tests.check((unlinked["metadata"] as? [String: String])?["launch_url"] == nil, "notice without a registered scheme carries no link")
        let end = IslandProtocol.questionEnd(token: token)
        Tests.check(end["eventType"] as? String == "SessionEnd" && end["sessionKey"] as? String == notice["sessionKey"] as? String &&
                    end["expectsResponse"] as? Bool == false && end["intervention"] == nil &&
                    (end["status"] as? [String: String])?["kind"] == "completed", "question withdrawal ends the same Ping Island session")
    }
}
