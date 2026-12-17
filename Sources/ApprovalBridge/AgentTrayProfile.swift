import Foundation
import CryptoKit

/// Cursor 3.34.23 Agents window (molten renderer): a pending tool approval rendered by `cF` inside the
/// composer `ui-tray`. Source: molten/dist/renderer/assets/startup-packages-*.js
/// (`cF` -> TranscriptCard Root/Content/Footer, Skip text button then Run primary button, optional Always Run,
/// approval reason rendered by `$N` around the card). Chromium prunes the layout-only wrappers, so only roles
/// and order are relied upon, never exact nesting.
/// Every visible text inside the tray is forwarded verbatim and in order; only the exact native Run/Skip pair can
/// ever be pressed. Anything else (Always Run, links, inputs, labelled images, mismatched container names) fails closed.
enum AgentTrayProfile {
    static let trayClass = "ui-tray"

    static func isRoot(_ classes: [String]) -> Bool { classes.contains(trayClass) }

    private static func collapsed(_ value: String) -> String {
        value.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    static func evaluate(_ root: Node, cursorVersion: String?) -> (match: ApprovalMatch?, failure: String) {
        guard CursorCompatibility.currentEnvelope(cursorVersion) else { return (nil, "version") }
        guard root.role == "AXGroup", root.enabled, isRoot(root.classes) else { return (nil, "root") }
        guard let items = FlattenedMCPProfile.layout(root, maxNodes: 600) else { return (nil, "node_limit") }
        let nodes = items.map(\.node), ranges = items.map(\.descendants)
        guard !nodes.dropFirst().contains(where: { isRoot($0.classes) }) else { return (nil, "nested_tray") }
        guard nodes.allSatisfy({ ["AXGroup", "AXStaticText", "AXImage", "AXButton", "AXScrollArea"].contains($0.role) }) else {
            return (nil, "unsupported_role")
        }
        guard !nodes.contains(where: { FileApprovalProfile.isRow($0.classes) || $0.classes.contains(MCPApprovalProfile.code) ||
            $0.classes.contains(where: { $0.hasPrefix("ui-shell-tool-call") }) || $0.classes.contains(FileApprovalProfile.settingsClass) }) else {
            return (nil, "foreign_region")
        }
        let buttons = nodes.indices.filter { nodes[$0].role == "AXButton" }
        let runs = buttons.filter { nodes[$0].classes.contains("ui-button") && ApprovalPolicy.visibleButtonLabel(nodes[$0].label) == "Run" }
        let skips = buttons.filter { nodes[$0].classes.contains("ui-button") && ApprovalPolicy.visibleButtonLabel(nodes[$0].label) == "Skip" }
        guard runs.count == 1, skips.count == 1, buttons.count == 2 else { return (nil, "button_set") }
        let run = runs[0], skip = skips[0]
        guard skip < run else { return (nil, "button_order") }
        guard nodes[run].enabled, nodes[skip].enabled else { return (nil, "button_disabled") }
        guard nodes[run].children.isEmpty, nodes[skip].children.isEmpty else { return (nil, "button_children") }
        guard !nodes.contains(where: { $0.role == "AXImage" && !$0.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            return (nil, "labelled_image")
        }
        guard !nodes.contains(where: { ["AXStaticText", "AXImage"].contains($0.role) && CurrentApprovalProfile.pressable($0) }) else {
            return (nil, "pressable_text")
        }
        let texts = nodes.indices.filter { nodes[$0].role == "AXStaticText" }
        guard texts.allSatisfy({ nodes[$0].children.isEmpty }) else { return (nil, "text_children") }
        let visible = texts.map { nodes[$0].label }.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !visible.isEmpty else { return (nil, "no_text") }
        for index in nodes.indices where ["AXGroup", "AXScrollArea"].contains(nodes[index].role) && !nodes[index].label.isEmpty {
            let inner = ranges[index].filter { nodes[$0].role == "AXStaticText" }.map { nodes[$0].label }
            let accepted = Set([inner.joined(), inner.joined(separator: " "), inner.joined(separator: "\n")].map(collapsed)).subtracting([""])
            guard accepted.contains(collapsed(nodes[index].label)) else { return (nil, "container_label") }
        }
        let body = visible.joined(separator: "\n")
        guard body.utf8.count <= 12000, !body.contains("\0") else { return (nil, "text_limit") }
        let content = "Cursor Agents 窗口原生审批 · 仅本次\n重要：原生界面只展示动作摘要，不展示完整工具参数；桥接不推断这些信息，也不判断操作安全；无法核对时请拒绝或回到 Cursor。\n审批托盘内全部可见文字（原文，按界面顺序）：\n\(body)\n只作用于当前这张原生卡的 Run/Skip，不授权后续动作，也不会点 Always Run。"
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let bytes = try? encoder.encode(root), bytes.count <= 256 * 1024 else { return (nil, "fingerprint_limit") }
        let fingerprint = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        return (ApprovalMatch(approveIndex: run, rejectIndex: skip, approveLabel: nodes[run].label, rejectLabel: nodes[skip].label,
                              content: content, fingerprint: fingerprint, kind: .nativeSummary), "none")
    }

    /// Unicode scalars of short button labels only. Button captions are UI chrome; long labels are reduced to a length.
    static func scalars(_ label: String) -> [String]? {
        let values = Array(label.unicodeScalars)
        guard values.count <= 16 else { return nil }
        return values.map { String(format: "U+%04X", $0.value) }
    }

    static func diagnostics(_ root: Node) -> [String: Any] {
        guard let nodes = root.boundedFlatten(maxNodes: 600, maxDepth: 35) else { return ["complete_snapshot": false] }
        var roles: [String: Int] = [:]
        for node in nodes {
            let role = ["AXGroup", "AXStaticText", "AXImage", "AXButton", "AXScrollArea", "AXLink", "AXPopUpButton", "AXTextArea", "AXTextField", "AXCheckBox"].contains(node.role) ? node.role : "other"
            roles[role, default: 0] += 1
        }
        let buttons: [[String: Any]] = nodes.filter { ["AXButton", "AXPopUpButton", "AXLink"].contains($0.role) }.prefix(12).map { node in
            var entry: [String: Any] = ["role": node.role, "enabled": node.enabled, "children": node.children.count,
                "ui_button": node.classes.contains("ui-button"), "label_kind": ScanEvidence.kind(node.label),
                "visible_label_kind": ScanEvidence.kind(ApprovalPolicy.visibleButtonLabel(node.label)),
                "label_length": node.label.unicodeScalars.count, "pressable": CurrentApprovalProfile.pressable(node)]
            if let scalars = scalars(node.label) { entry["label_scalars"] = scalars }
            return entry
        }
        return ["complete_snapshot": true, "nodes": nodes.count, "roles": roles, "buttons": buttons,
                "nonempty_texts": nodes.filter { $0.role == "AXStaticText" && !$0.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count,
                "labelled_containers": nodes.filter { ["AXGroup", "AXScrollArea"].contains($0.role) && !$0.label.isEmpty }.count,
                "nested_trays": nodes.dropFirst().filter { isRoot($0.classes) }.count]
    }
}
