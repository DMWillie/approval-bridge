import Foundation
import CryptoKit

/// Only the observed outside-workspace file gate. Never infer approval from generic Run text.
enum FileApprovalProfile {
    static let row = "composer-react-virtual-plane-row"
    static let transcriptRow = "virtualized-composer-messages-row"
    static let line = "ui-tool-call-line"
    static let actionClass = "ui-tool-call-line-action"
    static let pathClass = "ui-tool-call-line-details"
    static let settingsClass = "composer-approval-guard-setting-link"
    static let editReason = "This edits a file outside your workspace."
    static let createReason = "This creates a file outside your workspace."

    static func isRow(_ classes: [String]) -> Bool {
        classes.contains(row) && classes.contains(transcriptRow)
    }

    static func diagnostics(_ root: Node, cursorVersion: String? = nil) -> [String: Int] {
        guard let nodes = root.boundedFlatten(maxNodes: 450, maxDepth: 30) else { return ["complete_snapshot": 0] }
        return ["complete_snapshot": 1,
            "tool_lines": nodes.filter { $0.classes.contains(line) }.count,
            "action_fields": nodes.filter { $0.classes.contains(actionClass) }.count,
            "path_fields": nodes.filter { $0.classes.contains(pathClass) }.count,
            "settings_markers": nodes.filter { $0.classes.contains(settingsClass) }.count,
            "outside_warnings": nodes.filter { $0.role == "AXStaticText" && ApprovalText.containsFileWarning($0.label) }.count,
            "buttons": nodes.filter { $0.role == "AXButton" }.count]
            .merging(CompactFileHeader.diagnostics(nodes, cursorVersion: cursorVersion)) { previous, _ in previous }
    }

    private static func staticText(_ node: Node) -> String? {
        guard let nodes = node.boundedFlatten(maxNodes: 256, maxDepth: 24) else { return nil }
        let values = nodes.filter { $0.role == "AXStaticText" }.map(\.label)
        let joined = values.joined()
        guard !joined.isEmpty, joined.count <= 8192 else { return nil }
        return joined
    }

    static func match(_ root: Node, cursorVersion: String? = nil) -> ApprovalMatch? {
        guard root.role == "AXGroup", root.enabled, isRow(root.classes),
              let nodes = root.boundedFlatten(maxNodes: 450, maxDepth: 30),
              !nodes.dropFirst().contains(where: { isRow($0.classes) }),
              !nodes.contains(where: { $0.role == "AXTextArea" || $0.classes.contains(where: { $0.hasPrefix("ui-shell-tool-call") }) }) else { return nil }
        let lines = nodes.filter { $0.classes.contains(line) }
        let action: String
        let path: String
        var headerIndex: Int?
        if lines.isEmpty {
            guard let target = CompactFileHeader.parse(nodes, cursorVersion: cursorVersion) else { return nil }
            action = target.action
            path = target.path
            headerIndex = target.headerIndex
        } else {
            guard lines.count == 1, let lineNodes = lines[0].boundedFlatten(maxNodes: 256, maxDepth: 24) else { return nil }
            let actions = lineNodes.filter { $0.classes.contains(actionClass) }
            let paths = lineNodes.filter { $0.classes.contains(pathClass) }
            guard actions.count == 1, paths.count == 1,
                  nodes.filter({ $0.classes.contains(actionClass) }).count == 1,
                  nodes.filter({ $0.classes.contains(pathClass) }).count == 1,
                  let lineAction = staticText(actions[0]), let linePath = staticText(paths[0]),
                  validAbsolutePath(linePath) else { return nil }
            action = lineAction
            path = linePath
        }
        guard let kind = ApprovalText.fileKind(action) else { return nil }
        let warnings = nodes.filter { node in
            node.role == "AXStaticText" && ApprovalText.containsFileWarning(node.label)
        }
        guard warnings.count == 1, ApprovalText.warning(warnings[0].label, kind: kind, complete: false) else { return nil }
        let reason = warnings[0].label
        let settings = nodes.indices.filter { nodes[$0].classes.contains(settingsClass) }
        let allow = nodes.indices.filter {
            nodes[$0].role == "AXButton" && nodes[$0].classes.contains("ui-button") &&
            ApprovalPolicy.buttonLabel(nodes[$0].label) == "Run"
        }
        let deny = nodes.indices.filter {
            nodes[$0].role == "AXButton" && nodes[$0].classes.contains("ui-button") && ApprovalPolicy.buttonLabel(nodes[$0].label) == "Skip"
        }
        guard settings.count == 1, allow.count == 1, deny.count == 1,
              nodes[settings[0]].role == "AXButton", ApprovalPolicy.buttonLabel(nodes[settings[0]].label) == "Settings",
              nodes[settings[0]].enabled, nodes[allow[0]].enabled, nodes[deny[0]].enabled,
              Set([settings[0], allow[0], deny[0]]).count == 3,
              nodes.filter({ $0.role == "AXButton" }).count == (headerIndex == nil ? 3 : 4),
              !nodes.contains(where: { $0.role == "AXLink" }) else { return nil }
        if let headerIndex, [settings[0], allow[0], deny[0]].contains(headerIndex) { return nil }
        guard let layout = FlattenedMCPProfile.layout(root), layout.count == nodes.count,
              let titleIndex = headerIndex ?? nodes.firstIndex(where: { $0.classes.contains(line) }),
              let warningIndex = nodes.firstIndex(where: { $0.role == "AXStaticText" && $0.label == reason }) else { return nil }
        let accounted = [titleIndex, settings[0], allow[0], deny[0], warningIndex].map { layout[$0].descendants }
        for index in nodes.indices where !accounted.contains(where: { $0.contains(index) }) {
            guard nodes[index].role == "AXGroup", nodes[index].label.isEmpty else { return nil }
        }
        guard nodes[warningIndex].children.isEmpty else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let bytes = try? encoder.encode(root), bytes.count <= 256 * 1024 else { return nil }
        let hash = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        let content = "操作：\(action)\n文件：\(path)\n原生安全提示：\(reason)\n批准的是 Cursor 当前显示的这次文件请求，不是终端命令。修改详情未在此卡片公开，请先在 Cursor 核对。"
        return ApprovalMatch(approveIndex: allow[0], rejectIndex: deny[0],
            approveLabel: nodes[allow[0]].label, rejectLabel: nodes[deny[0]].label,
            content: content, fingerprint: hash, kind: kind)
    }

    static func validAbsolutePath(_ path: String) -> Bool {
        guard path == path.trimmingCharacters(in: .whitespacesAndNewlines),
              path.hasPrefix("/"), !path.hasPrefix("//"), path.count > 1, path.count <= 8192,
              !path.hasSuffix("/"), !path.contains("…"), !path.contains("..."),
              !path.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }),
              !path.contains("\\") else { return false }
        return !path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." })
    }
}
