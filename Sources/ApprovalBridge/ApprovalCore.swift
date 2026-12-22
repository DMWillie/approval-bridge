import Foundation
import CryptoKit

struct Node: Codable, Equatable {
    var role: String
    var classes: [String]
    var label: String
    var identifier: String
    var enabled: Bool
    var children: [Node]
    var sourceFields: [String: String]? = nil

    init(role: String, classes: [String] = [], label: String = "", identifier: String = "", enabled: Bool = true, children: [Node] = []) {
        self.role = role
        self.classes = classes
        self.label = label
        self.identifier = identifier
        self.enabled = enabled
        self.children = children
    }

    func boundedFlatten(maxNodes: Int = 1600, maxDepth: Int = 40) -> [Node]? {
        var result: [Node] = []
        var stack: [(Node, Int)] = [(self, 0)]
        while let (node, depth) = stack.popLast() {
            guard depth < maxDepth, result.count < maxNodes,
                  result.count + stack.count + node.children.count + 1 <= maxNodes else { return nil }
            result.append(node)
            for child in node.children.reversed() { stack.append((child, depth + 1)) }
        }
        return result
    }
}

enum ApprovalKind: String, CaseIterable {
    case terminal, fileEdit, fileCreate, mcp, nativeSummary

    var title: String {
        switch self {
        case .terminal: return "终端命令"
        case .fileEdit: return "工作区外文件编辑"
        case .fileCreate: return "工作区外文件创建"
        case .mcp: return "MCP 工具调用"
        case .nativeSummary: return "原生动作摘要（参数未展示）"
        }
    }
}

struct ApprovalMatch: Equatable {
    let approveIndex: Int
    let rejectIndex: Int
    let approveLabel: String
    let rejectLabel: String
    let content: String
    let fingerprint: String
    var kind: ApprovalKind = .terminal
}

enum ApprovalPolicy {
    static let cursorBundle = "com.todesktop.230313mzl4w4u92"
    static let approveLabels: Set<String> = ["Run", "Allow", "Allow once", "Allow Once", "运行", "允许运行", "允许", "允许一次"]
    static let rejectLabels: Set<String> = ["Skip", "Deny", "Reject", "跳过", "拒绝"]

    static func normalize(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static let maximumCardNodes = 1600
    static let maximumWindows = 12

    static func scanState(candidateCount: Int, complete: Bool, scannedWindows: Int, rendererNodes: Int) -> String {
        guard complete, scannedWindows >= 0, scannedWindows <= maximumWindows, candidateCount >= 0, rendererNodes >= 0 else {
            return "scan_incomplete_no_click"
        }
        guard scannedWindows > 0 else { return "cursor_window_minimized" }
        if candidateCount > 1 { return "ambiguous_multiple_approvals" }
        if candidateCount == 1 { return "recognized_terminal_approval" }
        return rendererNodes > 0 ? "no_supported_approval" : "renderer_tree_unavailable"
    }

    static func reliableScan(state: String, truncated: Bool) -> Bool {
        !truncated && ["recognized_terminal_approval", "recognized_file_approval", "recognized_mcp_approval", "recognized_native_summary_approval", "no_supported_approval", "no_cursor"].contains(state)
    }

    static func buttonLabel(_ value: String) -> String {
        var label = normalize(value)
        if let last = label.last, ["⏎", "↵", "↩"].contains(String(last)) {
            label.removeLast()
            label = normalize(label)
        }
        return ApprovalText.button(label)
    }

    /// Same exact comparison as `buttonLabel`, after removing invisible scalars (format characters and
    /// variation selectors) that some renderers attach to captions. Visible text must still be exactly equal.
    static func visibleButtonLabel(_ value: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in value.unicodeScalars {
            if scalar.properties.generalCategory == .format { continue }
            if (0xFE00...0xFE0F).contains(scalar.value) || (0xE0100...0xE01EF).contains(scalar.value) { continue }
            scalars.append(scalar)
        }
        return buttonLabel(String(scalars))
    }

    static func match(_ root: Node, cursorVersion: String? = nil) -> ApprovalMatch? {
        if AgentTrayProfile.isRoot(root.classes) { return AgentTrayProfile.evaluate(root, cursorVersion: cursorVersion).match }
        if FileApprovalProfile.isRow(root.classes) {
            if ShellRowProfile.present(in: root) { return ShellRowProfile.match(root, cursorVersion: cursorVersion) }
            if MCPApprovalProfile.present(in: root) { return MCPApprovalProfile.match(root, cursorVersion: cursorVersion) }
            return FileApprovalProfile.match(root, cursorVersion: cursorVersion)
        }
        if NativeSummaryProfile.isRoot(root.classes) {
            if ShellRowProfile.present(in: root) { return CurrentApprovalProfile.shell(root, cursorVersion: cursorVersion) }
            guard !CurrentApprovalProfile.containsPressableControl(root) else { return nil }
            if MCPApprovalProfile.present(in: root) { return CurrentApprovalProfile.mcp(root, cursorVersion: cursorVersion) }
            if NativeFileProfile.hasFileSignals(root) { return NativeFileProfile.match(root, cursorVersion: cursorVersion) }
            return NativeSummaryProfile.match(root, cursorVersion: cursorVersion)
        }
        guard let profile = CardProfiles.rootProfile(root),
              let nodes = root.boundedFlatten(maxNodes: maximumCardNodes) else { return nil }
        if profile == "tool_card_native_buttons" && !CardProfiles.validFallback(nodes) { return nil }
        let allow = nodes.indices.filter {
            nodes[$0].role == "AXButton" && nodes[$0].enabled &&
            nodes[$0].classes.contains("ui-shell-tool-call__run-btn") &&
            approveLabels.contains(buttonLabel(nodes[$0].label))
        }
        let deny = nodes.indices.filter {
            nodes[$0].role == "AXButton" && nodes[$0].enabled &&
            nodes[$0].classes.contains("ui-shell-tool-call__skip-btn") &&
            rejectLabels.contains(buttonLabel(nodes[$0].label))
        }
        guard allow.count == 1, deny.count == 1 else { return nil }
        let text = nodes.filter { $0.role == "AXStaticText" || $0.role == "AXTextArea" }
            .map { normalize($0.label) }.filter { !$0.isEmpty }
        let content = text.joined(separator: "\n")
        guard content.count >= 4, content.count <= 12000 else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let bytes = try? encoder.encode(root) else { return nil }
        let hash = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        return ApprovalMatch(approveIndex: allow[0], rejectIndex: deny[0],
                             approveLabel: normalize(nodes[allow[0]].label), rejectLabel: normalize(nodes[deny[0]].label),
                             content: content, fingerprint: hash)
    }

    static func permitsClick(original: ApprovalMatch, current: ApprovalMatch?, sameProcess: Bool,
                             sameWindow: Bool, sameElements: Bool, visible: Bool,
                             enabled: Bool, elapsed: TimeInterval, active: Bool) -> Bool {
        active && elapsed >= 0 && elapsed < RelayTiming.lease && sameProcess && sameWindow && sameElements &&
        visible && enabled && current == original
    }
}

enum IslandDecision: String { case allow, deny, dismissed }

enum BridgeFailure: Error {
    case invalidResponse, expired, disconnected, untrustedSocket, responseTooLarge
}

enum IslandProtocol {
    static func request(id: UUID, content: String, windowLabel: String, rejectLabel: String, kind: ApprovalKind = .terminal) -> [String: Any] {
        let session = "claude:cursor-native-" + id.uuidString
        let metadata = ["client_kind": "cursor", "client_name": "Cursor Native Approval",
                        "tool_name": "Cursor " + kind.title, "approval_kind": kind.rawValue, "tool_use_id": id.uuidString,
                        "native_window": windowLabel]
        return [
            "id": id.uuidString, "provider": "claude", "eventType": "PermissionRequest",
            "sessionKey": session, "title": "Cursor 原生审批", "preview": content,
            "status": ["kind": "waitingForApproval"],
            "terminalContext": ["ideName": "Cursor", "ideBundleID": ApprovalPolicy.cursorBundle],
            "expectsResponse": true, "metadata": metadata, "sentAt": Date().timeIntervalSinceReferenceDate,
            "intervention": [
                "id": id.uuidString, "sessionID": session, "kind": "approval",
                "title": "Cursor " + kind.title + " · 仅本次",
                "message": "窗口：\(windowLabel)\n\(content)\n拒绝将操作原按钮：\(rejectLabel)",
                "options": [["id": "approve", "title": "允许一次"], ["id": "deny", "title": "拒绝／跳过"]],
                "rawContext": metadata,
            ],
        ]
    }

    /// Notify-only Ping Island event for a pending Cursor question. No intervention and no options are sent, so the
    /// notice can never answer the question. The client name deliberately avoids "cursor": Ping Island matches IDE
    /// focus profiles by that keyword and would then raise Cursor's most recent window instead of opening `link`,
    /// which lets the bridge raise the exact window that holds the question.
    /// `suppress_in_app_prompt` makes Ping Island treat it as a terminal-routed prompt: it becomes
    /// `needsPromptNotification`, so the island auto-expands, plays the attention sound and shows the attention
    /// indicator, while no answer controls are offered (there is no intervention).
    static let questionClientName = "Agents 提问提醒"

    static func questionSessionKey(_ token: UUID) -> String { "claude:agent-question-" + token.uuidString }

    static func questionNotice(token: UUID, question: String, optionCount: Int, windowLabel: String, link: String?) -> [String: Any] {
        let window = windowLabel.isEmpty ? "" : "（窗口：\(windowLabel)）"
        let message = "Cursor Agents 有问题等你回答\(window)，共 \(optionCount) 个选项；点击此提醒跳回对应会话作答。\n\(question)"
        var metadata = ["client_kind": "agent-question-notice", "client_name": questionClientName,
                        "notification_type": "question_prompt", "suppress_in_app_prompt": "true", "message": message,
                        "tool_use_id": token.uuidString]
        if let link { metadata["launch_url"] = link }
        return [
            "id": UUID().uuidString, "provider": "claude", "eventType": "Notification",
            "sessionKey": questionSessionKey(token), "title": "Cursor 提问待回答", "preview": message,
            "status": ["kind": "waitingForInput"], "terminalContext": [String: String](),
            "expectsResponse": false, "metadata": metadata, "sentAt": Date().timeIntervalSinceReferenceDate,
        ]
    }

    static func questionEnd(token: UUID) -> [String: Any] {
        ["id": UUID().uuidString, "provider": "claude", "eventType": "SessionEnd",
         "sessionKey": questionSessionKey(token), "status": ["kind": "completed"],
         "terminalContext": [String: String](), "expectsResponse": false,
         "metadata": ["client_kind": "agent-question-notice", "client_name": questionClientName],
         "sentAt": Date().timeIntervalSinceReferenceDate]
    }

    /// Notify-only Ping Island event for a background Cursor conversation that Cursor itself is holding for approval
    /// (or input). It uses the same attention mechanism as the question notice (`suppress_in_app_prompt`, no
    /// intervention, no options): the island pops up but there is nothing to approve or answer from Ping Island.
    /// Clicking it opens `link`, which makes the bridge switch Cursor to that conversation so the native card (and the
    /// regular approval flow) becomes visible.
    static let backgroundNoticeClientName = "Agents 后台审批提醒"
    static let backgroundNoticeKind = "agent-background-notice"

    static func backgroundSessionKey(_ token: UUID) -> String { "claude:agent-background-" + token.uuidString }

    static func backgroundNotice(token: UUID, wait: BackgroundWait, link: String?) -> [String: Any] {
        let heading = wait.kind == "approval" ? "Cursor 后台会话正在等待审批" : "Cursor 后台会话正在等待你的输入"
        let workspace = wait.workspace.isEmpty ? "" : "（工作区：\(wait.workspace)）"
        let summary = wait.summary.isEmpty ? "未记录到具体工具调用，请在 Cursor 中查看" : wait.summary
        let message = "\(heading)：\(wait.title)\(workspace)\n待处理：\(wait.action) · \(summary)\n点击此提醒切换到该会话处理；Ping Island 不会代为批准或作答。"
        var metadata = ["client_kind": backgroundNoticeKind, "client_name": backgroundNoticeClientName,
                        "notification_type": "background_approval_prompt", "suppress_in_app_prompt": "true",
                        "message": message, "tool_use_id": token.uuidString]
        if let link { metadata["launch_url"] = link }
        return [
            "id": UUID().uuidString, "provider": "claude", "eventType": "Notification",
            "sessionKey": backgroundSessionKey(token), "title": "Cursor 后台会话待处理", "preview": message,
            "status": ["kind": "waitingForInput"], "terminalContext": [String: String](),
            "expectsResponse": false, "metadata": metadata, "sentAt": Date().timeIntervalSinceReferenceDate,
        ]
    }

    static func backgroundEnd(token: UUID) -> [String: Any] {
        ["id": UUID().uuidString, "provider": "claude", "eventType": "SessionEnd",
         "sessionKey": backgroundSessionKey(token), "status": ["kind": "completed"],
         "terminalContext": [String: String](), "expectsResponse": false,
         "metadata": ["client_kind": backgroundNoticeKind, "client_name": backgroundNoticeClientName],
         "sentAt": Date().timeIntervalSinceReferenceDate]
    }

    static func decision(_ data: Data, expected: UUID) throws -> IslandDecision {
        guard data.count <= 262144,
              let value = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let id = value["requestID"] as? String, UUID(uuidString: id) == expected,
              value["errorMessage"] == nil,
              value["updatedInput"] == nil,
              let choice = value["decision"] as? [String: Any], choice.count == 1,
              let name = choice.keys.first,
              let contents = choice[name] as? [String: Any], contents.isEmpty else {
            throw BridgeFailure.invalidResponse
        }
        switch name {
        case "approve": return .allow
        case "deny": return .deny
        case "cancel": return .dismissed
        default: throw BridgeFailure.invalidResponse
        }
    }
}
