import Foundation
import CryptoKit

enum NativeSummaryProfile {
    static let version = "3.32.25"
    static let shellClasses: Set<String> = ["ui-11gwrf7", "ui-1n2onr6"]
    static let cardClasses: Set<String> = ["ui-1n2onr6", "ui-9f619", "ui-m93sqd", "ui-5d1s6d", "ui-1qjc9v5"]
    static let clickableHeader = "ui-tool-call-line--clickable"

    static func isRoot(_ classes: [String]) -> Bool {
        ShellRowProfile.riskStackClasses.isSubset(of: Set(classes)) || shellClasses.isSubset(of: Set(classes))
    }

    /// Leaf texts in order, or nil when the subtree contains anything that cannot be shown verbatim.
    static func textParts(_ root: Node) -> [String]? {
        guard let nodes = root.boundedFlatten(maxNodes: 160, maxDepth: 25),
              nodes.allSatisfy({ ["AXGroup", "AXStaticText", "AXImage"].contains($0.role) }) else { return nil }
        func collect(_ node: Node) -> [String]? {
            if node.children.isEmpty {
                if node.role == "AXGroup" { return node.label.isEmpty ? [] : nil }
                if node.role == "AXImage" { return node.label.isEmpty ? [] : nil }
                return node.label.isEmpty ? [] : [node.label]
            }
            guard node.role != "AXImage" else { return nil }
            var parts: [String] = []
            for child in node.children {
                guard let value = collect(child) else { return nil }
                parts += value
            }
            guard node.label.isEmpty || node.label == parts.joined() || node.label == parts.joined(separator: "\n") else { return nil }
            return parts
        }
        return collect(root)
    }

    static func text(_ root: Node) -> String? {
        guard let parts = textParts(root) else { return nil }
        let value = parts.joined(separator: "\n")
        return value.utf8.count <= 8192 ? value : nil
    }

    /// Cursor 3.34.23+/Agents window: a pending tool line whose detail is deferred is rendered role=button and opens a
    /// read-only detail dialog. It is accepted only as the card header and is never an approve/reject target.
    static func isClickableHeaderButton(_ node: Node) -> Bool {
        node.role == "AXButton" && node.classes.contains(MCPApprovalProfile.line) &&
            node.classes.contains(clickableHeader) && !node.classes.contains("ui-button")
    }

    private static func collapsed(_ value: String) -> String {
        value.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// Accessible names Chromium may derive from the header parts (`${action} ${details}` for named cards).
    private static func acceptedNames(_ parts: [String]) -> Set<String> {
        Set([parts.joined(), parts.joined(separator: " "), parts.joined(separator: "\n")].map(collapsed)).subtracting([""])
    }

    private static func replacing(_ root: Node, at target: Int, _ edit: (inout Node) -> Void) -> Node {
        var cursor = 0
        func visit(_ node: Node) -> Node {
            let index = cursor
            cursor += 1
            var copy = node
            copy.children = node.children.map(visit)
            if index == target { edit(&copy) }
            return copy
        }
        return visit(root)
    }

    static func match(_ root: Node, cursorVersion: String?, permitsFileProjection: Bool = false) -> ApprovalMatch? {
        evaluate(root, cursorVersion: cursorVersion, permitsFileProjection: permitsFileProjection).match
    }

    static func evaluate(_ root: Node, cursorVersion: String?, permitsFileProjection: Bool = false) -> (match: ApprovalMatch?, failure: String) {
        guard permitsFileProjection || !NativeFileProfile.hasFileSignals(root) else { return (nil, "file_signals") }
        guard CursorCompatibility.nativeCard(cursorVersion) else { return (nil, "version") }
        guard root.role == "AXGroup", root.enabled, isRoot(root.classes),
              let items = FlattenedMCPProfile.layout(root), items.count <= 160 else { return (nil, "root_or_size") }
        let current = CursorCompatibility.currentEnvelope(cursorVersion)
        let nodes = items.map(\.node)
        guard nodes.allSatisfy({ ["AXGroup", "AXStaticText", "AXButton", "AXImage"].contains($0.role) }) else { return (nil, "unsupported_role") }
        guard !nodes.contains(where: { FileApprovalProfile.isRow($0.classes) ||
                  $0.classes.contains(MCPApprovalProfile.code) || $0.classes.contains(FileApprovalProfile.settingsClass) ||
                  $0.classes.contains(where: { $0.hasPrefix("ui-shell-tool-call") }) }) else { return (nil, "foreign_region") }
        let shells = nodes.indices.filter { shellClasses.isSubset(of: Set(nodes[$0].classes)) }
        let stacks = nodes.indices.filter { ShellRowProfile.riskStackClasses.isSubset(of: Set(nodes[$0].classes)) }
        let headers = nodes.indices.filter { nodes[$0].classes.contains(MCPApprovalProfile.line) }
        let headerButtons = current ? nodes.indices.filter { isClickableHeaderButton(nodes[$0]) } : []
        let buttons = nodes.indices.filter { nodes[$0].role == "AXButton" && !headerButtons.contains($0) }
        let risks = nodes.indices.filter { ShellRowProfile.riskClasses.isSubset(of: Set(nodes[$0].classes)) }
        let cards = nodes.indices.filter { cardClasses.isSubset(of: Set(nodes[$0].classes)) }
        guard stacks == [0] else { return (nil, "risk_stack_boundary") }
        guard shells.count == 1 else { return (nil, "approval_shell_count") }
        guard headers.count == 1 else { return (nil, "header_count") }
        guard headerButtons.count <= 1, headerButtons.allSatisfy({ $0 == headers[0] }) else { return (nil, "header_button") }
        guard buttons.count == 2 else { return (nil, "button_count") }
        guard cards.count == 1 else { return (nil, "card_body_count") }
        let approveLabels: Set<String> = current ? ["Run", "Allow"] : ["Run"]
        let runs = buttons.filter { nodes[$0].classes.contains("ui-button") && approveLabels.contains(ApprovalPolicy.buttonLabel(nodes[$0].label)) }
        let skips = buttons.filter { nodes[$0].classes.contains("ui-button") && ApprovalPolicy.buttonLabel(nodes[$0].label) == "Skip" }
        guard runs.count == 1, skips.count == 1 else { return (nil, "run_skip_pair") }
        let run = runs[0], skip = skips[0], header = headers[0], shell = shells[0], card = cards[0]
        let headerIsButton = headerButtons.contains(header)
        guard FlattenedMCPProfile.header(nodes[header]) == nil,
              !nodes.contains(where: { $0.classes.contains(MCPApprovalProfile.strong) }) else { return (nil, "mcp_identity_header") }
        guard nodes[run].enabled, nodes[skip].enabled, nodes[run].children.isEmpty, nodes[skip].children.isEmpty else { return (nil, "run_skip_state") }
        guard nodes[header].enabled else { return (nil, "header_disabled") }
        guard headerIsButton || (nodes[header].role == "AXGroup" && !nodes[header].classes.contains(clickableHeader)) else { return (nil, "header_clickable") }
        guard items[shell].descendants.contains(header), items[shell].descendants.contains(run), items[shell].descendants.contains(skip),
              items[header].descendants.upperBound <= min(run, skip) else { return (nil, "region_order") }
        let parts: [String]
        if headerIsButton {
            if nodes[header].children.isEmpty {
                let label = nodes[header].label
                guard !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return (nil, "header_text") }
                parts = [label]
            } else {
                var asGroup = nodes[header]
                asGroup.role = "AXGroup"
                let label = asGroup.label
                asGroup.label = ""
                guard let inner = textParts(asGroup) else { return (nil, "header_text") }
                guard label.isEmpty || acceptedNames(inner).contains(collapsed(label)) else { return (nil, "header_label") }
                parts = inner
            }
        } else {
            guard let inner = textParts(nodes[header]) else { return (nil, "header_text") }
            parts = inner
        }
        let summary = parts.joined(separator: "\n")
        guard summary.utf8.count <= 8192, !summary.contains("\0"),
              !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return (nil, "header_text") }
        func parent(_ index: Int) -> Int? {
            nodes.indices.prefix(index).reversed().first { items[$0].descendants.contains(index) }
        }
        if current {
            let projected = headerIsButton ? replacing(root, at: header) { $0.role = "AXGroup" } : root
            guard let boundary = CurrentApprovalProfile.envelope(projected, approveLabels: approveLabels), boundary.run == run, boundary.skip == skip,
                  boundary.card == card, items[boundary.card].descendants.contains(header) else { return (nil, "envelope") }
        } else {
            guard let owner = parent(run), parent(skip) == owner, nodes[owner].role == "AXGroup", owner == card,
                  items[card].descendants.contains(header), items[shell].descendants.contains(card) else { return (nil, "card_parent") }
        }
        guard risks.count == 1, let risk = risks.first, risk > max(run, skip),
              !items[shell].descendants.contains(risk),
              let reason = text(nodes[risk]), !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return (nil, "risk_text") }
        let names = acceptedNames(parts)
        let excluded = [items[header].descendants, run..<(run + 1), skip..<(skip + 1), items[risk].descendants]
        for index in nodes.indices where !excluded.contains(where: { $0.contains(index) }) {
            guard nodes[index].role == "AXGroup" else { return (nil, "unexpected_node") }
            if nodes[index].label.isEmpty { continue }
            guard current, index == card, names.contains(collapsed(nodes[index].label)) else { return (nil, "container_label") }
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let bytes = try? encoder.encode(root), bytes.count <= 256 * 1024 else { return (nil, "fingerprint_limit") }
        let fingerprint = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        let content = "重要：原生界面仅展示动作摘要，未展示完整工具参数、页面目标或后端请求 ID。桥接不推断这些信息，也不判断操作安全；无法核对时请拒绝或返回 Cursor。\n原生动作摘要（原文片段分行保留）：\n\(summary)\n原生风险说明：\n\(reason)\n只作用于当前这张原生卡的 Run/Skip，不授权后续动作；相同摘要也不能继承旧批准。"
        return (ApprovalMatch(approveIndex: run, rejectIndex: skip, approveLabel: nodes[run].label,
            rejectLabel: nodes[skip].label, content: content, fingerprint: fingerprint, kind: .nativeSummary), "none")
    }
}
