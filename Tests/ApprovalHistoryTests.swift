import Foundation

enum ApprovalHistoryTests {
    static func run() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("approval-history-test-" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(ApprovalHistory.fileName)
        let start = Date(timeIntervalSince1970: 1_800_000_000)

        Tests.check(ApprovalHistory.recent(at: url).isEmpty && ApprovalHistory.count(at: url) == 0, "missing history file reads as empty")

        let first = ApprovalHistory.record(event: "forwarded", kind: .terminal, at: url, now: start)
        let second = ApprovalHistory.record(event: "pressed", kind: .terminal, choice: .allow, at: url, now: start.addingTimeInterval(3))
        Tests.check(first?["event"] == "forwarded" && second?["choice"] == "allow" && second?["event"] == "pressed", "valid lifecycle entries are recorded")
        let recent = ApprovalHistory.recent(at: url)
        Tests.check(recent.count == 2 && recent[0]["event"] == "pressed" && recent[1]["event"] == "forwarded", "recent entries are returned newest first")
        Tests.check(ApprovalHistory.recent(at: url, limit: 1).count == 1, "recent limit is honored")
        let permissions = (try? FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? NSNumber)?.intValue
        Tests.check(permissions == 0o600, "history file is private to the user (0600)")

        // Only whitelisted values are accepted; anything else is refused before it reaches disk.
        Tests.check(ApprovalHistory.sanitize(event: "pressed", kind: .terminal, choice: nil) == nil, "pressed entry without a choice is rejected")
        Tests.check(ApprovalHistory.sanitize(event: "pressed", kind: .terminal, choice: .deny)?.keys.sorted() == ["choice", "event", "kind", "time"], "entries carry only whitelisted keys")
        Tests.check(ApprovalHistory.record(event: "executed", kind: .terminal, at: url, now: start) == nil && ApprovalHistory.count(at: url) == 2, "unknown event never reaches disk")
        Tests.check(ApprovalHistory.sanitize(event: "forwarded", kind: .mcp, choice: nil)?["kind"] == "mcp" && ApprovalKind.allCases.allSatisfy { ApprovalHistory.sanitize(event: "forwarded", kind: $0, choice: nil) != nil }, "every declared approval kind is accepted")
        Tests.check(ApprovalHistory.sanitize(event: "withdrawn", kind: .fileEdit, choice: nil)?.keys.sorted() == ["event", "kind", "time"], "withdrawal is recorded without any choice")
        Tests.check(ApprovalHistory.sanitize(event: "press_failed", kind: .nativeSummary, choice: .deny)?["choice"] == "deny", "failed native press keeps the requested choice")
        let encodedData = try JSONSerialization.data(withJSONObject: ApprovalHistory.sanitize(event: "pressed", kind: .terminal, choice: .allow, now: start)!)
        let encoded = String(decoding: encodedData, as: UTF8.self)
        for forbidden in ["RAW_AX_SAFE_TEST", "/Users/", "https://", "\n"] {
            Tests.check(!encoded.contains(forbidden) && !encoded.contains("command") && !encoded.contains("preview"), "history entry has no free-text field (\(forbidden))")
        }

        // Tampered or corrupted lines are dropped, never allowed to inject content.
        let noisy = "{\"time\":\"2026-01-01T00:00:00Z\",\"event\":\"pressed\",\"kind\":\"terminal\",\"choice\":\"allow\",\"text\":\"RAW_AX_SAFE_TEST\"}\nnot json\n{\"time\":\"bad\",\"event\":\"pressed\",\"kind\":\"terminal\",\"choice\":\"allow\"}\n{\"time\":\"2026-01-01T00:00:00Z\",\"event\":\"pressed\",\"kind\":\"terminal\"}\n{\"time\":\"2026-01-01T00:00:00Z\",\"event\":\"pressed\",\"kind\":\"terminal\",\"choice\":\"always\"}\n"
        try noisy.write(to: url, atomically: true, encoding: .utf8)
        let cleaned = ApprovalHistory.recent(at: url)
        let cleanedJSON = String(decoding: try JSONSerialization.data(withJSONObject: cleaned), as: UTF8.self)
        Tests.check(cleaned.count == 1 && cleaned[0]["choice"] == "allow" && !cleanedJSON.contains("RAW_AX_SAFE_TEST"), "tampered, malformed and incomplete history lines are dropped")

        // Capacity: at most 500 newest valid entries are kept.
        let capacityURL = directory.appendingPathComponent("capacity.jsonl")
        try? FileManager.default.removeItem(at: capacityURL)
        for index in 0..<(ApprovalHistory.capacity + 7) {
            ApprovalHistory.record(event: "forwarded", kind: .terminal, at: capacityURL, now: start.addingTimeInterval(Double(index)))
        }
        Tests.check(ApprovalHistory.count(at: capacityURL) == ApprovalHistory.capacity, "history keeps at most 500 entries")
        let oldest = ApprovalHistory.recent(at: capacityURL, limit: ApprovalHistory.capacity).last
        let expectedOldest = ISO8601DateFormatter().string(from: start.addingTimeInterval(7))
        Tests.check(oldest?["time"] == expectedOldest, "history rollover drops the oldest entries")
        Tests.check(ApprovalHistory.sanitize(event: "forwarded", kind: .terminal, choice: nil, now: start)?["time"] == ISO8601DateFormatter().string(from: start), "timestamps are ISO-8601 UTC")

        // Corrupt line at capacity boundary does not break trimming.
        try "garbage\n".write(to: capacityURL, atomically: false, encoding: .utf8)
        ApprovalHistory.record(event: "forwarded", kind: .terminal, at: capacityURL, now: start)
        Tests.check(ApprovalHistory.count(at: capacityURL) == 1, "unreadable history restarts cleanly instead of appending to garbage")
    }
}
