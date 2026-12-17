import Foundation

/// Append-only, privacy-reduced approval history stored next to the status file.
/// Only whitelisted keys and whitelisted values are ever written: timestamps, lifecycle events,
/// card kinds, allow/deny choices and native action results. Commands, file paths, MCP arguments,
/// approval texts, window titles and request identifiers are never accepted.
enum ApprovalHistory {
    static let capacity = 500
    static let recentLimit = 8
    static let fileName = "approval-history.jsonl"

    static let events: Set<String> = ["forwarded", "withdrawn", "pressed", "press_failed", "not_pressed"]
    static let kinds: Set<String> = Set(ApprovalKind.allCases.map(\.rawValue))
    static let choices: Set<String> = ["allow", "deny"]
    private static let allowedKeys: Set<String> = ["time", "event", "kind", "choice"]

    private static func timestamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    /// Returns only the permitted fields of an entry, or nil when required fields are missing or unknown.
    static func sanitize(event: String, kind: ApprovalKind, choice: RelayAction?, now: Date = Date()) -> [String: String]? {
        guard events.contains(event), kinds.contains(kind.rawValue) else { return nil }
        if event == "pressed" || event == "press_failed" || event == "not_pressed" {
            guard choice != nil else { return nil }
        }
        var entry = ["time": timestamp(now), "event": event, "kind": kind.rawValue]
        if let choice {
            let name = choice == .allow ? "allow" : "deny"
            guard choices.contains(name) else { return nil }
            entry["choice"] = name
        }
        return entry
    }

    private static func readEntries(_ url: URL) -> [[String: String]] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { line in
            guard let data = line.data(using: .utf8),
                  let raw = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
            var entry: [String: String] = [:]
            for (key, value) in raw where allowedKeys.contains(key) {
                guard let text = value as? String else { return nil }
                switch key {
                case "event": guard events.contains(text) else { return nil }
                case "kind": guard kinds.contains(text) else { return nil }
                case "choice": guard choices.contains(text) else { return nil }
                case "time": guard ISO8601DateFormatter().date(from: text) != nil else { return nil }
                default: return nil
                }
                entry[key] = text
            }
            guard entry["time"] != nil, let event = entry["event"], let kind = entry["kind"],
                  events.contains(event), kinds.contains(kind) else { return nil }
            if event == "pressed" || event == "press_failed" || event == "not_pressed" {
                guard entry["choice"] != nil else { return nil }
            }
            return entry
        }
    }

    private static func write(_ entries: [[String: String]], to url: URL) throws {
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var lines = ""
        for entry in entries {
            guard let data = try? encoder.encode(entry), let line = String(data: data, encoding: .utf8) else { continue }
            lines += line + "\n"
        }
        try Data(lines.utf8).write(to: url, options: [.atomic])
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    /// Appends one sanitized entry, keeping at most `capacity` newest valid entries.
    @discardableResult
    static func record(event: String, kind: ApprovalKind, choice: RelayAction? = nil, at url: URL, now: Date = Date()) -> [String: String]? {
        guard let entry = sanitize(event: event, kind: kind, choice: choice, now: now) else { return nil }
        var entries = readEntries(url)
        entries.append(entry)
        if entries.count > capacity { entries.removeFirst(entries.count - capacity) }
        try? write(entries, to: url)
        return entry
    }

    /// Newest valid entries first, for the status file and diagnostics.
    static func recent(at url: URL, limit: Int = recentLimit) -> [[String: String]] {
        Array(readEntries(url).suffix(max(0, limit)).reversed())
    }

    static func count(at url: URL) -> Int { readEntries(url).count }
}
