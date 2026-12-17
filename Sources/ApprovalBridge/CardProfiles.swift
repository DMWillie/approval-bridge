import Foundation

enum CardProfiles {
    static let shellRoot = "ui-shell-tool-call"
    static let pending = "ui-shell-tool-call--pending"
    static let toolCard = "ui-tool-call-card"
    static let body = "ui-tool-call-card__body"
    static let run = "ui-shell-tool-call__run-btn"
    static let skip = "ui-shell-tool-call__skip-btn"

    static func rootProfile(_ node: Node) -> String? {
        guard node.role == "AXGroup", node.enabled else { return nil }
        if AgentTrayProfile.isRoot(node.classes) { return "agent_tray_3.34.23" }
        if FileApprovalProfile.isRow(node.classes) {
            if ShellRowProfile.present(in: node) { return "shell_transcript_3.32.24" }
            return MCPApprovalProfile.present(in: node) ? "mcp_pending_parameters" : "outside_workspace_file"
        }
        if NativeSummaryProfile.isRoot(node.classes) {
            if ShellRowProfile.present(in: node) { return "shell_risk_stack_3.34.23" }
            if MCPApprovalProfile.present(in: node) { return "mcp_risk_stack_3.34.23" }
            return NativeFileProfile.hasFileSignals(node) ? "native_file_3.32.25" : "native_summary_3.32.25"
        }
        if node.classes.contains(shellRoot) && node.classes.contains(pending) { return "shell_pending" }
        if node.classes.contains(toolCard) && !node.classes.contains(shellRoot) { return "tool_card_native_buttons" }
        return nil
    }

    static func isInspectableRoot(_ classes: [String]) -> Bool {
        (classes.contains(shellRoot) && classes.contains(pending)) || classes.contains(toolCard)
    }

    /// Cursor 3.32's ApprovalRow renders its classed Run/Skip pair only for pending approval.
    /// A flattened AX root must still contain exactly one native body, shell tokens and that pair.
    static func validFallback(_ nodes: [Node]) -> Bool {
        guard let root = nodes.first, rootProfile(root) == "tool_card_native_buttons" else { return false }
        let nested = nodes.dropFirst()
        guard !nested.contains(where: { $0.classes.contains(toolCard) || $0.classes.contains(shellRoot) }),
              !nodes.contains(where: { $0.classes.contains("ui-shell-tool-call__output") }),
              nodes.filter({ $0.classes.contains(body) }).count == 1 else { return false }
        guard let bodyNode = nodes.first(where: { $0.classes.contains(body) }),
              let inside = bodyNode.boundedFlatten(maxNodes: ApprovalPolicy.maximumCardNodes) else { return false }
        let insideRun = inside.filter { $0.role == "AXButton" && $0.classes.contains(run) }
        let insideSkip = inside.filter { $0.role == "AXButton" && $0.classes.contains(skip) }
        guard insideRun.count == 1, insideSkip.count == 1, insideRun[0].enabled, insideSkip[0].enabled,
              nodes.filter({ $0.role == "AXButton" && $0.classes.contains(run) }).count == 1,
              nodes.filter({ $0.role == "AXButton" && $0.classes.contains(skip) }).count == 1 else { return false }
        let tokenRoots = inside.filter { $0.classes.contains(where: { $0.hasPrefix("ui-shell-tool-call__token--") }) }
        let hasCommand = tokenRoots.contains { token in
            guard let parts = token.boundedFlatten(maxNodes: ApprovalPolicy.maximumCardNodes) else { return false }
            return parts.contains { ($0.role == "AXStaticText" || $0.role == "AXTextArea") && !$0.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }
        return insideRun.count == 1 && insideSkip.count == 1 && hasCommand
    }
}
