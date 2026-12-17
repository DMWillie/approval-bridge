import Foundation
import CryptoKit

enum NativeSummaryProfile {
    static let version = "3.32.25"
    static let shellClasses: Set<String> = ["ui-11gwrf7", "ui-1n2onr6"]
    static let cardClasses: Set<String> = ["ui-1n2onr6", "ui-9f619", "ui-m93sqd", "ui-5d1s6d", "ui-1qjc9v5"]

    static func isRoot(_ classes: [String]) -> Bool {
        ShellRowProfile.riskStackClasses.isSubset(of: Set(classes)) || shellClasses.isSubset(of: Set(classes))
    }

    static func text(_ root: Node) -> String? {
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
        guard let parts = collect(root) else { return nil }
        let value = parts.joined(separator: "\n")
        return value.utf8.count <= 8192 ? value : nil
    }

    static func match(_ root: Node, cursorVersion: String?, permitsFileProjection: Bool = false) -> ApprovalMatch? {
        guard permitsFileProjection || !NativeFileProfile.hasFileSignals(root) else { return nil }
        guard CursorCompatibility.nativeCard(cursorVersion), root.role == "AXGroup", root.enabled, isRoot(root.classes),
              let items = FlattenedMCPProfile.layout(root), items.count <= 160 else { return nil }
        let nodes = items.map(\.node)
        guard nodes.allSatisfy({ ["AXGroup", "AXStaticText", "AXButton", "AXImage"].contains($0.role) }),
              !nodes.contains(where: { FileApprovalProfile.isRow($0.classes) ||
                  $0.classes.contains(MCPApprovalProfile.code) || $0.classes.contains(FileApprovalProfile.settingsClass) ||
                  $0.classes.contains(where: { $0.hasPrefix("ui-shell-tool-call") }) }) else { return nil }
        let shells = nodes.indices.filter { shellClasses.isSubset(of: Set(nodes[$0].classes)) }
        let stacks = nodes.indices.filter { ShellRowProfile.riskStackClasses.isSubset(of: Set(nodes[$0].classes)) }
        let headers = nodes.indices.filter { nodes[$0].classes.contains(MCPApprovalProfile.line) }
        let buttons = nodes.indices.filter { nodes[$0].role == "AXButton" }
        let risks = nodes.indices.filter { ShellRowProfile.riskClasses.isSubset(of: Set(nodes[$0].classes)) }
        guard shells.count == 1, headers.count == 1, buttons.count == 2, stacks == [0],
              nodes.filter({ cardClasses.isSubset(of: Set($0.classes)) }).count == 1 else { return nil }
        let runs = buttons.filter { nodes[$0].classes.contains("ui-button") && ApprovalPolicy.buttonLabel(nodes[$0].label) == "Run" }
        let skips = buttons.filter { nodes[$0].classes.contains("ui-button") && ApprovalPolicy.buttonLabel(nodes[$0].label) == "Skip" }
        guard runs.count == 1, skips.count == 1 else { return nil }
        let run = runs[0], skip = skips[0], header = headers[0], shell = shells[0]
        guard FlattenedMCPProfile.header(nodes[header]) == nil,
              !nodes.contains(where: { $0.classes.contains(MCPApprovalProfile.strong) }) else { return nil }
        guard nodes[run].enabled, nodes[skip].enabled, nodes[run].children.isEmpty, nodes[skip].children.isEmpty,
              nodes[header].role == "AXGroup", !nodes[header].classes.contains("ui-tool-call-line--clickable"),
              items[shell].descendants.contains(header), items[shell].descendants.contains(run), items[shell].descendants.contains(skip),
              items[header].descendants.upperBound <= min(run, skip),
              let summary = text(nodes[header]), !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        func parent(_ index: Int) -> Int? {
            nodes.indices.prefix(index).reversed().first { items[$0].descendants.contains(index) }
        }
        if CursorCompatibility.currentEnvelope(cursorVersion) {
            guard let boundary = CurrentApprovalProfile.envelope(root), boundary.run == run, boundary.skip == skip,
                  items[boundary.card].descendants.contains(header) else { return nil }
        } else {
            guard let card = parent(run), parent(skip) == card, nodes[card].role == "AXGroup",
                  cardClasses.isSubset(of: Set(nodes[card].classes)), items[card].descendants.contains(header),
                  items[shell].descendants.contains(card) else { return nil }
        }
        guard risks.count == 1, let risk = risks.first, risk > max(run, skip),
              !items[shell].descendants.contains(risk),
              let reason = text(nodes[risk]), !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let excluded = [items[header].descendants, run..<(run + 1), skip..<(skip + 1), items[risk].descendants]
        for index in nodes.indices where !excluded.contains(where: { $0.contains(index) }) {
            guard nodes[index].role == "AXGroup", nodes[index].label.isEmpty else { return nil }
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let bytes = try? encoder.encode(root), bytes.count <= 256 * 1024 else { return nil }
        let fingerprint = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        let content = "重要：原生界面仅展示动作摘要，未展示完整工具参数、页面目标或后端请求 ID。桥接不推断这些信息，也不判断操作安全；无法核对时请拒绝或返回 Cursor。\n原生动作摘要（原文片段分行保留）：\n\(summary)\n原生风险说明：\n\(reason)\n只作用于当前这张原生卡的 Run/Skip，不授权后续动作；相同摘要也不能继承旧批准。"
        return ApprovalMatch(approveIndex: run, rejectIndex: skip, approveLabel: nodes[run].label,
            rejectLabel: nodes[skip].label, content: content, fingerprint: fingerprint, kind: .nativeSummary)
    }
}
