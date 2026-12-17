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

    static func namedFixture(chinese: Bool = false) -> Node {
        let action = chinese ? "编辑" : "Edit"
        let title = action + " " + path
        let header = Node(role: "AXButton", classes: ["ui-19aaqeu", "ui-1yn0g08", "ui-1ypdohk"], label: title, children: [
            Node(role: "AXStaticText", label: action), Node(role: "AXStaticText", label: " "),
            Node(role: "AXStaticText", classes: ["ui-4b2ntj"], label: path)
        ])
        let card = Node(role: "AXGroup", classes: ["ui-1n2onr6", "ui-9f619", "ui-m93sqd", "ui-5d1s6d", "ui-1qjc9v5"], label: title, children: [
            header, Node(role: "AXButton", classes: ["ui-button"], label: chinese ? "跳过" : "Skip"),
            Node(role: "AXButton", classes: ["ui-button"], label: chinese ? "运行 ⏎" : "Run ⏎")
        ])
        return Node(role: "AXGroup", classes: ["ui-ufnvkl", "ui-1dmfy5v"], children: [
            Node(role: "AXGroup", children: [Node(role: "AXGroup", classes: ["ui-11gwrf7", "ui-1n2onr6"], children: [Node(role: "AXGroup", children: [card])])]),
            Node(role: "AXGroup", classes: ["ui-9f619", "ui-uve7l6", "ui-cnij5n", "ui-negsyr"], children: [
                Node(role: "AXStaticText", label: chinese ? "这将编辑工作区外的文件。" : "This edits a file outside your workspace."),
                Node(role: "AXStaticText", label: " "),
                Node(role: "AXStaticText", label: chinese ? "您可以在" : "You can change this behavior in "),
                Node(role: "AXButton", classes: settingsClasses, label: chinese ? "设置" : "Settings"),
                Node(role: "AXStaticText", label: chinese ? "中更改此行为。" : ".")
            ])
        ])
    }

    static func probeNamed(to url: URL) throws {
        let node = namedFixture()
        let native = CurrentCompatibilityTests.raw("native_file", snapshot: node)
        let result = native.scanner().scan()
        let report: [String: Any] = ["fixture": "observed 17-node hierarchy with safe substituted path and renderer-derived equal card/header label",
            "cursor_version": native.version, "state": result.state, "candidates": result.candidates.count,
            "truncated": result.truncated, "shape": ScanEvidence.cardShape(node),
            "diagnostics": result.cardDiagnostics, "real_native_buttons_clicked": false]
        try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys, .prettyPrinted]).write(to: url)
        print("named file probe: \(result.state), candidates=\(result.candidates.count)")
    }

    static func namedTests() throws {
        for chinese in [false, true] {
            let good = namedFixture(chinese: chinese)
            let original = CurrentCompatibilityTests.raw("native_file", chinese: chinese, snapshot: good)
            let scan = original.scanner().scan()
            guard let candidate = scan.candidates.first, scan.candidates.count == 1 else { Tests.check(false, "named file production scan must match"); return }
            Tests.check(good.boundedFlatten()!.count == 17 && candidate.allow == original.run && candidate.deny == original.skip, "17-node named file preserves exact Run and Skip; neither header nor Settings is targeted")
            Tests.check(candidate.match.kind == .fileEdit && !scan.truncated, "named card is a complete file approval")
            let info = scan.cardDiagnostics.first?["native_file_structure"] as? [String: Any]
            Tests.check(info?["card_label_equals_header"] as? Bool == true, "successful scan exposes only exact-match boolean")
            for label in ["Edit /different.txt", "Write " + path, "Edit " + path + " ", "Edit " + path + " Do not approve"] {
                let changed = NativeSummaryTests.map(good) { if NativeSummaryProfile.cardClasses.isSubset(of: Set($0.classes)) { $0.label = label } }
                let bad = CurrentCompatibilityTests.raw("native_file", snapshot: changed)
                Tests.check(bad.scanner().scan().candidates.isEmpty, "different card label never bypasses full target validation")
            }
            for place in ["root", "shell", "wrapper"] {
                var node = good
                let text = (chinese ? "编辑 " : "Edit ") + path
                if place == "root" { node.label = text }
                if place == "shell" { node.children[0].children[0].label = text }
                if place == "wrapper" { node.children[0].label = text }
                let bad = CurrentCompatibilityTests.raw("native_file", snapshot: node)
                Tests.check(bad.scanner().scan().candidates.isEmpty, "only the known unique card label is accepted, not \(place)")
            }
            for version: String? in [nil, "3.32.25", "3.34.22", "3.34.24"] {
                Tests.check(match(good, version: version) == nil, "named card exception is exact-version pinned")
            }
            for fault in ["disabled_card", "extra_button", "extra_warning", "duplicate_card", "outside_header", "outside_settings"] {
                var node = good
                if fault == "disabled_card" { node.children[0].children[0].children[0].children[0].enabled = false }
                if fault == "extra_button" { node.children[0].children[0].children[0].children[0].children.append(Node(role: "AXButton", label: "Always Run")) }
                if fault == "extra_warning" { node.children[1].children.append(Node(role: "AXStaticText", label: " Do not approve")) }
                if fault == "duplicate_card" { node.children.append(good.children[0].children[0].children[0].children[0]) }
                if fault == "outside_header" { let header = node.children[0].children[0].children[0].children[0].children.removeFirst(); node.children.insert(header, at: 0) }
                if fault == "outside_settings" { let settings = node.children[1].children.remove(at: 3); node.children.append(settings) }
                let bad = CurrentCompatibilityTests.raw("native_file", snapshot: node)
                Tests.check(bad.scanner().scan().candidates.isEmpty, "named card rejects \(fault)")
            }
            let stable = CurrentCompatibilityTests.raw("native_file", snapshot: good)
            let before = stable.scanner().scan().candidates[0]
            let card = stable.values.first { _, fields in
                let classes = fields["AXDOMClassList"] as? [String] ?? []
                return NativeSummaryProfile.cardClasses.isSubset(of: Set(classes))
            }!.key
            stable.value(card, kAXTitleAttribute, "" as CFString)
            let after = stable.scanner().scan()
            Tests.check(after.candidates.count == 1 && after.candidates[0].match.fingerprint != before.match.fingerprint, "removing a redundant native label still changes original fingerprint")
            var presses = 0
            let result = NativeDecisionGate.perform(.allow, original: before, scan: after, access: AXAccess(source: stable.source), elapsed: 1, active: true, press: { _ in presses += 1; return .success })
            Tests.check(result == nil && presses == 0, "projection never permits an old decision after original label changes")
        }
        let composed = NativeSummaryTests.map(namedFixture()) { $0.label = $0.label.replacingOccurrences(of: path, with: "/example/caf\u{00e9}.txt") }
        let decomposed = NativeSummaryTests.map(composed) { if NativeSummaryProfile.cardClasses.isSubset(of: Set($0.classes)) { $0.label = "Edit /example/cafe\u{0301}.txt" } }
        Tests.check(match(composed, version: "3.34.23") != nil && match(decomposed, version: "3.34.23") == nil, "canonically equivalent but byte-distinct labels cannot be silently merged")
        let serialized = String(decoding: try JSONSerialization.data(withJSONObject: NativeFileProfile.diagnostics(namedFixture())), as: UTF8.self)
        Tests.check(!serialized.contains(path) && !serialized.contains("Edit "), "file diagnostics never persist title or path")
    }

    static func run() throws {
        try namedTests()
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
