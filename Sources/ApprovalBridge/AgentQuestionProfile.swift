import Foundation
import CryptoKit

/// Cursor Agents window questionnaire tray (molten `data-tray="questionnaire"`, verified against the installed
/// 3.35.11 renderer and a live AX capture): tray root > header title + Minimize > steps (prompt text + lettered option
/// checkboxes + "Other..." option) > footer Skip (secondary) and Continue/Next (primary, disabled until answered).
/// This is not an approval. The bridge never presses anything in it; it only shows a notice in Ping Island and, when the
/// user clicks that notice, brings the same Cursor window forward and scrolls the tray into view.
enum AgentQuestionProfile {
    struct Snapshot: Equatable {
        let text: String
        let optionCount: Int
        let key: String
    }

    static let primaryLabels: Set<String> = ["Continue", "Next", "继续", "下一步"]
    static let approvalLabels: Set<String> = ["Run", "Allow", "Allow once", "Always Run", "Always allow", "Always Allow", "Deny", "Reject"]
    static let previewLimit = 600

    static func evaluate(_ root: Node, cursorVersion: String?) -> (snapshot: Snapshot?, failure: String) {
        guard CursorCompatibility.currentEnvelope(cursorVersion) else { return (nil, "version") }
        guard root.role == "AXGroup", AgentTrayProfile.isRoot(root.classes) else { return (nil, "root") }
        guard let nodes = root.boundedFlatten(maxNodes: 400, maxDepth: 30) else { return (nil, "node_limit") }
        guard !nodes.dropFirst().contains(where: { AgentTrayProfile.isRoot($0.classes) }) else { return (nil, "nested_tray") }
        let uiButtons = nodes.filter { $0.role == "AXButton" && $0.classes.contains("ui-button") }
        let labels = uiButtons.map { ApprovalPolicy.visibleButtonLabel($0.label) }
        guard !labels.contains(where: { approvalLabels.contains($0) }),
              !nodes.contains(where: { $0.role == "AXButton" && approvalLabels.contains(ApprovalPolicy.visibleButtonLabel($0.label)) }) else {
            return (nil, "approval_button")
        }
        guard labels.filter({ $0 == "Skip" }).count == 1 else { return (nil, "skip_count") }
        guard labels.filter({ primaryLabels.contains($0) }).count == 1 else { return (nil, "primary_count") }
        let options = nodes.filter { ["AXCheckBox", "AXRadioButton"].contains($0.role) }
        guard !options.isEmpty, options.count <= 40 else { return (nil, "option_count") }
        let texts = nodes.filter { $0.role == "AXStaticText" }
            .map { $0.label.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !texts.isEmpty else { return (nil, "no_text") }
        // The first text is the tray header ("Question", "Questions from …"); the prompt follows it.
        let prompt = texts.count > 1 ? Array(texts.dropFirst()) : texts
        var text = prompt.joined(separator: "\n").replacingOccurrences(of: "\0", with: "")
        if text.count > previewLimit { text = String(text.prefix(previewLimit - 1)) + "…" }
        let digest = SHA256.hash(data: Data((texts.joined(separator: "\u{1F}") + "\u{1E}\(options.count)").utf8))
        let key = digest.map { String(format: "%02x", $0) }.joined()
        return (Snapshot(text: text, optionCount: options.count, key: key), "none")
    }
}

/// Link that Ping Island opens when the user clicks a question notice. Only `<scheme>://focus?q=<UUID>` is accepted.
enum QuestionLink {
    static func scheme(bundle: Bundle = .main) -> String? {
        guard let types = bundle.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] else { return nil }
        return types.lazy.compactMap { ($0["CFBundleURLSchemes"] as? [String])?.first }.first
    }

    static func url(scheme: String, token: UUID) -> String { "\(scheme)://focus?q=\(token.uuidString)" }

    static func token(from url: URL, scheme: String) -> UUID? {
        guard url.scheme?.lowercased() == scheme.lowercased(), url.host == "focus",
              url.path.isEmpty || url.path == "/", url.user == nil, url.password == nil, url.fragment == nil,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.queryItems, items.count == 1, items[0].name == "q",
              let value = items[0].value else { return nil }
        return UUID(uuidString: value)
    }
}

/// Pure state machine for question notices: one notice per distinct question, withdrawn after it has been absent for
/// `grace` seconds (re-renders and transient incomplete scans must not make the notice flicker).
struct QuestionNotifier {
    enum Action: Equatable {
        case notify(token: UUID, key: String)
        case end(token: UUID)
    }
    static let grace: TimeInterval = 5
    private(set) var token: UUID?
    private(set) var key: String?
    private var lastSeen: TimeInterval = 0
    private(set) var notified = 0

    mutating func observe(key observed: String?, enabled: Bool, now: TimeInterval, makeToken: () -> UUID = UUID.init) -> [Action] {
        var actions: [Action] = []
        guard enabled else { return withdraw() }
        if let observed {
            if observed == key { lastSeen = now; return [] }
            actions += withdraw()
            let next = makeToken()
            token = next
            key = observed
            lastSeen = now
            notified += 1
            actions.append(.notify(token: next, key: observed))
            return actions
        }
        if token != nil, now - lastSeen >= Self.grace { actions += withdraw() }
        return actions
    }

    mutating func withdraw() -> [Action] {
        guard let current = token else { return [] }
        token = nil
        key = nil
        return [.end(token: current)]
    }
}
