import Foundation
import ApplicationServices

enum LocalizedApprovalTests {
    static let families = ["terminal", "file", "compact_file", "shell_row", "mcp", "flattened_mcp", "native_summary", "native_file"]
    static let editReason = "这将编辑工作区外的文件。"
    static let createReason = "这将在工作区外创建文件。"
    static let suffix = " 您可以在设置中更改此行为。"

    static func translate(_ text: String) -> String {
        switch text {
        case "Run": return "运行"
        case "Run ⏎": return "运行 ⏎"
        case "Skip": return "跳过"
        case "Settings": return "设置"
        case "Edit": return "编辑"
        case "Edit ": return "编辑 "
        case "Write": return "写入"
        case "Write ": return "写入 "
        case "Running": return "运行中"
        case "Running ": return "运行中 "
        case "approval_probe in approval-probe": return "approval-probe 中的 approval_probe"
        case "This edits a file outside your workspace.": return editReason
        case "This creates a file outside your workspace.": return createReason
        case " You can change this behavior in ": return " 您可以在"
        case ".": return "中更改此行为。"
        case "smartMode": return "此操作需要逐次确认。"
        case "Clicked ": return "点击 "
        case "Explicit confirmation is required for this isolated test.": return "隔离测试需要明确确认。"
        case "This harmless test requests explicit confirmation.": return "无副作用测试要求明确确认。"
        default:
            if text.hasPrefix("Edit /") { return "编辑 " + String(text.dropFirst(5)) }
            return text
        }
    }

    static func fixture(_ family: String) -> (Node, String) {
        let original: Node
        let version: String
        switch family {
        case "terminal":
            original = Node(role: "AXGroup", classes: ["ui-shell-tool-call", "ui-shell-tool-call--pending"], children: [
                Node(role: "AXStaticText", label: "printf RAW_AX_SAFE_TEST"),
                Node(role: "AXButton", classes: ["ui-shell-tool-call__skip-btn"], label: "Skip"),
                Node(role: "AXButton", classes: ["ui-shell-tool-call__run-btn"], label: "Run")
            ]); version = "3.32.10"
        case "file": original = FileApprovalTests.fixture(path: "/example/test.txt"); version = "3.32.10"
        case "compact_file": original = CompactFileTests.fixture(path: "/example/test.txt"); version = "3.32.10"
        case "shell_row": original = ShellRowTests.fixture(); version = "3.32.24"
        case "mcp": original = MCPProfileTests.fixture(); version = "3.32.24"
        case "flattened_mcp": original = FlattenedMCPTests.fixture(); version = "3.32.24"
        case "native_summary": original = NativeSummaryTests.fixture(); version = "3.32.25"
        default: original = NativeFileTests.fixture(); version = "3.32.25"
        }
        var translated = NativeSummaryTests.map(original) { $0.label = translate($0.label) }
        if family == "mcp" {
            translated.children[0].children[1].children = [
                Node(role: "AXStaticText", label: "approval-probe 中的 "),
                Node(role: "AXStaticText", classes: ["ui-tool-call-line-detail-strong"], label: "approval_probe")
            ]
        }
        return (translated, version)
    }

    static func raw(_ family: String, snapshot: Node? = nil, seed: pid_t = -310000) -> RawAXFixture {
        let (node, version) = fixture(family)
        let result = RawAXFixture(identitySeed: seed)
        result.version = version
        func add(_ value: Node) -> AXUIElement {
            let element = result.element(value.role, classes: value.classes, title: value.label.isEmpty ? nil : value.label)
            result.value(element, kAXEnabledAttribute, value.enabled ? kCFBooleanTrue : kCFBooleanFalse)
            if value.role == "AXStaticText" { result.value(element, kAXValueAttribute, value.label as CFString) }
            if ["运行", "运行 ⏎"].contains(value.label), value.role == "AXButton" { result.run = element }
            if value.label == "跳过", value.role == "AXButton" { result.skip = element }
            if value.role == "AXLink" { result.actionValues[element] = [kAXPressAction, "AXShowMenu"] }
            if value.classes.contains("agent-transcript-mcp-tool-call__code") ||
                ["/example/test.txt", "'RAW_AX_SAFE_TEST\\n'", NativeSummaryTests.marker, "printf RAW_AX_SAFE_TEST"].contains(value.label) { result.text = element }
            result.children(element, value.children.map(add))
            return element
        }
        result.card = add(snapshot ?? node)
        result.children(result.window, [result.card])
        return result
    }

    static func run() throws {
        for (raw, expected) in [("运行", "Run"), ("执行 ↵", "Run"), ("跳过", "Skip"), ("允许一次 ⏎", "Allow once"), ("拒绝", "Deny"), ("设置", "Settings")] {
            Tests.check(ApprovalPolicy.buttonLabel(raw) == expected, "exact Chinese control maps to \(expected)")
        }
        for label in ["始终运行", "始终允许", "允许本会话", "全部允许", "运行全部", "不要运行", "运行 rm -rf", "运行（永久）"] {
            Tests.check(!ApprovalPolicy.approveLabels.contains(ApprovalPolicy.buttonLabel(label)), "permanent or extended Chinese grant is not one-shot")
        }
        for family in families {
            let (node, version) = fixture(family)
            let direct = ApprovalPolicy.match(node, cursorVersion: version)
            Tests.check(direct != nil, "Chinese profile matches \(family)")
            let native = raw(family)
            let scan = native.scanner().scan()
            guard scan.candidates.count == 1 else { Tests.check(false, "Chinese raw scan reaches \(family): \(scan.cardDiagnostics)"); return }
            let candidate = scan.candidates[0]
            Tests.check(!scan.truncated && ApprovalPolicy.reliableScan(state: scan.state, truncated: scan.truncated), "Chinese scan reaches relay \(family)")
            Tests.check(candidate.allow == native.run && candidate.deny == native.skip && candidate.match.approveLabel.hasPrefix("运行"), "Chinese labels preserve exact native identities \(family)")
            let message = IslandProtocol.request(id: UUID(), content: candidate.match.content, windowLabel: "隔离测试", rejectLabel: candidate.match.rejectLabel, kind: candidate.match.kind)
            Tests.check((message["preview"] as? String) == candidate.match.content, "Chinese original content preserved in transport \(family)")
            let persistent = raw(family)
            persistent.value(persistent.run, kAXTitleAttribute, "始终允许" as CFString)
            Tests.check(persistent.scanner().scan().candidates.isEmpty, "Chinese permanent grant blocked in raw \(family)")
        }
        for family in ["file", "compact_file", "native_file"] {
            let (node, version) = fixture(family)
            let chinesePath = NativeSummaryTests.map(node) { $0.label = $0.label.replacingOccurrences(of: "/example/test.txt", with: "/example/中文 目录/文件.txt") }
            Tests.check(ApprovalPolicy.match(chinesePath, cursorVersion: version)?.content.contains("/example/中文 目录/文件.txt") == true, "Chinese absolute file path remains exact \(family)")
        }
        for action in ["写入", "创建", "新建"] {
            let created = NativeSummaryTests.map(NativeFileTests.fixture(create: true)) {
                $0.label = translate($0.label)
                if $0.label == "写入 " { $0.label = action + " " }
            }
            Tests.check(ApprovalPolicy.match(created, cursorVersion: "3.32.25")?.kind == .fileCreate, "Chinese create action retains correct operation kind \(action)")
            let createdRaw = raw("native_file", snapshot: created)
            Tests.check(createdRaw.scanner().scan().candidates.first?.match.kind == .fileCreate, "Chinese create action reaches production scanner \(action)")
        }
        var compact = fixture("compact_file").0
        compact.children[0].label = "编辑/example/test.txt"
        compact.children[0].children.remove(at: 1)
        Tests.check(ApprovalPolicy.match(compact, cursorVersion: "3.32.10") != nil, "Chinese title permits omitted visual separator without changing the path")
        for family in ["mcp", "flattened_mcp"] {
            let (node, version) = fixture(family)
            let arguments = "{\"message\":\"中文内容，保持原文\"}"
            let chineseJSON = NativeSummaryTests.map(node) { if $0.classes.contains("agent-transcript-mcp-tool-call__code") { $0.label = arguments } }
            let matched = ApprovalPolicy.match(chineseJSON, cursorVersion: version)
            Tests.check(matched?.content.contains(arguments) == true && matched?.content.contains("原生显示工具：approval_probe") == true && matched?.content.contains("原生显示服务：approval-probe") == true, "Chinese MCP text does not swap tool/server or rewrite JSON \(family)")
        }
        for title in ["运行中 approval-probe 中的 approval_probe", "运行中approval-probe 中的 approval_probe", "正在运行 approval_probe in approval-probe"] {
            Tests.check(ApprovalText.mcpHeader(title)?.tool == "approval_probe", "known localized MCP header is unambiguous")
        }
        for title in ["运行中 server 中的 tool 中的 other", "已完成 server 中的 tool", "运行中 server 中的 tool：失败", "不运行 server 中的 tool"] {
            Tests.check(ApprovalText.mcpHeader(title) == nil, "unknown/error/ambiguous MCP header rejected")
        }
        for warning in ["不应编辑工作区外的文件。", editReason + " 不要批准。", createReason, "将删除工作区外的文件。", "这将编辑受保护的配置文件。"] {
            Tests.check(!ApprovalText.warning(warning, kind: .fileEdit, complete: false), "Chinese danger text is never interpreted by fuzzy keyword")
        }
        for family in ["file", "compact_file"] {
            let (node, version) = fixture(family)
            let extraWarning = NativeSummaryTests.map(node) {
                if $0.label == editReason { $0 = Node(role: "AXGroup", children: [Node(role: "AXStaticText", label: editReason), Node(role: "AXStaticText", label: " 不要批准。")]) }
            }
            Tests.check(ApprovalPolicy.match(extraWarning, cursorVersion: version) == nil, "split Chinese warning cannot omit a negative instruction \(family)")
            let extraRaw = raw(family, snapshot: extraWarning)
            Tests.check(extraRaw.scanner().scan().candidates.isEmpty, "raw Chinese warning fragments remain fail-closed \(family)")
        }
        for parts in [["编", "辑 /example/test.txt"], ["编辑相对路径"], ["写入…"], ["创建 /example/test.txt"]] {
            let node = NativeSummaryTests.map(NativeSummaryTests.fixture()) {
                if $0.classes.contains("ui-tool-call-line") { $0.children = parts.map { Node(role: "AXStaticText", label: $0) } }
            }
            Tests.check(ApprovalPolicy.match(node, cursorVersion: "3.32.25") == nil, "Chinese file intent cannot downgrade to a summary")
        }
        let duplicate = raw("native_file"), other = raw("native_file", seed: -330000)
        duplicate.values.merge(other.values) { original, _ in original }
        duplicate.actionValues.merge(other.actionValues) { original, _ in original }
        duplicate.children(duplicate.window, [duplicate.card, other.card])
        Tests.check(duplicate.scanner().scan().state == "ambiguous_multiple_approvals", "multiple Chinese cards are not batch-approved")
        let native = raw("native_file")
        let before = native.scanner().scan().candidates[0]
        native.value(native.run, kAXTitleAttribute, "Run ⏎" as CFString)
        let changed = native.scanner().scan()
        Tests.check(changed.candidates.count == 1 && !NativeDecisionGate.valid(original: before, scan: changed, access: AXAccess(source: native.source), elapsed: 1, active: true), "changing display language invalidates the original snapshot despite equivalent semantics")
        let mismatch = raw("native_file")
        mismatch.value(mismatch.run, kAXDescriptionAttribute, "跳过" as CFString)
        Tests.check(mismatch.scanner().scan().candidates.isEmpty, "Chinese allow/deny source conflict remains blocked")
        let same = raw("native_file")
        same.value(same.run, kAXDescriptionAttribute, "Run" as CFString)
        Tests.check(same.scanner().scan().candidates.count == 1, "mixed English/Chinese sources agree only on exact one-shot semantics")
    }
}
