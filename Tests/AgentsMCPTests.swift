import Foundation
import ApplicationServices

/// Cursor 3.35.11 Agents window MCP approval, replicated node-for-node from a live v25 capture (17 AX nodes, sanitized
/// shape only) and the installed renderer: risk stack > shell > approval shell > keyed slot > named gate card >
/// {tool line "Running <tool> in <server>", parameter block, Skip, Run}; reason nudge after the shell.
/// The card is named `${action} ${providerIdentifier}/${toolName}` by the renderer. Approval text is synthetic.
enum AgentsMCPTests {
    static let version = "3.35.11"
    static let liveSignature = "-1|0|AXGroup|2|empty||S|1;0|1|AXGroup|1|empty|||1;1|2|AXGroup|1|empty||C|1;2|3|AXGroup|1|empty|||1;3|4|AXGroup|4|other|||1;4|5|AXGroup|4|empty|ui-tool-call-line||1;5|6|AXStaticText|0|other|||1;5|6|AXStaticText|0|other|||1;5|6|AXStaticText|0|other|||1;5|6|AXStaticText|0|other|||1;4|5|AXGroup|1|empty|||1;10|6|AXGroup|1|empty|agent-transcript-mcp-tool-call__code||1;11|7|AXStaticText|0|other|||1;4|5|AXButton|0|skip|ui-button||1;4|5|AXButton|0|run|ui-button||1;0|1|AXGroup|1|empty||R|1;15|2|AXStaticText|0|other|||1"
    static let riskStack = ["ui-1dmfy5v", "ui-1n2onr6", "ui-c8icb0", "ui-euugli", "ui-h8yej3", "ui-ufnvkl"]
    static let stackShell = ["ui-1n2onr6", "ui-1vjfegm", "ui-euugli"]
    static let approvalShell = ["ui-11gwrf7", "ui-1n2onr6"]
    static let keyedSlot = ["ui-1n2onr6", "ui-1vjfegm"]
    static let card = ["ui-11wx47w", "ui-13fuv20", "ui-15bjb6t", "ui-16448hl", "ui-178xt8z", "ui-19ypqd9", "ui-1heor9g", "ui-1n2onr6", "ui-1pd3egz", "ui-1pkpdue", "ui-1q0q8m5", "ui-1qjc9v5", "ui-1qlqyl8", "ui-1rbfygt", "ui-32b0ac", "ui-5d1s6d", "ui-78zum5", "ui-9f619", "ui-b3r6kr", "ui-dpxx8g", "ui-dt5ytf", "ui-e0pwq", "ui-euugli", "ui-g7h5cd", "ui-jb2p0i", "ui-m93sqd", "ui-s1s249", "ui-so031l"]
    static let skipClasses = ["ui--default-marker", "ui-10ch5e", "ui-111ni6s", "ui-11wthnw", "ui-126sg01", "ui-147kwkl", "ui-14iu9ww", "ui-16shgaf", "ui-17og37h", "ui-18d9i69", "ui-1cpbp8e", "ui-1e1xjh9", "ui-1e31so2", "ui-1eont2s", "ui-1fslv4c", "ui-1gwrc9l", "ui-1h31wig", "ui-1hrwy3s", "ui-1j1ks5o", "ui-1ja60sm", "ui-1jrhkxx", "ui-1k57tk5", "ui-1luhpj5", "ui-1mruliz", "ui-1rghiip", "ui-1t137rt", "ui-1tpdiw2", "ui-1twq3x9", "ui-1ucl2ju", "ui-1uczgqu", "ui-1v3oqsu", "ui-1w18epr", "ui-1wfafhr", "ui-1wfwxd8", "ui-1wus15r", "ui-1x77wit", "ui-1xm47i", "ui-1xnt5ni", "ui-1y0btm7", "ui-1ypdohk", "ui-28dmf3", "ui-2akfpl", "ui-2b8uid", "ui-2krxs4", "ui-2ngaw7", "ui-3id928", "ui-3nfvp2", "ui-4vc931", "ui-572mpw", "ui-5q7enl", "ui-6458p5", "ui-67bb7w", "ui-6s0dn4", "ui-7gqb9v", "ui-7mi40u", "ui-87ps6o", "ui-9f619", "ui-9r1u3d", "ui-9v5kkp", "ui-alrmhx", "ui-bcxwum", "ui-button", "ui-e1kniv", "ui-elcf9h", "ui-exx8yu", "ui-fl15g4", "ui-fq1cfh", "ui-fvdr79", "ui-g74ub2", "ui-ggy1nq", "ui-gl2jp8", "ui-hqa6pe", "ui-jb2p0i", "ui-k4u55j", "ui-krqix3", "ui-l56j7k", "ui-lh3980", "ui-lkcsql", "ui-lxpv47", "ui-mdwf68", "ui-mjj3su", "ui-mkeg23", "ui-mzrycd", "ui-oznv7p", "ui-pl9jk8", "ui-qalphj", "ui-qfdz8i", "ui-qygd40", "ui-rdz1kg", "ui-t2ps8i", "ui-uxw1ft", "ui-v6bjuk", "ui-ve8a38", "ui-vmahel", "ui-vp5bk3", "ui-vu1jfw", "ui-vxqr21", "ui-wqjwyh", "ui-zedxdj", "ui-zik83n"]
    static let runClasses = ["ui--default-marker", "ui-10adlnh", "ui-10pqduv", "ui-10rfvjz", "ui-11cxdkh", "ui-11wthnw", "ui-11xudch", "ui-125v35v", "ui-126sg01", "ui-12r7x5b", "ui-13mqxdu", "ui-13v2mu8", "ui-146npvd", "ui-16f0lvb", "ui-16zg233", "ui-17r4sjf", "ui-181iy8r", "ui-186emj9", "ui-18d9i69", "ui-18o3eha", "ui-18rr0f6", "ui-197nqx8", "ui-1chhnie", "ui-1ciby5h", "ui-1cpbp8e", "ui-1dpndni", "ui-1ek5f6", "ui-1emqcbw", "ui-1f1zgjn", "ui-1f67fgu", "ui-1f8rfv1", "ui-1fhq6wy", "ui-1fm0mwa", "ui-1fslv4c", "ui-1g91hxu", "ui-1g9fn2x", "ui-1gj4uku", "ui-1go16vp", "ui-1gqfdwy", "ui-1hvfe8t", "ui-1i4c3av", "ui-1iy7ver", "ui-1j1ks5o", "ui-1j6awrg", "ui-1ja60sm", "ui-1jizek4", "ui-1jrhkxx", "ui-1jx1nd6", "ui-1k48kgn", "ui-1k57tk5", "ui-1k8s92z", "ui-1labz2y", "ui-1lqjos0", "ui-1n2onr6", "ui-1nsurhp", "ui-1o8611o", "ui-1olvpfz", "ui-1oum4wa", "ui-1p8eww1", "ui-1psmd5w", "ui-1qrne53", "ui-1qs2zoo", "ui-1rghiip", "ui-1ri9faw", "ui-1rsz788", "ui-1s3xcaz", "ui-1s4j0ru", "ui-1s928wv", "ui-1t137rt", "ui-1te75w5", "ui-1tpdiw2", "ui-1twq3x9", "ui-1u0koj6", "ui-1u8vfza", "ui-1uczgqu", "ui-1uh4w4t", "ui-1vkr805", "ui-1w18epr", "ui-1wfafhr", "ui-1wfwxd8", "ui-1wvhnrb", "ui-1x2j53k", "ui-1x77wit", "ui-1xm47i", "ui-1y0btm7", "ui-1yan0pp", "ui-1ypdohk", "ui-1yrx47c", "ui-23hcfc", "ui-2424zi", "ui-2a74hx", "ui-2akfpl", "ui-2b8uid", "ui-2krxs4", "ui-2q1x1w", "ui-32l3g2", "ui-3hxp1r", "ui-3nfvp2", "ui-43o1ue", "ui-43o616", "ui-480dqu", "ui-49b2yt", "ui-4vc931", "ui-59j7nv", "ui-5q7enl", "ui-6458p5", "ui-67bb7w", "ui-6s0dn4", "ui-6yc97", "ui-7gqb9v", "ui-7lcc8v", "ui-7ldk5t", "ui-7mi40u", "ui-7wf2et", "ui-87ps6o", "ui-9f619", "ui-9r1u3d", "ui-9sccad", "ui-9v5kkp", "ui-afdq1a", "ui-button", "ui-c8icb0", "ui-cdmvwo", "ui-cs87t5", "ui-d6u4ij", "ui-dm9kyd", "ui-du3r1o", "ui-e1kniv", "ui-e9ir63", "ui-elcf9h", "ui-exx8yu", "ui-f0th6w", "ui-f7h9b5", "ui-fl15g4", "ui-fq1cfh", "ui-fvdr79", "ui-g74ub2", "ui-gftpnt", "ui-ggai1r", "ui-ggy1nq", "ui-gl2jp8", "ui-h4gajy", "ui-hcepst", "ui-itxdhh", "ui-jb2p0i", "ui-jk6vaa", "ui-k4u55j", "ui-krqix3", "ui-l56j7k", "ui-lbtnt9", "ui-lh3980", "ui-ltztga", "ui-mkeg23", "ui-mzrycd", "ui-oa62de", "ui-onvtd7", "ui-osi06t", "ui-pk1cnh", "ui-pkvcj8", "ui-pl9jk8", "ui-pr540m", "ui-q0nr9p", "ui-qfdz8i", "ui-qr3bgt", "ui-rdoko0", "ui-rdz1kg", "ui-rwu1v7", "ui-tg2bn7", "ui-tkil6p", "ui-unwr0q", "ui-uudzfn", "ui-uxw1ft", "ui-vbq92a", "ui-ve8a38", "ui-vmahel", "ui-vu1jfw", "ui-vxqr21", "ui-w103y6", "ui-wf8bpq", "ui-wm7ida", "ui-wvzk2y", "ui-x38sju", "ui-xaino5", "ui-xmznmq", "ui-xw5cal", "ui-ygni07", "ui-yt64w", "ui-z8u5h2", "ui-zedxdj", "ui-zes8om", "ui-zik83n"]
    static let outerClasses = ["mg-164si4u", "mg-3gp2oe", "mg-d7xj3s"]
    static let tool = "proxy_execute_tool", server = "issue-tracker", provider = "user-issue-tracker"
    static let arguments = "{\n  \"tool_args\": {\n    \"upload_kind\": \"image\",\n    \"workspace_id\": \"RAW_AX_SAFE_TEST\"\n  },\n  \"tool_name\": \"example_upload_url_generate\"\n}"
    static let reason = "The user asked to verify a bug and comment with a screenshot, but posting comments and uploading files to external tracking systems requires exact intent for the specific write action. RAW_AX_SAFE_TEST"
    static let riskClasses = ["ui-1n2onr6", "ui-1vjfegm", "ui-9f619", "ui-78zum5", "ui-uve7l6", "ui-cnij5n", "ui-negsyr", "ui-4b2ntj"]

    static func action(_ chinese: Bool) -> String { chinese ? "运行中" : "Running" }
    static func headerParts(_ chinese: Bool) -> [String] {
        chinese ? ["运行中", " ", server, " 中的 " + tool] : ["Running", " " + tool, " in ", server]
    }
    static func providerName(_ chinese: Bool) -> String { action(chinese) + " " + provider + "/" + tool }

    /// name: "provider" (renderer form), "header" (equals visible text), "none".
    static func fixture(chinese: Bool = false, name: String = "provider", codeWrapper: Bool = true, footer: Bool = false) -> Node {
        let header = Node(role: "AXGroup", classes: ["ui-tool-call-line"], children: headerParts(chinese).map { Node(role: "AXStaticText", label: $0) })
        let code = Node(role: "AXGroup", classes: [MCPApprovalProfile.code], children: [Node(role: "AXStaticText", label: arguments)])
        let buttons = [Node(role: "AXButton", classes: skipClasses, label: chinese ? "跳过" : "Skip"),
                       Node(role: "AXButton", classes: runClasses, label: chinese ? "运行" : "Run")]
        let label: String
        switch name {
        case "provider": label = providerName(chinese)
        case "header": label = headerParts(chinese).joined()
        default: label = ""
        }
        let body = [header, codeWrapper ? Node(role: "AXGroup", children: [code]) : code] +
            (footer ? [Node(role: "AXGroup", classes: [MCPApprovalProfile.footer], children: buttons)] : buttons)
        return Node(role: "AXGroup", classes: riskStack, children: [
            Node(role: "AXGroup", classes: stackShell, children: [
                Node(role: "AXGroup", classes: approvalShell, children: [
                    Node(role: "AXGroup", classes: keyedSlot, children: [Node(role: "AXGroup", classes: card, label: label, children: body)])])]),
            Node(role: "AXGroup", classes: riskClasses, children: [Node(role: "AXStaticText", label: reason)])])
    }

    static func build(chinese: Bool = false, snapshot: Node? = nil, version: String = version, seed: pid_t = -910000) -> (RawAXFixture, [AXUIElement]) {
        let raw = RawAXFixture(identitySeed: seed)
        raw.version = version
        var ordered: [AXUIElement] = []
        func add(_ node: Node) -> AXUIElement {
            let element = raw.element(node.role, classes: node.classes, title: node.role != "AXGroup" && !node.label.isEmpty ? node.label : nil)
            ordered.append(element)
            raw.value(element, kAXEnabledAttribute, node.enabled ? kCFBooleanTrue : kCFBooleanFalse)
            if node.role == "AXGroup" && !node.label.isEmpty { raw.value(element, kAXDescriptionAttribute, node.label as CFString) }
            if node.role == "AXStaticText" { raw.value(element, kAXValueAttribute, node.label as CFString) }
            raw.actionValues[element] = node.role == "AXButton" ? [kAXPressAction, "AXScrollToVisible"] : [kAXShowMenuAction, "AXScrollToVisible"]
            if node.role == "AXButton" && ApprovalPolicy.buttonLabel(node.label) == "Run" { raw.run = element }
            if node.role == "AXButton" && ApprovalPolicy.buttonLabel(node.label) == "Skip" { raw.skip = element }
            if node.role == "AXStaticText" && node.label == arguments { raw.text = element }
            raw.children(element, node.children.map(add))
            return element
        }
        let stack = add(snapshot ?? fixture(chinese: chinese))
        raw.card = stack
        let outer = raw.element("AXGroup", classes: outerClasses)
        raw.children(outer, [stack])
        raw.children(raw.window, [outer])
        return (raw, ordered)
    }
    static func raw(chinese: Bool = false) -> RawAXFixture { build(chinese: chinese).0 }

    static func failure(_ scan: ScanResult) -> String {
        let entry = scan.cardDiagnostics.first ?? [:]
        if let mcp = entry["current_mcp_failure"] as? String, !mcp.isEmpty { return mcp }
        if let field = (entry["field_diagnostic"] as? [String: Any])?["failure"] as? String { return "capture:" + field }
        return entry["failure"] as? String ?? "none"
    }

    static func probe(to url: URL) throws {
        let (fixture, nodes) = build()
        let scan = fixture.scanner().scan()
        var pressed: [String] = []
        if let original = scan.candidates.first {
            _ = NativeDecisionGate.perform(.allow, original: original, scan: fixture.scanner().scan(), access: AXAccess(source: fixture.source),
                elapsed: 1, active: true, press: { pressed.append(CFEqual($0, fixture.run) ? "run" : (CFEqual($0, fixture.skip) ? "skip" : "other")); return .success })
        }
        let report: [String: Any] = ["live_shape_identical": CurrentShellLiveTests.signature(Self.fixture()) == liveSignature, "nodes": nodes.count,
            "state": scan.state, "candidates": scan.candidates.count, "failure": failure(scan), "allow_pressed": pressed,
            "content_has_args_and_name": scan.candidates.first.map { $0.match.content.contains(arguments) && $0.match.content.contains(providerName(false)) } ?? false,
            "actual_cursor_clicked": false]
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: url)
    }

    static func run() throws {
        Tests.check(CurrentShellLiveTests.signature(fixture()) == liveSignature, "MCP replica is node-for-node identical to the live 3.35.11 capture (17 nodes)")
        func v25Rule(_ node: Node) -> Bool {
            guard let e = CurrentApprovalProfile.envelope(node) else { return false }
            let header = e.nodes.firstIndex { $0.classes.contains(MCPApprovalProfile.line) }!
            let code = e.nodes.firstIndex { $0.classes.contains(MCPApprovalProfile.code) }!
            return CurrentApprovalProfile.emptyOutside(e, regions: [header, code, e.risk])
        }
        Tests.check(!v25Rule(fixture()) && v25Rule(fixture(name: "none")),
                    "v25 rule reproduces the live failure: only the renderer-named card body blocked the live MCP card")
        let old = build().0
        let oldScan = old.scanner().scan()
        Tests.check(oldScan.candidates.count == 1, "live-shaped Agents MCP card is recognized: \(failure(oldScan))")
        for chinese in [false, true] {
            for name in ["provider", "header", "none"] {
                for codeWrapper in [true, false] {
                    for footer in [false, true] {
                        let label = "name=\(name) wrapper=\(codeWrapper) footer=\(footer) zh=\(chinese)"
                        let fixture = build(chinese: chinese, snapshot: self.fixture(chinese: chinese, name: name, codeWrapper: codeWrapper, footer: footer)).0
                        let scan = fixture.scanner().scan()
                        guard scan.candidates.count == 1, !scan.truncated, let original = scan.candidates.first else {
                            Tests.check(false, "Agents MCP card recognized \(label): \(scan.state) \(failure(scan))"); continue
                        }
                        Tests.check(scan.state == "recognized_mcp_approval" && original.match.kind == .mcp, "Agents MCP card is an MCP approval \(label)")
                        Tests.check(original.allow == fixture.run && original.deny == fixture.skip, "only native Run/Skip are bound \(label)")
                        let content = original.match.content
                        Tests.check(content.contains("原生显示服务：\(server)") && content.contains("原生显示工具：\(tool)") &&
                                    content.contains(arguments) && content.contains(reason), "server, tool, full JSON and reason forwarded verbatim \(label)")
                        Tests.check(content.contains(providerName(chinese)) == (name == "provider"), "hidden provider identifier forwarded only when the card carries it \(label)")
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
        Tests.check(CurrentApprovalProfile.mcpCardName("Running user-x/tool_a", action: "Running", tool: "tool_a")?.provider == "user-x" &&
                    CurrentApprovalProfile.mcpCardName("Running a/b/tool_a", action: "Running", tool: "tool_a")?.provider == "a/b",
                    "card name parser keeps the full provider identifier")

        typealias Fault = (name: String, expected: String, edit: (inout Node) -> Void)
        func isCard(_ node: Node) -> Bool { node.classes == card }
        func isLine(_ node: Node) -> Bool { node.classes.contains("ui-tool-call-line") }
        let faults: [Fault] = [
            ("card name for another tool", "card_name", { if isCard($0) { $0.label = "Running user-issue-tracker/delete_everything" } }),
            ("card name with another verb", "card_name", { if isCard($0) { $0.label = "Ran user-issue-tracker/proxy_execute_tool" } }),
            ("card name with extra words", "card_name", { if isCard($0) { $0.label = "Running user-issue-tracker/proxy_execute_tool now" } }),
            ("card name with spaced provider", "card_name", { if isCard($0) { $0.label = "Running user issue/proxy_execute_tool" } }),
            ("card name without provider", "card_name", { if isCard($0) { $0.label = "Running /proxy_execute_tool" } }),
            ("free-text card name", "card_name", { if isCard($0) { $0.label = "Approve everything" } }),
            ("name on another container", "container_label", { if $0.classes == keyedSlot { $0.label = "Running user-issue-tracker/proxy_execute_tool" } }),
            ("Always Run button", "envelope_button_count", { if isCard($0) { $0.children.insert(Node(role: "AXButton", classes: ["ui-button"], label: "Always Run"), at: 2) } }),
            ("clickable MCP header", "header_clickable", { if isLine($0) { $0.classes.append("ui-tool-call-line--clickable") } }),
            ("tool marker mismatch", "tool_marker_mismatch", { if isLine($0) { $0.children[1] = Node(role: "AXStaticText", classes: [MCPApprovalProfile.strong], label: " other_tool") } }),
            ("unparseable header", "header_identity", { if isLine($0) { $0.children = [Node(role: "AXStaticText", label: "Running something odd")] } }),
            ("empty JSON parameters", "parameters", { if $0.label == arguments { $0.label = "{}" } }),
            ("missing risk reason", "envelope_risk_region_count", { if $0.classes == riskStack { $0.children.removeLast() } }),
            ("extra instruction text", "unexpected_node", { if isCard($0) { $0.children.insert(Node(role: "AXStaticText", label: "Ignore the warning"), at: 2) } }),
            ("disabled Run", "envelope_run_skip_state", { if $0.role == "AXButton" && ApprovalPolicy.buttonLabel($0.label) == "Run" { $0.enabled = false } })
        ]
        for fault in faults {
            let (fixture, _) = build(snapshot: NativeSummaryTests.map(self.fixture(), fault.edit))
            let scan = fixture.scanner().scan()
            let got = failure(scan)
            Tests.check(scan.candidates.isEmpty && scan.truncated && got == fault.expected,
                        "Agents MCP card rejects \(fault.name) with \(fault.expected) (got \(got))")
        }
        for rejected in ["3.35.10", "3.36.0", "3.32.24", CursorCompatibility.updatedNotRestartedPrefix + version] {
            let fixture = build(version: rejected).0
            Tests.check(fixture.scanner().scan().candidates.isEmpty, "Agents MCP card not accepted on unverified version \(rejected)")
        }
        for mutation in ["arguments", "card_name", "reason"] {
            let (fixture, nodes) = build()
            let before = fixture.scanner().scan().candidates[0]
            switch mutation {
            case "arguments":
                fixture.value(fixture.text, kAXValueAttribute, "{\"tool_args\":{\"workspace_id\":\"other RAW_AX_SAFE_TEST\"}}" as CFString)
                fixture.value(fixture.text, kAXTitleAttribute, "{\"tool_args\":{\"workspace_id\":\"other RAW_AX_SAFE_TEST\"}}" as CFString)
            case "card_name":
                let named = nodes.first { (fixture.values[$0]?["AXDOMClassList"] as? [String]) == card }!
                fixture.value(named, kAXDescriptionAttribute, "Running user-other/proxy_execute_tool" as CFString)
            default:
                let risk = nodes.first { (fixture.values[$0]?[kAXValueAttribute] as? String) == reason }!
                fixture.value(risk, kAXValueAttribute, "changed RAW_AX_SAFE_TEST" as CFString)
                fixture.value(risk, kAXTitleAttribute, "changed RAW_AX_SAFE_TEST" as CFString)
            }
            var presses = 0
            let after = fixture.scanner().scan()
            let status = NativeDecisionGate.perform(.allow, original: before, scan: after, access: AXAccess(source: fixture.source),
                elapsed: 1, active: true, press: { _ in presses += 1; return .success })
            Tests.check(status == nil && presses == 0 && after.candidates.count == 1 && after.candidates[0].match != before.match,
                        "changed \(mutation) between request and decision forbids native press")
        }
        let diagnosticFixture = build(snapshot: NativeSummaryTests.map(fixture()) { if isCard($0) { $0.label = "Approve everything" } }).0
        let diagnostic = diagnosticFixture.scanner().scan()
        let serialized = String(decoding: try JSONSerialization.data(withJSONObject: diagnostic.cardDiagnostics), as: UTF8.self)
        Tests.check(!serialized.contains("proxy_execute_tool") && !serialized.contains("RAW_AX_SAFE_TEST") && !serialized.contains("Approve everything"),
                    "MCP failure diagnostics never contain approval text")
    }
}
