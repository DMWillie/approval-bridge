import Foundation
import CryptoKit
import Cocoa
import ApplicationServices

/// A turn that Cursor's Agents window (molten) has parked while waiting for the user. Cursor itself records these
/// in `~/Library/Application Support/Cursor/molten/interrupted-turns.json` with `awaiting: "approval"` (or `"input"`),
/// including conversations that are not currently displayed and therefore expose no accessibility card.
struct BackgroundWait: Equatable {
    let conversationId: String
    let turnId: String
    let kind: String        // "approval" | "input"
    let title: String
    let workspace: String
    let action: String      // human readable action category, e.g. 终端命令 / MCP 调用
    let summary: String     // short single-line description of the waiting tool call (never used to act)
    let seenAtMs: Double
    let key: String

    init(conversationId: String, turnId: String, kind: String, title: String, workspace: String,
         action: String, summary: String, seenAtMs: Double) {
        self.conversationId = conversationId
        self.turnId = turnId
        self.kind = kind
        self.title = title
        self.workspace = workspace
        self.action = action
        self.summary = summary
        self.seenAtMs = seenAtMs
        let raw = [conversationId, turnId, kind, action, summary].joined(separator: "\u{1F}")
        self.key = SHA256.hash(data: Data(raw.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// Read-only observer of Cursor's own "turn awaiting approval/input" records. It never writes to Cursor's files and
/// never reads conversation transcripts. The optional hook spool only contributes the summary of the tool call that
/// Cursor is currently holding for approval; it is never used to decide whether to approve.
enum BackgroundApprovalWatcher {
    static let maximumAge: TimeInterval = 2 * 3600
    static let staleFuture: TimeInterval = 60

    struct HookRecord {
        let time: Double
        let event: String
        let conversationId: String
        let toolName: String
        let command: String
        let mcpServer: String
        let toolInput: Any?
        let cwd: String
    }

    static func defaultSpoolURL(home: URL) -> URL {
        home.appendingPathComponent("Library/Application Support/CursorPingNativeBridge/hook-spool.jsonl")
    }

    static func isValidUUID(_ value: String) -> Bool {
        UUID(uuidString: value) != nil
    }

    static func sanitize(_ value: String, limit: Int) -> String {
        var collapsed = ""
        var pendingSpace = false
        for character in value {
            if character.isWhitespace {
                pendingSpace = !collapsed.isEmpty
                continue
            }
            let scalars = character.unicodeScalars
            if scalars.allSatisfy({ CharacterSet.controlCharacters.contains($0) || $0.properties.generalCategory == .format }) {
                continue
            }
            if pendingSpace {
                collapsed.append(" ")
                pendingSpace = false
            }
            collapsed.append(character)
        }
        if limit > 0, collapsed.count > limit {
            return String(collapsed.prefix(max(1, limit - 1))) + "…"
        }
        return collapsed
    }

    static func waits(now: Date = Date(), home: URL = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true),
                      spool: URL? = nil, maximumAge: TimeInterval = BackgroundApprovalWatcher.maximumAge) -> [BackgroundWait] {
        let turnsURL = home.appendingPathComponent("Library/Application Support/Cursor/molten/interrupted-turns.json")
        guard let data = try? Data(contentsOf: turnsURL),
              let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return [] }
        let records = spoolRecords(at: spool ?? defaultSpoolURL(home: home))
        let nowMs = now.timeIntervalSince1970 * 1000
        var result: [BackgroundWait] = []
        for (conversationId, raw) in object {
            guard isValidUUID(conversationId), let entry = raw as? [String: Any] else { continue }
            if let host = entry["hostId"] as? String, host != "local" { continue }
            guard let awaiting = entry["awaiting"] as? String, awaiting == "approval" || awaiting == "input" else { continue }
            guard let seenAt = (entry["seenAtMs"] as? NSNumber)?.doubleValue, seenAt.isFinite,
                  seenAt <= nowMs + staleFuture * 1000, nowMs - seenAt <= maximumAge * 1000 else { continue }
            let turnId = (entry["turnId"] as? String) ?? ""
            let meta = sessionMeta(home: home, conversationId: conversationId)
            let hook = hookSummary(records: records, conversationId: conversationId, around: seenAt / 1000)
            var title = sanitize(meta.title, limit: 80)
            if title.isEmpty { title = "会话 " + String(conversationId.prefix(8)) }
            let workspace = sanitize(meta.workspace, limit: 40)
            let action = hook?.action ?? (awaiting == "approval" ? "等待审批" : "等待输入")
            let summary = sanitize(hook?.summary ?? "", limit: 200)
            result.append(BackgroundWait(conversationId: conversationId, turnId: turnId, kind: awaiting,
                title: title, workspace: workspace, action: action, summary: summary, seenAtMs: seenAt))
        }
        return result.sorted { $0.conversationId < $1.conversationId }
    }

    static func sessionMeta(home: URL, conversationId: String) -> (title: String, workspace: String) {
        let url = home.appendingPathComponent(".grok/agent-host-daemon/sessions")
            .appendingPathComponent(conversationId).appendingPathComponent("meta.json")
        guard let data = try? Data(contentsOf: url),
              let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return ("", "") }
        let title = (object["title"] as? String) ?? ""
        var workspace = ""
        if let paths = object["workspacePaths"] as? [String], let first = paths.first, first != "/" {
            workspace = URL(fileURLWithPath: first).lastPathComponent
        }
        return (title, workspace)
    }

    static func spoolRecords(at url: URL) -> [HookRecord] {
        guard let data = try? Data(contentsOf: url), data.count <= 2 * 1024 * 1024,
              let text = String(data: data, encoding: .utf8) else { return [] }
        var records: [HookRecord] = []
        for line in text.split(whereSeparator: \.isNewline) {
            guard let lineData = line.data(using: .utf8),
                  let value = (try? JSONSerialization.jsonObject(with: lineData)) as? [String: Any],
                  let time = (value["time"] as? NSNumber)?.doubleValue, time.isFinite,
                  let event = value["event"] as? String,
                  let conversationId = value["conversation_id"] as? String else { continue }
            records.append(HookRecord(time: time, event: event, conversationId: conversationId,
                toolName: (value["tool_name"] as? String) ?? "", command: (value["command"] as? String) ?? "",
                mcpServer: (value["mcp_server_name"] as? String) ?? "", toolInput: value["tool_input"],
                cwd: (value["cwd"] as? String) ?? ""))
        }
        return records
    }

    static func inputObject(_ raw: Any?) -> [String: Any]? {
        if let dictionary = raw as? [String: Any] { return dictionary }
        if let text = raw as? String, let data = text.data(using: .utf8),
           let dictionary = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] { return dictionary }
        return nil
    }

    static func mcpDetail(_ input: [String: Any]?) -> String {
        guard let input else { return "" }
        for key in ["element", "description", "title", "label", "selector", "url", "method", "file_path", "path", "pattern", "query"] {
            if let value = input[key] as? String {
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return trimmed }
            }
        }
        return ""
    }

    static func hookSummary(records: [HookRecord], conversationId: String, around: Double) -> (action: String, summary: String)? {
        let window = records.filter { $0.conversationId == conversationId && $0.time >= around - 20 && $0.time <= around + 3 }
        guard !window.isEmpty else { return nil }
        let primary = window.filter { $0.event == "beforeShellExecution" || $0.event == "beforeMCPExecution" }
            .min { abs($0.time - around) < abs($1.time - around) }
            ?? window.min { abs($0.time - around) < abs($1.time - around) }
        guard let primary else { return nil }
        switch primary.event {
        case "beforeShellExecution":
            let command = sanitize(primary.command, limit: 180)
            if !command.isEmpty { return ("终端命令", command) }
        case "beforeMCPExecution":
            let tool = primary.toolName
            let detail = mcpDetail(inputObject(primary.toolInput))
            let suffix = detail.isEmpty ? "" : "：\(detail)"
            let server = primary.mcpServer.isEmpty ? "" : "（\(primary.mcpServer)）"
            if !tool.isEmpty { return ("MCP 调用", tool + server + suffix) }
        default:
            break
        }
        let toolName = primary.toolName
        let input = inputObject(primary.toolInput)
        if toolName == "Shell" {
            let command = sanitize((input?["command"] as? String) ?? primary.command, limit: 180)
            if !command.isEmpty { return ("终端命令", command) }
        } else if toolName.hasPrefix("MCP:") {
            let tool = String(toolName.dropFirst(4))
            let detail = mcpDetail(input)
            return ("MCP 调用", tool + (detail.isEmpty ? "" : "：\(detail)"))
        } else if ["Write", "Edit", "StrReplace", "MultiEdit", "Delete"].contains(toolName) {
            let path = (input?["file_path"] as? String) ?? (input?["path"] as? String) ?? ""
            let name = path.isEmpty ? "" : "：" + URL(fileURLWithPath: path).lastPathComponent
            return ("文件修改", toolName + name)
        } else if !toolName.isEmpty {
            return ("工具调用", toolName + (mcpDetail(input).isEmpty ? "" : "：" + mcpDetail(input)))
        }
        let command = sanitize(primary.command, limit: 180)
        return command.isEmpty ? nil : ("工具调用", command)
    }
}

/// One Ping Island notice per waiting conversation. Notices are withdrawn after `grace` seconds without the waiting
/// record (so transient file rewrites do not flicker) and replaced when the waiting action changes.
struct BackgroundNotifier {
    struct Active: Equatable {
        let token: UUID
        let key: String
        let lastSeen: TimeInterval
    }
    enum Action: Equatable {
        case notify(token: UUID, wait: BackgroundWait)
        case end(token: UUID)
    }
    static let grace: TimeInterval = 5
    private(set) var active: [String: Active] = [:]
    private(set) var notified = 0

    mutating func observe(_ waits: [BackgroundWait], enabled: Bool, now: TimeInterval,
                          makeToken: () -> UUID = { UUID() }) -> [Action] {
        guard enabled else { return withdrawAll() }
        var actions: [Action] = []
        let byId = Dictionary(waits.map { ($0.conversationId, $0) }, uniquingKeysWith: { _, last in last })
        for id in active.keys.sorted() where byId[id] == nil {
            if let entry = active[id], now - entry.lastSeen >= Self.grace {
                active[id] = nil
                actions.append(.end(token: entry.token))
            }
        }
        for wait in waits.sorted(by: { $0.conversationId < $1.conversationId }) {
            if let entry = active[wait.conversationId] {
                if entry.key == wait.key {
                    active[wait.conversationId] = Active(token: entry.token, key: entry.key, lastSeen: now)
                    continue
                }
                active[wait.conversationId] = nil
                actions.append(.end(token: entry.token))
            }
            let token = makeToken()
            active[wait.conversationId] = Active(token: token, key: wait.key, lastSeen: now)
            notified += 1
            actions.append(.notify(token: token, wait: wait))
        }
        return actions
    }

    mutating func withdrawAll() -> [Action] {
        var actions: [Action] = []
        for id in active.keys.sorted() {
            if let entry = active[id] {
                actions.append(.end(token: entry.token))
            }
        }
        active.removeAll()
        return actions
    }

    func token(for conversationId: String) -> UUID? { active[conversationId]?.token }
}

/// Cursor's Agents window lists conversations in its sidebar. When Ping Island asks to jump to a background
/// conversation, the bridge activates Cursor and presses the sidebar item whose label matches the conversation title.
/// Only an existing element that already carries AXPress is ever pressed; nothing is typed or synthesized.
enum ConversationSwitcher {
    static func normalize(_ value: String) -> String {
        var result = ""
        for character in value {
            if character.isWhitespace { continue }
            let scalars = character.unicodeScalars
            if scalars.allSatisfy({ CharacterSet.controlCharacters.contains($0) || $0.properties.generalCategory == .format }) { continue }
            result.append(character)
        }
        return result.lowercased()
    }

    /// Exact normalized equality scores highest; a truncated sidebar label that is a prefix of the full title (or vice
    /// versa) still matches when the common prefix is at least six characters; otherwise a ten-character prefix of the
    /// title must appear in the label.
    static func matchScore(label: String, title: String) -> Int {
        let l = normalize(label), t = normalize(title)
        guard !l.isEmpty, !t.isEmpty else { return 0 }
        if l == t { return 3 }
        guard l.count >= 6, t.count >= 6 else { return 0 }
        if l.hasPrefix(t) || t.hasPrefix(l) { return 2 }
        if t.count >= 10, l.contains(String(t.prefix(10))) { return 1 }
        return 0
    }

    static func findTarget(in window: AXUIElement, title: String, access: AXAccess,
                           maxNodes: Int = 5000, maxDepth: Int = 60, deadline: TimeInterval = 4) -> AXUIElement? {
        guard normalize(title).count >= 2 else { return nil }
        let started = RelayClock.now
        var visited = 0
        var best: (score: Int, depth: Int, element: AXUIElement)?
        func consider(_ element: AXUIElement, lineage: [AXUIElement]) -> Int {
            let role = access.text(element, kAXRoleAttribute)
            let roles = ["AXStaticText", "AXButton", "AXLink", "AXCell", "AXRow", "AXGroup", "AXHeading", "AXImage"]
            guard roles.contains(role) else { return 0 }
            var score = 0
            for attribute in [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute, kAXHelpAttribute] {
                let label = access.text(element, attribute)
                guard !label.isEmpty else { continue }
                score = max(score, matchScore(label: label, title: title))
            }
            guard score > 0 else { return 0 }
            var pressable: AXUIElement?
            for ancestor in ([element] + lineage.reversed()) {
                if access.hasPress(ancestor) { pressable = ancestor; break }
            }
            guard let pressable else { return score }
            if let current = best {
                if score > current.score || (score == current.score && lineage.count < current.depth) {
                    best = (score, lineage.count, pressable)
                }
            } else {
                best = (score, lineage.count, pressable)
            }
            return score
        }
        func walk(_ element: AXUIElement, lineage: [AXUIElement], depth: Int) {
            guard depth < maxDepth, visited < maxNodes, RelayClock.now < started + deadline else { return }
            if lineage.contains(where: { access.same($0, element) }) { return }
            visited += 1
            let score = consider(element, lineage: lineage)
            guard score < 3 else { return }
            let read = AXChildReader.children(ofType: AXUIElement.self, owner: element,
                attributes: { access.attributeNames(element) },
                read: { attribute in access.read(element, attribute) })
            guard read.failure == nil, read.contentsSelfAliases == 0 else { return }
            for child in read.elements where !access.same(child, element) {
                walk(child, lineage: lineage + [element], depth: depth + 1)
            }
        }
        walk(window, lineage: [], depth: 0)
        return best?.element
    }

    static func press(_ element: AXUIElement, perform: (AXUIElement, String) -> AXError = { AXUIElementPerformAction($0, $1 as CFString) }) -> AXError {
        perform(element, kAXPressAction)
    }
}
