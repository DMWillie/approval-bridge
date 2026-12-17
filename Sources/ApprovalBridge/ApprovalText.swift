import Foundation

enum ApprovalText {
    static func button(_ value: String) -> String {
        switch value {
        case "运行", "执行": return "Run"
        case "跳过": return "Skip"
        case "允许": return "Allow"
        case "允许一次", "仅允许一次": return "Allow once"
        case "拒绝": return "Deny"
        case "设置": return "Settings"
        default: return value
        }
    }

    static let running: Set<String> = ["Running", "运行中", "正在运行"]
    static let fileActions = ["Edit", "Write", "Create", "编辑", "写入", "创建", "新建"]

    static func fileKind(_ action: String) -> ApprovalKind? {
        switch action {
        case "Edit", "编辑": return .fileEdit
        case "Write", "Create", "写入", "创建", "新建": return .fileCreate
        default: return nil
        }
    }

    static func fileHeader(_ value: String) -> (action: String, path: String)? {
        for action in fileActions {
            let prefixes = action.first?.isASCII == true ? [action + " "] : [action + " ", action]
            for prefix in prefixes where value.hasPrefix(prefix) {
                let path = String(value.dropFirst(prefix.count))
                if FileApprovalProfile.validAbsolutePath(path) { return (action, path) }
            }
        }
        return nil
    }

    static func startsFileAction(_ value: String) -> Bool {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.range(of: "^(Edit|Write|Create)([^A-Za-z]|$)", options: .regularExpression) != nil ||
            ["编辑", "写入", "创建", "新建"].contains(where: text.hasPrefix)
    }

    static let editReasons = [
        "This edits a file outside your workspace.",
        "这将编辑工作区外的文件。", "这将编辑工作区之外的文件。",
        "这会编辑工作区外的文件。", "此操作将编辑工作区外的文件。"
    ]
    static let createReasons = [
        "This creates a file outside your workspace.",
        "这将在工作区外创建文件。", "这将在工作区之外创建文件。",
        "这会在工作区外创建文件。", "此操作将在工作区外创建文件。"
    ]
    static let settingsSuffixes = [
        " You can change this behavior in Settings.", " You can change this behavior in 设置.",
        " 您可以在设置中更改此行为。", " 你可以在设置中更改此行为。",
        "您可以在设置中更改此行为。", "你可以在设置中更改此行为。",
        " 您可以在“设置”中更改此行为。", " 你可以在“设置”中更改此行为。"
    ]

    static func containsFileWarning(_ text: String) -> Bool {
        (editReasons + createReasons).contains(where: text.contains)
    }

    static func warning(_ text: String, kind: ApprovalKind, complete: Bool, settingsLabel: String? = nil) -> Bool {
        guard kind == .fileEdit || kind == .fileCreate else { return false }
        let reasons = kind == .fileEdit ? editReasons : createReasons
        return reasons.contains { reason in
            if !complete && text == reason { return true }
            return settingsSuffixes.contains { suffix in
                if let settingsLabel, !suffix.contains(settingsLabel) { return false }
                if text == reason + suffix { return true }
                return !complete && suffix.hasPrefix(" You can change") && text == reason + " You can change this behavior in "
            }
        }
    }

    struct MCPHeader {
        let tool: String
        let server: String
    }

    static func mcpDetails(_ text: String) -> MCPHeader? {
        let english = text.components(separatedBy: " in ")
        if english.count == 2, MCPApprovalProfile.identity(english[0]), MCPApprovalProfile.identity(english[1]) {
            return MCPHeader(tool: english[0], server: english[1])
        }
        let chinese = text.components(separatedBy: " 中的 ")
        if chinese.count == 2, MCPApprovalProfile.identity(chinese[0]), MCPApprovalProfile.identity(chinese[1]) {
            return MCPHeader(tool: chinese[1], server: chinese[0])
        }
        return nil
    }

    static func mcpHeader(_ text: String) -> MCPHeader? {
        for prefix in ["Running ", "运行中 ", "正在运行 ", "运行中", "正在运行"] where text.hasPrefix(prefix) {
            if let parsed = mcpDetails(String(text.dropFirst(prefix.count))) { return parsed }
        }
        return nil
    }
}
