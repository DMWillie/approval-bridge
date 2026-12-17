import Foundation
import CryptoKit

/// Known Cursor 3.32.24 generic MCP gate. No backend API invocation or safety classification.
enum MCPApprovalProfile {
    static let supportedVersion = "3.32.24"
    static let code = "agent-transcript-mcp-tool-call__code"
    static let line = "ui-tool-call-line"
    static let action = "ui-tool-call-line-action"
    static let details = "ui-tool-call-line-details"
    static let strong = "ui-tool-call-line-detail-strong"
    static let footer = "ui-transcript-card-footer"
    static let limit = 16384

    static func present(in root: Node) -> Bool {
        root.boundedFlatten(maxNodes: ApprovalPolicy.maximumCardNodes)?.contains { $0.classes.contains(code) } ?? false
    }

    static func isTextRegion(_ node: Node) -> Bool { node.classes.contains(line) || node.classes.contains(code) }

    static func text(_ root: Node) -> String? {
        var remaining = limit
        func visit(_ node: Node, depth: Int) -> String? {
            guard depth <= 24, ["AXGroup", "AXStaticText"].contains(node.role) else { return nil }
            if node.children.isEmpty {
                if node.role == "AXGroup" { return node.label.isEmpty ? "" : nil }
                remaining -= node.label.utf8.count
                return remaining >= 0 ? node.label : nil
            }
            var output = ""
            for child in node.children {
                guard let chunk = visit(child, depth: depth + 1) else { return nil }
                output += chunk
            }
            if !node.label.isEmpty && node.label != output { return nil }
            return output
        }
        return visit(root, depth: 0)
    }

    static func nativeReason(_ root: Node) -> String? {
        func collect(_ node: Node, depth: Int) -> String? {
            guard depth <= 35 else { return nil }
            if node.classes.contains(line) || node.classes.contains(code) || node.classes.contains(footer) { return "" }
            guard ["AXGroup", "AXStaticText"].contains(node.role) else { return nil }
            if node.children.isEmpty { return node.role == "AXStaticText" ? node.label : (node.label.isEmpty ? "" : nil) }
            var joined = ""
            for child in node.children {
                guard let part = collect(child, depth: depth + 1), joined.utf8.count + part.utf8.count <= 8192 else { return nil }
                joined += part
            }
            guard node.label.isEmpty || node.label == joined else { return nil }
            return joined
        }
        guard let reason = collect(root, depth: 0), !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              reason.utf8.count <= 8192 else { return nil }
        return reason
    }

    static func identity(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 128 &&
        value.range(of: "^[A-Za-z0-9_][A-Za-z0-9_.:-]*$", options: .regularExpression) != nil
    }

    static func match(_ root: Node, cursorVersion: String?) -> ApprovalMatch? {
        guard cursorVersion == supportedVersion, root.role == "AXGroup", root.enabled,
              FileApprovalProfile.isRow(root.classes), let nodes = root.boundedFlatten(maxNodes: 800, maxDepth: 35),
              !nodes.dropFirst().contains(where: { FileApprovalProfile.isRow($0.classes) }),
              !nodes.contains(where: { $0.role == "AXTextArea" || $0.role == "AXLink" ||
                  $0.classes.contains(where: { $0.hasPrefix("ui-shell-tool-call") }) ||
                  $0.classes.contains(FileApprovalProfile.settingsClass) }) else { return nil }
        if FlattenedMCPProfile.applicable(nodes) { return FlattenedMCPProfile.match(root, cursorVersion: cursorVersion) }
        let lines = nodes.filter { $0.classes.contains(line) }
        let codes = nodes.filter { $0.classes.contains(code) }
        let footers = nodes.filter { $0.classes.contains(footer) }
        guard lines.count == 1, codes.count == 1, footers.count == 1,
              let header = lines[0].boundedFlatten(maxNodes: 80, maxDepth: 15),
              let controls = footers[0].boundedFlatten(maxNodes: 80, maxDepth: 15) else { return nil }
        let actions = header.filter { $0.classes.contains(action) }
        let detailNodes = header.filter { $0.classes.contains(details) }
        let tools = header.filter { $0.classes.contains(strong) }
        guard actions.count == 1, detailNodes.count == 1, tools.count == 1,
              nodes.filter({ $0.classes.contains(action) }).count == 1,
              nodes.filter({ $0.classes.contains(details) }).count == 1,
              nodes.filter({ $0.classes.contains(strong) }).count == 1,
              let actionText = text(actions[0]), ApprovalText.running.contains(actionText),
              let tool = text(tools[0]), identity(tool),
              let source = text(detailNodes[0]), let parsed = ApprovalText.mcpDetails(source),
              parsed.tool == tool else { return nil }
        let server = parsed.server
        guard identity(server), let argumentText = text(codes[0]), !argumentText.isEmpty,
              argumentText.utf8.count <= limit,
              let data = argumentText.data(using: .utf8),
              let arguments = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], !arguments.isEmpty else { return nil }
        // These objects must all belong to one row; code/header must not contain executable controls.
        guard !(header + (codes[0].boundedFlatten(maxNodes: 800) ?? [])).contains(where: { $0.role == "AXButton" }),
              !controls.contains(where: { $0.classes.contains(code) || $0.classes.contains(line) }) else { return nil }
        let buttons = nodes.indices.filter { nodes[$0].role == "AXButton" }
        let allow = buttons.filter { nodes[$0].classes.contains("ui-button") && ApprovalPolicy.buttonLabel(nodes[$0].label) == "Run" }
        let deny = buttons.filter { nodes[$0].classes.contains("ui-button") && ApprovalPolicy.buttonLabel(nodes[$0].label) == "Skip" }
        guard buttons.count == 2, allow.count == 1, deny.count == 1,
              nodes[allow[0]].enabled, nodes[deny[0]].enabled,
              controls.filter({ $0.role == "AXButton" }).count == 2,
              controls.contains(nodes[allow[0]]), controls.contains(nodes[deny[0]]) else { return nil }
        guard let reason = nativeReason(root) else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let snapshot = try? encoder.encode(root), snapshot.count <= 256 * 1024 else { return nil }
        let fingerprint = SHA256.hash(data: snapshot).map { String(format: "%02x", $0) }.joined()
        let content = "原生显示服务：\(server)\n原生显示工具：\(tool)\n完整可见参数（原文）：\n\(argumentText)\n原生风险说明（原文）：\n\(reason)\n仅批准当前这次原生请求，不批量批准、不持久放行。界面显示名可能是别名；请求风险与修改目标请同时在 Cursor 中核对。"
        return ApprovalMatch(approveIndex: allow[0], rejectIndex: deny[0], approveLabel: nodes[allow[0]].label,
            rejectLabel: nodes[deny[0]].label, content: content, fingerprint: fingerprint, kind: .mcp)
    }

    static func diagnostics(_ root: Node, cursorVersion: String?) -> [String: Int] {
        guard let nodes = root.boundedFlatten(maxNodes: 800, maxDepth: 35) else { return ["bounded_snapshot": 0] }
        return ["bounded_snapshot": 1, "version_supported": cursorVersion == supportedVersion ? 1 : 0,
                "parameter_blocks": nodes.filter { $0.classes.contains(code) }.count,
                "headers": nodes.filter { $0.classes.contains(line) }.count,
                "tool_markers": nodes.filter { $0.classes.contains(strong) }.count,
                "approval_footers": nodes.filter { $0.classes.contains(footer) }.count,
                "buttons": nodes.filter { $0.role == "AXButton" }.count]
            .merging(FlattenedMCPProfile.diagnostics(root)) { first, _ in first }
    }
}
