import Foundation
import ApplicationServices

enum NativeFileTests {
    static let path = "/example/test.txt"
    static let settingsClasses = ["mg-jbqb8w", "mg-ng3xce", "mg-19aaqeu", "mg-7gh5u8", "mg-1ypdohk", "mg-ln7xf2", "mg-1ghz6dp", "mg-1717udv", "mg-ujl8zx", "mg-rys4gj"]
    static func fixture(create: Bool = false) -> Node {
        NativeSummaryTests.map(NativeSummaryTests.fixture()) { node in
            if node.classes.contains("ui-tool-call-line") {
                node.children = [Node(role: "AXStaticText", label: create ? "Write " : "Edit "),
                                 Node(role: "AXStaticText", label: path)]
            }
            if node.classes.contains("ui-uve7l6") {
                node.children = [
                    Node(role: "AXStaticText", label: create ? "This creates a file outside your workspace." : "This edits a file outside your workspace."),
                    Node(role: "AXStaticText", label: " You can change this behavior in "),
                    Node(role: "AXLink", classes: settingsClasses, label: "Settings", children: [Node(role: "AXStaticText", label: "Settings")]),
                    Node(role: "AXStaticText", label: ".")
                ]
            }
        }
    }

    static func raw(seed: pid_t = -210000, snapshot: Node? = nil) -> RawAXFixture {
        let fixture = NativeSummaryTests.raw(seed: seed, snapshot: snapshot ?? self.fixture())
        for (element, values) in fixture.values {
            if values[kAXValueAttribute] as? String == path { fixture.text = element }
            if values[kAXRoleAttribute] as? String == "AXLink" { fixture.actionValues[element] = [kAXPressAction, "AXShowMenu"] }
        }
        fixture.actionValues[fixture.card] = ["AXShowMenu", "AXScrollToVisible"]
        return fixture
    }

    static func match(_ root: Node, version: String? = "3.32.25") -> ApprovalMatch? {
        ApprovalPolicy.match(root, cursorVersion: version)
    }

    static func run() throws {
        let good = fixture()
        guard let valid = match(good) else { Tests.check(false, "new native file candidate fixture matches"); return }
        Tests.check(valid.kind == .fileEdit && valid.content.contains(path), "file request is not mislabelled as a browser summary")
        Tests.check(valid.content.contains("Settings.") && valid.content.contains("修改正文和差异未在此审批卡展示"), "complete original warning and absent diff are disclosed")
        let flat = good.boundedFlatten()!
        Tests.check(flat[valid.approveIndex].label == "Run ⏎" && flat[valid.rejectIndex].label == "Skip", "file projection keeps original button indices")
        Tests.check(match(fixture(create: true))?.kind == .fileCreate, "create file has its own exact warning and kind")
        for version: String? in [nil, "3.32.24", "3.32.26"] { Tests.check(match(good, version: version) == nil, "file layout remains version pinned") }
        for badPath in ["/tmp/a…", "/tmp/a...", "/tmp/../file", "relative/file", "/tmp/file\n", "//server/file", "/", "/tmp/\\file"] {
            let invalid = NativeSummaryTests.map(good) { if $0.label == path { $0.label = badPath } }
            Tests.check(match(invalid) == nil, "incomplete or ambiguous path cannot become an approval")
        }
        let edits: [(String, (inout Node) -> Void)] = [
            ("unknown settings link", { if $0.role == "AXLink" { $0.classes = [] } }),
            ("wrong settings label", { if $0.label == "Settings" { $0.label = "Approve all" } }),
            ("disabled settings", { if $0.role == "AXLink" { $0.enabled = false } }),
            ("wrong warning", { if $0.label.hasPrefix("This edits") { $0.label = "This creates a file outside your workspace." } }),
            ("missing warning", { if $0.classes.contains("ui-uve7l6") { $0.children = [] } }),
            ("hidden additional instruction", { if $0.classes.contains("ui-uve7l6") { $0.children.append(Node(role: "AXStaticText", label: " extra")) } }),
            ("extra scope button", { if NativeSummaryProfile.cardClasses.isSubset(of: Set($0.classes)) { $0.children.append(Node(role: "AXButton", label: "Always Run")) } }),
            ("disabled native Run", { if $0.label == "Run ⏎" { $0.enabled = false } }),
            ("disabled native Skip", { if $0.label == "Skip" { $0.enabled = false } }),
            ("MCP parameter block", { if $0.label == path { $0.classes = [MCPApprovalProfile.code] } }),
            ("nested card", { if $0.classes.contains("ui-tool-call-line") { $0.classes += NativeSummaryProfile.cardClasses.sorted() } })
        ]
        for (label, edit) in edits { Tests.check(match(NativeSummaryTests.map(good, edit)) == nil, "file profile rejects \(label)") }
        var detachedSettings = good
        let settings = detachedSettings.children[1].children.remove(at: 2)
        detachedSettings.children.append(settings)
        Tests.check(match(detachedSettings) == nil, "Settings from outside the risk region cannot be borrowed")
        let downgrade = NativeSummaryTests.map(NativeSummaryTests.fixture()) {
            if $0.classes.contains("ui-tool-call-line") { $0.children = [Node(role: "AXStaticText", label: "Edit "), Node(role: "AXStaticText", label: path)] }
        }
        Tests.check(match(downgrade) == nil && NativeSummaryProfile.match(downgrade, cursorVersion: "3.32.25") == nil, "missing file warning cannot downgrade to generic summary")
        for parts in [["Ed", "it /example/test.txt"], ["Edit relative/file"], [" Edit /example/test.txt"], ["Write…"], ["Create"]] {
            let ambiguous = NativeSummaryTests.map(NativeSummaryTests.fixture()) {
                if $0.classes.contains("ui-tool-call-line") { $0.children = parts.map { Node(role: "AXStaticText", label: $0) } }
            }
            Tests.check(match(ambiguous) == nil, "fragmented or invalid file action cannot downgrade into a summary")
        }
        let clickable = NativeSummaryTests.map(good) { if $0.classes.contains("ui-tool-call-line") { $0.classes.append("ui-tool-call-line--clickable") } }
        Tests.check(match(clickable) == nil, "file projection never erases a clickable header restriction")
        let detailButton = NativeSummaryTests.map(good) {
            if $0.classes.contains("ui-tool-call-line") { $0.role = "AXButton"; $0.classes = ["ui-19aaqeu", "ui-1yn0g08", "ui-1ypdohk"] }
        }
        Tests.check(match(detailButton)?.kind == .fileEdit, "separately verified file-detail header button remains supported")
        let changed = NativeSummaryTests.map(good) { if $0.label == path { $0.label = "/example/changed.txt" } }
        Tests.check(match(changed).map { $0.kind == .fileEdit && $0.fingerprint != valid.fingerprint } == true, "new full path remains valid but invalidates old approval")
        let actual = raw()
        let scan = actual.scanner().scan()
        Tests.check(scan.state == "recognized_file_approval" && scan.candidates.count == 1 && !scan.truncated, "new file raw AX reaches production capture and file matching")
        Tests.check(scan.candidates.first?.allow == actual.run && scan.candidates.first?.deny == actual.skip, "Settings is never returned as an approval target")
        let press = raw(); press.actionValues[press.card] = [kAXPressAction]
        let failed = press.scanner().scan()
        let field = failed.cardDiagnostics.first?["field_diagnostic"] as? [String: Any]
        Tests.check(failed.truncated && failed.candidates.isEmpty && field?["failure"] as? String == "unsupported_action", "unknown root press remains blocked with exact reason")
        let diagnostic = failed.cardDiagnostics.first?["diagnostic_only_shape"] as? [String: Any]
        Tests.check(diagnostic?["complete"] as? Bool == true && failed.cardDiagnostics.first?["approval_eligible"] as? Bool == false, "fallback structural capture cannot become an executable candidate")
        let unavailable = raw(); unavailable.actionErrors[unavailable.card] = .cannotComplete
        let unreadable = unavailable.scanner().scan()
        Tests.check(((unreadable.cardDiagnostics.first?["field_diagnostic"] as? [String: Any])?["failure"] as? String) == "action_read_error", "action error distinguished from unsupported action")
        let conflict = raw(); conflict.value(conflict.card, kAXTitleAttribute, "one" as CFString); conflict.value(conflict.card, kAXDescriptionAttribute, "two" as CFString)
        let conflictScan = conflict.scanner().scan()
        Tests.check(((conflictScan.cardDiagnostics.first?["field_diagnostic"] as? [String: Any])?["failure"] as? String) == "conflicting_text_sources", "root text source conflict has independent evidence")
        let secret = "https://example.invalid/PRIVATE?Signature=SECRET"
        let injected = raw(); injected.actionValues[injected.card] = [secret]
        let sanitized = injected.scanner().scan()
        let serialized = String(decoding: try JSONSerialization.data(withJSONObject: sanitized.cardDiagnostics), as: UTF8.self)
        Tests.check(!serialized.contains("SECRET") && !serialized.contains(path) && !serialized.contains("example.invalid"), "diagnostics never leak unknown action strings or file paths")
        let before = scan.candidates[0]
        actual.actionValues[actual.card] = ["AXScrollToVisible"]
        let after = actual.scanner().scan()
        Tests.check(after.candidates.count == 1 && !NativeDecisionGate.valid(original: before, scan: after, access: AXAccess(source: actual.source), elapsed: 1, active: true), "standard nonapproval action metadata still binds the snapshot")
        let other = raw(seed: -220000)
        actual.values.merge(other.values) { existing, _ in existing }
        actual.actionValues.merge(other.actionValues) { existing, _ in existing }
        actual.children(actual.window, [actual.card, other.card])
        let multiple = actual.scanner().scan()
        Tests.check(multiple.state == "ambiguous_multiple_approvals" && multiple.candidates.count == 2, "multiple visible new file cards cannot be implicitly approved")
    }
}
