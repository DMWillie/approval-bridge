import Cocoa
import ApplicationServices

enum ScanEvidenceTests {
    static func run() throws {
        let fixture = RawAXFixture()
        let result = fixture.scanner().scan()
        let evidence = result.scanEvidence
        let counters = evidence["counters"] as! [String: Int]
        Tests.check(result.candidates.count == 1 && !result.truncated, "evidence observer does not change valid scanner outcome")
        Tests.check(result.targetPID == -123 && result.targetVersion == "3.32.10", "scan reports the actual discovered target metadata")
        Tests.check(counters["marker:ui-shell-tool-call--pending"] == 1, "evidence records whether pending root was really traversed")
        Tests.check(counters["marker:ui-shell-tool-call__run-btn"] == 1, "evidence records native Run marker independently from matcher")
        Tests.check(counters["source:AXTitle:run", default: 0] > 0, "evidence records button field category without its raw value")
        let text = String(data: try JSONSerialization.data(withJSONObject: evidence, options: [.sortedKeys]), encoding: .utf8)!
        Tests.check(!text.contains("RAW_AX_SAFE_TEST") && !text.contains("isolated scanner test"), "evidence excludes command and window title")
        let tracker = ScanEvidence()
        let secret = "https://example.invalid/upload?Signature=PRIVATE_EXAMPLE_ONLY"
        tracker.observe(fixture.run, role: "AXButton", classes: [CardProfiles.run, secret], window: 1, depth: 5, childCount: 0)
        tracker.recordRead(fixture.run, attribute: kAXTitleAttribute, error: .success, value: secret as CFString)
        tracker.recordRead(fixture.run, attribute: "private-attribute-" + secret, error: .success, value: secret as CFString)
        let serialized = String(data: try JSONSerialization.data(withJSONObject: tracker.snapshot), encoding: .utf8)!
        Tests.check(!serialized.contains("Signature") && !serialized.contains("example.invalid") && !serialized.contains("PRIVATE"), "URL and signed parameters never enter evidence keys or values")
        Tests.check(!serialized.contains("private-attribute"), "unknown field names cannot inject private text into diagnostics")
        Tests.check(serialized.contains("other"), "non-approval text reduced to a fixed category")
        tracker.reset()
        Tests.check(tracker.counts.isEmpty && (tracker.snapshot["control_trace"] as! [[String: Any]]).isEmpty, "each scan discards the previous observations")
        for (raw, category) in [("Run ⏎", "run"), ("Run\n↵", "run"), ("Skip", "skip"), ("Settings", "settings"),
                                ("", "empty"), ("Run rm arbitrary", "other"), ("Edit /private/example", "other") ] {
            Tests.check(ScanEvidence.kind(raw) == category, "fixed diagnostic text category: \(category)")
        }
        Tests.check(ScanEvidence.kind(String(repeating: "Run ", count: 100)) == "other", "long text is not processed as a control label")
        let passive = AXAccess(source: fixture.source)
        let beforeReads = fixture.reads.count
        _ = passive.read(fixture.run, kAXTitleAttribute)
        _ = passive.evidence.snapshot
        Tests.check(fixture.reads.count == beforeReads + 1, "collecting evidence adds no extra AX value requests")
        for index in 0..<350 {
            let node = AXUIElementCreateApplication(pid_t(-60000 - index))
            tracker.observe(node, role: "AXButton", classes: [], window: 0, depth: 1, childCount: 0)
        }
        Tests.check((tracker.snapshot["control_trace"] as! [[String: Any]]).count == 300, "control trace stays bounded")
        Tests.check(tracker.counts["trace_entries_dropped"] == 50, "diagnostic limit is explicit rather than pretending full coverage")
        var molten = FlattenedMCPTests.fixture()
        molten.classes = Array(ShellRowProfile.riskStackClasses)
        let unknown = MCPProfileTests.raw(identitySeed: -91000, snapshot: molten)
        unknown.version = "3.32.25"
        let observed = unknown.scanner().scan()
        Tests.check(observed.state == "scan_incomplete_no_click" && observed.truncated && observed.candidates.isEmpty,
                    "unverified MCP with missing transcript row is not reported as no approval")
        let diagnostic = observed.cardDiagnostics.first!
        Tests.check(diagnostic["profile"] as? String == "unverified_mcp_container" && diagnostic["approval_eligible"] as? Bool == false,
                    "new renderer capture is diagnostic-only and cannot become an approval candidate")
        let shape = diagnostic["shape"] as! [String: Any]
        let outline = shape["nodes"] as! [[String: Any]]
        Tests.check(shape["complete"] as? Bool == true && outline.count == molten.boundedFlatten()!.count,
                    "diagnostic snapshot retains full bounded subtree with explicit parent indices")
        Tests.check(outline.first?["risk_stack"] as? Bool == true && outline[1]["parent"] as? Int == 0,
                    "diagnostic root is the nearest renderer reason stack")
        Tests.check(outline.contains { $0["nonempty_json_object"] as? Bool == true },
                    "parameter completeness is recorded as a boolean, not content")
        let privateText = String(decoding: try JSONSerialization.data(withJSONObject: diagnostic), as: UTF8.self)
        Tests.check(!privateText.contains(MCPProfileTests.marker) && !privateText.contains("approval-probe") && !privateText.contains("Explicit confirmation"),
                    "live-style unknown MCP diagnostics exclude arguments, identity and risk text")
        var relay = ApprovalRelay<LiveCandidate>()
        Tests.check(relay.observe(card: nil, reliable: ApprovalPolicy.reliableScan(state: observed.state, truncated: observed.truncated), enabled: true, now: 0).start == nil,
                    "unknown MCP never starts an island request even when monitoring is enabled")
        let valid = RawAXFixture(identitySeed: -92000)
        valid.version = "3.32.25"
        Tests.check(valid.scanner().scan().candidates.count == 1, "mixed-layout control is independently valid on the same target version")
        unknown.values.merge(valid.values) { previous, _ in previous }
        unknown.contents(unknown.window, [unknown.card, valid.card])
        let mixed = unknown.scanner().scan()
        Tests.check(mixed.truncated && mixed.candidates.isEmpty, "unknown layout blocks selecting another request from the same scan")
        molten.classes = ["ui-11gwrf7", "ui-1n2onr6"]
        let noRisk = MCPProfileTests.raw(identitySeed: -93000, snapshot: molten)
        noRisk.version = "3.32.25"
        let noRiskScan = noRisk.scanner().scan()
        Tests.check(noRiskScan.truncated && (noRiskScan.cardDiagnostics.first?["nodes"] as? Int) == molten.boundedFlatten()!.count,
                    "known card shell is captured without requiring a visible risk stack")
        molten.classes = []
        let noRoot = MCPProfileTests.raw(identitySeed: -94000, snapshot: molten)
        noRoot.version = "3.32.25"
        let noRootScan = noRoot.scanner().scan()
        Tests.check(noRootScan.truncated && noRootScan.candidates.isEmpty && noRootScan.cardDiagnostics.count == 2 &&
                    noRootScan.cardDiagnostics.contains { $0["failure"] as? String == "generic_run_without_supported_container" },
                    "missing every known wrapper still fails closed with parameter-only evidence")
        Tests.check(noRootScan.cardDiagnostics.first?["capture_scope"] as? String == "parameter_only" &&
                    noRootScan.cardDiagnostics.first?["native_card_completeness_verified"] as? Bool == false,
                    "complete parameter subtree never claims a complete native approval card")
        let injected = Node(role: secret, classes: [secret], label: secret, identifier: secret)
        let safeShape = String(decoding: try JSONSerialization.data(withJSONObject: ScanEvidence.cardShape(injected)), as: UTF8.self)
        Tests.check(!safeShape.contains("Signature") && !safeShape.contains("PRIVATE") && !safeShape.contains("example.invalid"),
                    "shape redacts arbitrary roles, classes, identifiers and labels")
        let large = Node(role: "AXGroup", children: Array(repeating: Node(role: "AXStaticText", label: secret), count: 161))
        Tests.check(ScanEvidence.cardShape(large)["complete"] as? Bool == false,
                    "oversized shape reports a limit rather than silently truncating")
        let absent = RawAXFixture()
        absent.children(absent.window, [])
        let empty = absent.scanner().scan()
        Tests.check(empty.candidates.isEmpty && (empty.scanEvidence["counters"] as! [String: Int])["marker:ui-shell-tool-call--pending"] == nil,
                    "evidence distinguishes a valid scan with no pending marker")
    }
}
