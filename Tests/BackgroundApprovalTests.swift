import Foundation
import ApplicationServices

/// Background conversation approvals: Cursor's own `interrupted-turns.json` (`awaiting: "approval" | "input"`)
/// combined with the passive hook spool, the Ping Island notice payload and the sidebar AX switcher.
enum BackgroundApprovalTests {
    static let approvalId = "a3e71525-6506-4b39-9853-be3b4b419d5c"
    static let inputId = "80041a0c-1e90-4d4e-ae2a-3fe1f011872f"
    static let staleId = "ae4b5827-47d0-4af4-849d-09d9ea31e016"
    static let futureId = "11111111-2222-3333-4444-555555555555"
    static let remoteId = "22222222-3333-4444-5555-666666666666"

    static let now = Date(timeIntervalSince1970: 1_800_000_000)

    static func writeJSON(_ object: Any, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]).write(to: url)
    }

    static func fixtureHome() throws -> (home: URL, spool: URL) {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("bg-waits-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        let ms = now.timeIntervalSince1970 * 1000
        let turns: [String: Any] = [
            approvalId: ["hostId": "local", "turnId": "turn-approval", "seenAtMs": ms - 5000, "awaiting": "approval"],
            inputId: ["hostId": "local", "turnId": "turn-input", "seenAtMs": ms - 8000, "awaiting": "input"],
            staleId: ["hostId": "local", "turnId": "turn-stale", "seenAtMs": ms - 3 * 3600 * 1000, "awaiting": "approval"],
            futureId: ["hostId": "local", "turnId": "turn-future", "seenAtMs": ms + 120_000, "awaiting": "approval"],
            remoteId: ["hostId": "cloud", "turnId": "turn-remote", "seenAtMs": ms - 2000, "awaiting": "approval"],
            "not-a-uuid": ["hostId": "local", "turnId": "turn-bad", "seenAtMs": ms - 2000, "awaiting": "approval"]
        ]
        try writeJSON(turns, to: home.appendingPathComponent("Library/Application Support/Cursor/molten/interrupted-turns.json"))
        try writeJSON(["schemaVersion": 1, "sessionId": approvalId, "title": "发布证据报告与通知草稿 - Synthetic Long Title Tail",
                       "isArchived": false, "workspacePaths": ["/tmp/synthetic-workspace"]],
                      to: home.appendingPathComponent(".grok/agent-host-daemon/sessions/\(approvalId)/meta.json"))
        try writeJSON(["schemaVersion": 1, "sessionId": staleId, "title": "Stale", "workspacePaths": ["/"]],
                      to: home.appendingPathComponent(".grok/agent-host-daemon/sessions/\(staleId)/meta.json"))
        let spool = home.appendingPathComponent("Library/Application Support/CursorPingNativeBridge/hook-spool.jsonl")
        try FileManager.default.createDirectory(at: spool.deletingLastPathComponent(), withIntermediateDirectories: true)
        let approvalTime = now.timeIntervalSince1970 - 5
        let inputTime = now.timeIntervalSince1970 - 8
        let records: [[String: Any]] = [
            ["time": approvalTime - 0.4, "event": "preToolUse", "conversation_id": approvalId, "tool_name": "MCP:browser_click",
             "tool_input": ["viewId": "v1", "ref": "e176", "element": "Synthetic Notification Toggle"]],
            ["time": approvalTime, "event": "beforeMCPExecution", "conversation_id": approvalId, "tool_name": "browser_click",
             "command": "cursor-ide-browser", "mcp_server_name": "cursor-ide-browser",
             "tool_input": "{\"viewId\":\"v1\",\"ref\":\"e176\",\"element\":\"Synthetic Notification Toggle\"}"],
            ["time": inputTime, "event": "beforeShellExecution", "conversation_id": inputId,
             "command": "echo \"RAW_AX_SAFE_TEST\" && sleeps\nfor x in 1 2 3", "sandbox": true],
            ["time": approvalTime - 300, "event": "beforeMCPExecution", "conversation_id": approvalId, "tool_name": "old_tool",
             "mcp_server_name": "other-server", "tool_input": "{}"]
        ]
        let text = records.map { String(decoding: try! JSONSerialization.data(withJSONObject: $0, options: [.sortedKeys]), as: UTF8.self) }.joined(separator: "\n") + "\n"
        try text.write(to: spool, atomically: true, encoding: .utf8)
        return (home, spool)
    }

    static func probe(to url: URL) throws {
        let home = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
        let waits = BackgroundApprovalWatcher.waits()
        let rows: [[String: Any]] = waits.map {
            ["conversation_prefix": String($0.conversationId.prefix(8)), "turn_prefix": String($0.turnId.prefix(8)),
             "kind": $0.kind, "title": $0.title, "workspace": $0.workspace, "action": $0.action, "summary": $0.summary]
        }
        let report: [String: Any] = ["count": waits.count, "waits": rows,
            "hook_spool_present": FileManager.default.fileExists(atPath: BackgroundApprovalWatcher.defaultSpoolURL(home: home).path),
            "interrupted_turns_present": FileManager.default.fileExists(atPath: home.appendingPathComponent("Library/Application Support/Cursor/molten/interrupted-turns.json").path)]
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: url)
    }

    static func run() throws {
        let (home, spool) = try fixtureHome()
        defer { try? FileManager.default.removeItem(at: home) }

        // 1. Waiting records: only local, recent, approval/input entries become notices.
        let waits = BackgroundApprovalWatcher.waits(now: now, home: home, spool: spool)
        Tests.check(waits.map(\.conversationId) == [inputId, approvalId], "background waits pick only local recent awaiting entries: \(waits.map { String($0.conversationId.prefix(8)) })")
        guard let approval = waits.last, let input = waits.first else { return }
        Tests.check(approval.kind == "approval" && approval.title == "发布证据报告与通知草稿 - Synthetic Long Title Tail" &&
                    approval.workspace == "synthetic-workspace" && approval.action == "MCP 调用" &&
                    approval.summary == "browser_click（cursor-ide-browser）：Synthetic Notification Toggle",
                    "background approval carries session title, workspace and latest MCP tool call (got \(approval.action) | \(approval.summary))")
        Tests.check(input.kind == "input" && input.title == "会话 80041a0c" && input.workspace == "" &&
                    input.action == "终端命令" && input.summary == "echo \"RAW_AX_SAFE_TEST\" && sleeps for x in 1 2 3",
                    "missing session meta falls back to a short id and shell commands are collapsed to one line (got \(input.title) | \(input.summary))")
        Tests.check(BackgroundApprovalWatcher.waits(now: now, home: home, spool: spool, maximumAge: 3).isEmpty,
                    "waiting entries older than the age limit are ignored")
        Tests.check(BackgroundApprovalWatcher.waits(now: now, home: home, spool: home.appendingPathComponent("missing.jsonl")).allSatisfy { $0.summary.isEmpty && $0.action == "等待审批" || $0.kind == "input" },
                    "missing hook spool leaves the notice without a tool summary")
        let shellOnly = BackgroundApprovalWatcher.waits(now: now, home: home, spool: home.appendingPathComponent("missing.jsonl")).last
        Tests.check(shellOnly?.title == approval.title && shellOnly?.kind == "approval", "waiting entry remains visible without the hook spool")

        // 2. Hook summary extraction for other tool shapes.
        let base = now.timeIntervalSince1970
        let writeRecords = [
            BackgroundApprovalWatcher.HookRecord(time: base, event: "preToolUse", conversationId: approvalId, toolName: "Write",
                command: "", mcpServer: "", toolInput: ["file_path": "/tmp/outside/report.txt"], cwd: ""),
            BackgroundApprovalWatcher.HookRecord(time: base + 1, event: "beforeShellExecution", conversationId: approvalId, toolName: "",
                command: String(repeating: "x", count: 250) + "\nsecond line", mcpServer: "", toolInput: nil, cwd: "")
        ]
        let writeSummary = BackgroundApprovalWatcher.hookSummary(records: [writeRecords[0]], conversationId: approvalId, around: base)
        Tests.check(writeSummary?.action == "文件修改" && writeSummary?.summary == "Write：report.txt", "preToolUse file write becomes a file summary")
        let longShell = BackgroundApprovalWatcher.hookSummary(records: [writeRecords[1]], conversationId: approvalId, around: base + 1)
        Tests.check(longShell?.action == "终端命令" && longShell?.summary.count == 180 && longShell?.summary.hasSuffix("…") == true,
                    "long shell commands are truncated to one bounded line")
        let mcpString = BackgroundApprovalWatcher.hookSummary(records: [
            BackgroundApprovalWatcher.HookRecord(time: base, event: "beforeMCPExecution", conversationId: approvalId, toolName: "browser_click",
                command: "", mcpServer: "cursor-ide-browser", toolInput: "{\"selector\":\".btn\",\"element\":\"Confirm\"}", cwd: "")
        ], conversationId: approvalId, around: base)
        Tests.check(mcpString?.summary == "browser_click（cursor-ide-browser）：Confirm", "MCP tool_input JSON string is parsed and element wins over selector")
        let otherConversation = BackgroundApprovalWatcher.hookSummary(records: writeRecords, conversationId: inputId, around: base)
        Tests.check(otherConversation == nil, "hook records from another conversation are never reused")
        Tests.check(BackgroundApprovalWatcher.sanitize(" a\n\n  b\tc\u{0007}d ", limit: 100) == "a b cd", "summary sanitizer collapses whitespace and drops control characters")

        // 3. Notice state machine: one notice per conversation, grace on disappearance, new token on changed action.
        var next = 0
        let tokens = (0..<8).map { _ in UUID() }
        func make() -> UUID { defer { next += 1 }; return tokens[next] }
        let waitA = BackgroundWait(conversationId: "00000000-0000-0000-0000-00000000000a", turnId: "ta", kind: "approval",
                                   title: "Task A", workspace: "ws", action: "终端命令", summary: "ls", seenAtMs: 1)
        let waitB = BackgroundWait(conversationId: "00000000-0000-0000-0000-00000000000b", turnId: "tb", kind: "approval",
                                   title: "Task B", workspace: "ws", action: "MCP 调用", summary: "tool", seenAtMs: 1)
        let waitAChanged = BackgroundWait(conversationId: waitA.conversationId, turnId: "ta2", kind: "approval",
                                          title: "Task A", workspace: "ws", action: "终端命令", summary: "pwd", seenAtMs: 9)
        var notifier = BackgroundNotifier()
        typealias Step = (waits: [BackgroundWait], enabled: Bool, now: TimeInterval, expected: [BackgroundNotifier.Action])
        let steps: [Step] = [
            ([waitA], true, 0, [.notify(token: tokens[0], wait: waitA)]),
            ([waitA], true, 2, []),
            ([], true, 6.9, []),
            ([], true, 7, [.end(token: tokens[0])]),
            ([], true, 20, []),
            ([waitB], true, 21, [.notify(token: tokens[1], wait: waitB)]),
            ([waitA, waitB], true, 22, [.notify(token: tokens[2], wait: waitA)]),
            ([waitAChanged, waitB], true, 23, [.end(token: tokens[2]), .notify(token: tokens[3], wait: waitAChanged)]),
            ([waitAChanged, waitB], false, 24, [.end(token: tokens[3]), .end(token: tokens[1])]),
            ([waitAChanged], false, 25, []),
            ([waitAChanged], true, 30, [.notify(token: tokens[4], wait: waitAChanged)])
        ]
        for (index, step) in steps.enumerated() {
            let actions = notifier.observe(step.waits, enabled: step.enabled, now: step.now, makeToken: make)
            Tests.check(actions == step.expected, "background notifier step \(index): \(actions.count) actions")
        }
        Tests.check(notifier.notified == 5 && notifier.token(for: waitAChanged.conversationId) == tokens[4] &&
                    notifier.active.count == 1, "background notifier tracks one active notice per conversation")
        Tests.check(BackgroundWait(conversationId: waitA.conversationId, turnId: "ta", kind: "approval", title: "Task A",
                                   workspace: "ws", action: "终端命令", summary: "ls", seenAtMs: 999).key == waitA.key &&
                    waitAChanged.key != waitA.key, "notice key ignores timestamp but changes with the waiting action")

        // 4. Ping Island payload: an attention notification without any answer/approval controls, routed to the switcher.
        let token = UUID()
        let link = QuestionLink.url(scheme: "cursorpingbridge", token: token)
        let notice = IslandProtocol.backgroundNotice(token: token, wait: approval, link: link)
        let metadata = notice["metadata"] as? [String: String] ?? [:]
        let message = metadata["message"] ?? ""
        Tests.check(notice["eventType"] as? String == "Notification" && notice["expectsResponse"] as? Bool == false &&
                    notice["intervention"] == nil && (notice["status"] as? [String: String])?["kind"] == "waitingForInput",
                    "background notice is notify-only: no intervention and nothing to approve from Ping Island")
        Tests.check((notice["sessionKey"] as? String) == "claude:agent-background-" + token.uuidString &&
                    metadata["launch_url"] == link && metadata["suppress_in_app_prompt"] == "true" &&
                    metadata["client_kind"] == "agent-background-notice" && metadata["tool_use_id"] == token.uuidString,
                    "background notice asks for attention and carries the conversation focus link")
        Tests.check(!(metadata["client_name"] ?? "cursor").lowercased().contains("cursor") && metadata["client_bundle_id"] == nil &&
                    (notice["terminalContext"] as? [String: String])?.isEmpty == true && notice["cwd"] == nil,
                    "background notice is not hijacked by Ping Island's Cursor IDE profile")
        Tests.check(message.contains("正在等待审批") && message.contains(approval.title) && message.contains("synthetic-workspace") &&
                    message.contains("MCP 调用") && message.contains("Synthetic Notification Toggle") &&
                    message.contains("不会代为批准") && notice["preview"] as? String == message,
                    "background notice shows conversation, workspace, waiting action and that Ping Island will not approve")
        let encoded = String(decoding: try JSONSerialization.data(withJSONObject: notice), as: UTF8.self)
        Tests.check(!encoded.contains("\"options\"") && !encoded.contains("\"approve\"") && !encoded.contains("\"action\""),
                    "background notice offers no options or approve buttons")
        let inputNotice = IslandProtocol.backgroundNotice(token: token, wait: input, link: nil)
        let inputMessage = (inputNotice["metadata"] as? [String: String])?["message"] ?? ""
        Tests.check(inputMessage.contains("正在等待你的输入") && (inputNotice["metadata"] as? [String: String])?["launch_url"] == nil,
                    "input waits use the same notice without a link when no scheme is registered")
        let bare = BackgroundWait(conversationId: approvalId, turnId: "t", kind: "approval", title: "T", workspace: "", action: "等待审批", summary: "", seenAtMs: 0)
        Tests.check(((IslandProtocol.backgroundNotice(token: token, wait: bare, link: link)["metadata"] as? [String: String])?["message"] ?? "").contains("未记录到具体工具调用"),
                    "a waiting conversation without hook details still explains itself")
        let end = IslandProtocol.backgroundEnd(token: token)
        Tests.check(end["eventType"] as? String == "SessionEnd" && end["sessionKey"] as? String == notice["sessionKey"] as? String &&
                    end["expectsResponse"] as? Bool == false && end["intervention"] == nil &&
                    (end["status"] as? [String: String])?["kind"] == "completed",
                    "withdrawing a background notice ends the same Ping Island session")

        // 5. Sidebar switcher: norm-based title matching and only pressing an existing AXPress ancestor.
        Tests.check(ConversationSwitcher.matchScore(label: "Alpha Beta Gamma", title: "alpha beta gamma") == 3 &&
                    ConversationSwitcher.matchScore(label: "发布证据报告与通知草稿", title: "发布证据报告与通知草稿 - Synthetic Long Title Tail") == 2 &&
                    ConversationSwitcher.matchScore(label: "会话列表 · 发布证据报告与通知草稿 · 2 分钟前", title: "发布证据报告与通知草稿") == 1 &&
                    ConversationSwitcher.matchScore(label: "Other Chat", title: "发布证据报告与通知草稿") == 0 &&
                    ConversationSwitcher.matchScore(label: "abc", title: "abcd") == 0,
                    "conversation title matching prefers exact over truncated prefix and rejects unrelated labels")
        let raw = RawAXFixture(identitySeed: -975000)
        let sidebar = raw.element("AXGroup")
        let prefixRow = raw.element("AXGroup")
        let exactRow = raw.element("AXGroup")
        let plainText = raw.element("AXStaticText", title: "发布证据报告与通知草稿 - Synthetic Long Title Tail")
        let prefixLabel = raw.element("AXStaticText", title: "Alpha Beta")
        let exactLabel = raw.element("AXStaticText", title: "Alpha Beta Gamma Delta")
        let unrelated = raw.element("AXStaticText", title: "Unrelated Conversation")
        raw.actionValues[prefixRow] = [kAXPressAction]
        raw.actionValues[exactRow] = [kAXPressAction]
        raw.children(prefixRow, [prefixLabel])
        raw.children(exactRow, [exactLabel])
        raw.children(sidebar, [unrelated, plainText, prefixRow, exactRow])
        raw.children(raw.window, [sidebar])
        let access = AXAccess(source: raw.source)
        let exactMatch = ConversationSwitcher.findTarget(in: raw.window, title: "Alpha Beta Gamma Delta", access: access)
        Tests.check(exactMatch.map { CFEqual($0, exactRow) } == true, "sidebar switcher picks the exact title match over a truncated prefix row")
        let prefixMatch = ConversationSwitcher.findTarget(in: raw.window, title: "Alpha Beta Gamma Delta", access: AXAccess(source: raw.source))
        Tests.check(prefixMatch.map { CFEqual($0, exactRow) } == true, "sidebar switcher returns the pressable row, not its static text child")
        let rawNoPress = RawAXFixture(identitySeed: -976000)
        let sidebarLocked = rawNoPress.element("AXGroup")
        let labelOnly = rawNoPress.element("AXStaticText", title: "Alpha Beta Gamma Delta")
        rawNoPress.children(sidebarLocked, [labelOnly])
        rawNoPress.children(rawNoPress.window, [sidebarLocked])
        Tests.check(ConversationSwitcher.findTarget(in: rawNoPress.window, title: "Alpha Beta Gamma Delta",
                                                      access: AXAccess(source: rawNoPress.source)) == nil,
                    "sidebar switcher never presses a label that has no AXPress ancestor")
        Tests.check(ConversationSwitcher.findTarget(in: raw.window, title: "Other Conversation", access: AXAccess(source: raw.source)) == nil,
                    "sidebar switcher returns nothing when no sidebar label matches")
        var pressed: AXUIElement?
        var pressedAction: String?
        let status = ConversationSwitcher.press(exactRow, perform: { element, action in
            pressed = element
            pressedAction = action
            return .success
        })
        Tests.check(status == .success && pressed.map { CFEqual($0, exactRow) } == true && pressedAction == kAXPressAction,
                    "sidebar switcher presses only the matched existing row through AXPress")
    }
}
