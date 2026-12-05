import Foundation
import CryptoKit

/// Cursor 3.32.24 pending terminal row whose decorative root is omitted from AX.
/// Selects only the native Run/Skip pair; never runs commands or clicks the mode menu.
enum ShellRowProfile {
    static let version = "3.32.24"
    static let commandClasses: Set<String> = ["ui-o9w7m5", "ui-17ewauw", "ui-1lliihq", "ui-4b2ntj"]
    static let riskStackClasses: Set<String> = ["ui-ufnvkl", "ui-1dmfy5v"]
    static let riskClasses: Set<String> = ["ui-9f619", "ui-uve7l6", "ui-cnij5n", "ui-negsyr"]

    static func present(in root: Node) -> Bool {
        root.boundedFlatten(maxNodes: ApprovalPolicy.maximumCardNodes)?.contains { $0.classes.contains(CardProfiles.run) } ?? false
    }
    private static func has(_ node: Node, _ classes: Set<String>) -> Bool { classes.isSubset(of: Set(node.classes)) }
    static func isTextRegion(_ node: Node) -> Bool { has(node, commandClasses) || has(node, riskClasses) }

    static func literal(_ node: Node) -> String? {
        var remaining = 20000
        func collect(_ value: Node, depth: Int) -> String? {
            guard depth < 30, ["AXGroup", "AXStaticText"].contains(value.role) else { return nil }
            if value.children.isEmpty {
                guard value.role == "AXStaticText" || value.label.isEmpty else { return nil }
                remaining -= value.label.utf8.count
                return remaining >= 0 ? value.label : nil
            }
            var result = ""
            for child in value.children {
                guard let part = collect(child, depth: depth + 1) else { return nil }
                result += part
            }
            guard value.label.isEmpty || value.label == result else { return nil }
            return result
        }
        return collect(node, depth: 0)
    }

    static func match(_ root: Node, cursorVersion: String?) -> ApprovalMatch? {
        guard cursorVersion == version, root.role == "AXGroup", root.enabled,
              FileApprovalProfile.isRow(root.classes),
              let nodes = root.boundedFlatten(maxNodes: 1200, maxDepth: 35),
              !nodes.dropFirst().contains(where: { FileApprovalProfile.isRow($0.classes) }),
              nodes.allSatisfy({ ["AXGroup", "AXStaticText", "AXButton", "AXPopUpButton"].contains($0.role) }),
              !nodes.contains(where: { $0.classes.contains(MCPApprovalProfile.code) ||
                  $0.classes.contains("ui-shell-tool-call__output") || $0.role == "AXTextArea" || $0.role == "AXLink" }) else { return nil }
        let commands = nodes.filter { has($0, commandClasses) }
        let risks = nodes.filter { has($0, riskClasses) }
        let stacks = nodes.filter { has($0, riskStackClasses) }
        let run = nodes.indices.filter { nodes[$0].role == "AXButton" && nodes[$0].classes.contains(CardProfiles.run) }
        let skip = nodes.indices.filter { nodes[$0].role == "AXButton" && nodes[$0].classes.contains(CardProfiles.skip) }
        guard commands.count == 1, risks.count == 1, stacks.count == 1,
              run.count == 1, skip.count == 1, run[0] != skip[0],
              nodes[run[0]].enabled, nodes[skip[0]].enabled,
              ApprovalPolicy.buttonLabel(nodes[run[0]].label) == "Run",
              ApprovalPolicy.buttonLabel(nodes[skip[0]].label) == "Skip",
              nodes.filter({ $0.role == "AXButton" }).count == 2,
              nodes.filter({ $0.role == "AXPopUpButton" }).count <= 2,
              let stack = stacks[0].boundedFlatten(maxNodes: 1200, maxDepth: 32),
              stack.contains(commands[0]), stack.contains(risks[0]),
              stack.contains(nodes[run[0]]), stack.contains(nodes[skip[0]]),
              let commandNodes = commands[0].boundedFlatten(maxNodes: 1100, maxDepth: 30),
              let riskNodes = risks[0].boundedFlatten(maxNodes: 100, maxDepth: 20),
              !commandNodes.contains(risks[0]), !riskNodes.contains(commands[0]),
              let rendered = literal(commands[0]), rendered.hasPrefix("$ "),
              let reason = literal(risks[0]), !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              reason.utf8.count <= 4096 else { return nil }
        let command = String(rendered.dropFirst(2))
        guard !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              command.utf8.count <= 16000, !command.contains("\0"), !command.contains("…"),
              !reason.contains("\0"),
              !nodes.contains(where: { $0.role == "AXMenu" || $0.role == "AXMenuItem" }) else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(root), data.count <= 256 * 1024 else { return nil }
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let content = "原生终端审批 · 仅本次\n完整可见命令（原文，不执行）：\n\(command)\n原生风险说明（原文）：\n\(reason)\n仅响应此卡片，不修改自动执行模式、不批准其他请求。请在 Cursor 同时核对。"
        return ApprovalMatch(approveIndex: run[0], rejectIndex: skip[0],
            approveLabel: nodes[run[0]].label, rejectLabel: nodes[skip[0]].label,
            content: content, fingerprint: hash, kind: .terminal)
    }

    static func diagnostics(_ root: Node, cursorVersion: String?) -> [String: Int] {
        guard let nodes = root.boundedFlatten(maxNodes: 1200, maxDepth: 35) else { return ["complete_snapshot": 0] }
        let commands = nodes.filter { has($0, commandClasses) }
        let risks = nodes.filter { has($0, riskClasses) }
        return ["complete_snapshot": 1, "version_supported": cursorVersion == version ? 1 : 0,
                "code_regions": commands.count, "risk_regions": risks.count,
                "risk_stacks": nodes.filter { has($0, riskStackClasses) }.count,
                "command_has_prompt": commands.filter { literal($0)?.hasPrefix("$ ") == true }.count,
                "readable_risk_regions": risks.filter { !(literal($0) ?? "").isEmpty }.count,
                "native_run_buttons": nodes.filter { $0.classes.contains(CardProfiles.run) }.count,
                "native_skip_buttons": nodes.filter { $0.classes.contains(CardProfiles.skip) }.count,
                "mode_selectors": nodes.filter { $0.role == "AXPopUpButton" }.count]
    }
}
