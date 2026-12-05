import Foundation
import CryptoKit

/// AX may omit span/footer wrappers while preserving the MCP header, pending input and native pair.
/// This alternative is pinned and mutually exclusive with the structured MCP profile.
enum FlattenedMCPProfile {
    struct Header {
        let tool: String
        let server: String
    }

    static func applicable(_ nodes: [Node]) -> Bool {
        nodes.contains { $0.classes.contains(MCPApprovalProfile.code) } &&
        !nodes.contains { $0.classes.contains(MCPApprovalProfile.strong) || $0.classes.contains(MCPApprovalProfile.footer) }
    }

    static func header(_ root: Node) -> Header? {
        guard let nodes = root.boundedFlatten(maxNodes: 80, maxDepth: 15),
              nodes.allSatisfy({ ["AXGroup", "AXStaticText"].contains($0.role) }),
              let exact = MCPApprovalProfile.text(root) else { return nil }
        let value: String
        if exact.hasPrefix("Running ") {
            value = String(exact.dropFirst("Running ".count))
        } else {
            let leaves = nodes.filter { $0.children.isEmpty && $0.role == "AXStaticText" }.map(\.label)
            guard leaves.first == "Running", leaves.count > 1 else { return nil }
            let tail = leaves.dropFirst().joined()
            value = tail.hasPrefix(" ") ? String(tail.dropFirst()) : tail
        }
        let fields = value.components(separatedBy: " in ")
        guard fields.count == 2, MCPApprovalProfile.identity(fields[0]), MCPApprovalProfile.identity(fields[1]),
              fields[0].range(of: "^[A-Za-z0-9_][A-Za-z0-9_.:-]*$", options: .regularExpression) != nil else { return nil }
        return Header(tool: fields[0], server: fields[1])
    }

    /// Derive the exact postorder-free indices of subtrees, without identifying nodes by equal text.
    static func layout(_ root: Node) -> [(node: Node, descendants: Range<Int>)]? {
        guard root.boundedFlatten(maxNodes: 800, maxDepth: 35) != nil else { return nil }
        var items: [(Node, Range<Int>)] = []
        func visit(_ node: Node) {
            let index = items.count
            items.append((node, index..<(index + 1)))
            for child in node.children { visit(child) }
            items[index].1 = index..<items.count
        }
        visit(root)
        return items
    }

    static func match(_ root: Node, cursorVersion: String?) -> ApprovalMatch? {
        guard cursorVersion == MCPApprovalProfile.supportedVersion,
              root.role == "AXGroup", root.enabled, FileApprovalProfile.isRow(root.classes),
              let items = layout(root) else { return nil }
        let nodes = items.map(\.node)
        guard applicable(nodes),
              !nodes.dropFirst().contains(where: { FileApprovalProfile.isRow($0.classes) }),
              nodes.allSatisfy({ ["AXGroup", "AXStaticText", "AXButton"].contains($0.role) }),
              !nodes.contains(where: { $0.classes.contains(where: { $0.hasPrefix("ui-shell-tool-call") }) ||
                  $0.classes.contains(FileApprovalProfile.settingsClass) }) else { return nil }
        let headers = nodes.indices.filter { nodes[$0].classes.contains(MCPApprovalProfile.line) }
        let codes = nodes.indices.filter { nodes[$0].classes.contains(MCPApprovalProfile.code) }
        let buttons = nodes.indices.filter { nodes[$0].role == "AXButton" }
        let runs = buttons.filter { nodes[$0].classes.contains("ui-button") && ApprovalPolicy.buttonLabel(nodes[$0].label) == "Run" }
        let skips = buttons.filter { nodes[$0].classes.contains("ui-button") && ApprovalPolicy.buttonLabel(nodes[$0].label) == "Skip" }
        guard headers.count == 1, codes.count == 1, buttons.count == 2, runs.count == 1, skips.count == 1,
              nodes[runs[0]].enabled, nodes[skips[0]].enabled,
              nodes[runs[0]].children.isEmpty, nodes[skips[0]].children.isEmpty else { return nil }
        let headerIndex = headers[0], codeIndex = codes[0], run = runs[0], skip = skips[0]
        let headerRange = items[headerIndex].descendants, codeRange = items[codeIndex].descendants
        guard headerIndex < codeIndex, codeRange.upperBound <= min(run, skip),
              !headerRange.overlaps(codeRange), !headerRange.contains(run), !headerRange.contains(skip),
              !codeRange.contains(run), !codeRange.contains(skip),
              let identity = header(nodes[headerIndex]), let arguments = MCPApprovalProfile.text(nodes[codeIndex]),
              !arguments.isEmpty, arguments.utf8.count <= MCPApprovalProfile.limit,
              let bytes = arguments.data(using: .utf8),
              let object = (try? JSONSerialization.jsonObject(with: bytes)) as? [String: Any], !object.isEmpty else { return nil }
        // Header and code are distinct native subtrees. Everything else must be the two buttons,
        // empty containers, and the exact native explanatory text after them.
        var cursor = 0
        var malformed = false
        var reasonSegments: [String] = []
        func reason(_ node: Node) -> String {
            let index = cursor
            cursor += 1
            if index == headerIndex || index == codeIndex || index == run || index == skip {
                cursor = items[index].descendants.upperBound
                return ""
            }
            guard node.role == "AXGroup" || node.role == "AXStaticText" else { malformed = true; return "" }
            if node.children.isEmpty {
                if node.role == "AXGroup" {
                    if !node.label.isEmpty { malformed = true }
                    return ""
                }
                if !node.label.isEmpty {
                    if index < max(run, skip) { malformed = true }
                    reasonSegments.append(node.label)
                }
                return node.label
            }
            var value = ""
            for child in node.children {
                value += reason(child)
                if value.utf8.count > 8192 { malformed = true }
            }
            if !node.label.isEmpty && node.label != value { malformed = true }
            return value
        }
        _ = reason(root)
        let nativeReason = reasonSegments.joined(separator: "\n")
        guard !malformed, cursor == nodes.count, !nativeReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              nativeReason.utf8.count <= 8192 else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let snapshot = try? encoder.encode(root), snapshot.count <= 256 * 1024 else { return nil }
        let fingerprint = SHA256.hash(data: snapshot).map { String(format: "%02x", $0) }.joined()
        let content = "原生显示服务：\(identity.server)\n原生显示工具：\(identity.tool)\n完整可见参数（原文）：\n\(arguments)\n原生风险说明（原文片段分行保留）：\n\(nativeReason)\n仅批准当前这次原生请求，不批量批准、不持久放行。界面显示名可能是别名；请求风险与修改目标请同时在 Cursor 中核对。"
        return ApprovalMatch(approveIndex: run, rejectIndex: skip, approveLabel: nodes[run].label,
            rejectLabel: nodes[skip].label, content: content, fingerprint: fingerprint, kind: .mcp)
    }

    static func diagnostics(_ root: Node) -> [String: Int] {
        guard let items = layout(root) else { return ["flat_layout_complete": 0] }
        let headers = items.filter { $0.node.classes.contains(MCPApprovalProfile.line) }
        return ["flat_layout_complete": 1, "flat_variant_applicable": applicable(items.map(\.node)) ? 1 : 0,
                "flat_header_parsed": headers.count == 1 && header(headers[0].node) != nil ? 1 : 0]
    }
}
