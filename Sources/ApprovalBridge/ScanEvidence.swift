import Foundation
import ApplicationServices

/// Fixed-vocabulary observations only. No titles, paths, commands, URLs, hashes or identifiers.
final class ScanEvidence {
    private static let roles: Set<String> = ["AXButton", "AXLink", "AXGroup", "AXStaticText", "AXTextArea", "AXWebArea", "AXWindow", "AXMenuItem", "AXPopUpButton"]
    private static let markers: Set<String> = [
        "ui-shell-tool-call", "ui-shell-tool-call--pending", "ui-shell-tool-call__run-btn", "ui-shell-tool-call__skip-btn",
        "ui-tool-call-card", "ui-tool-call-card__body", "ui-button", "composer-react-virtual-plane-row",
        "virtualized-composer-messages-row", "composer-approval-guard-setting-link", "agent-panel",
        "monaco-workbench", "ui-tool-call-line", "ui-tool-call-line-action", "ui-tool-call-line-details",
        "agent-transcript-mcp-tool-call__code", "ui-tool-call-line-detail-strong", "ui-transcript-card-footer", "ui-tray"
    ]
    private static let fields: Set<String> = [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute]
    private(set) var counts: [String: Int] = [:]
    private var rawKinds: [AXUIElement: [String: String]] = [:]
    private var rows: [AXUIElement: [String: Any]] = [:]
    private var order: [AXUIElement] = []

    func reset() { counts = [:]; rawKinds = [:]; rows = [:]; order = [] }
    private func count(_ key: String) { counts[key, default: 0] += 1 }

    static func kind(_ value: String) -> String {
        guard value.count <= 256 else { return "other" }
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return "empty" }
        let normalized = ApprovalPolicy.buttonLabel(value)
        switch normalized {
        case "Run", "运行": return "run"
        case "Skip", "跳过": return "skip"
        case "Allow", "Allow once", "Allow Once", "允许", "允许一次": return "allow"
        case "Deny", "Reject", "拒绝": return "deny"
        case "Settings", "设置": return "settings"
        default: return "other"
        }
    }

    func recordRead(_ node: AXUIElement, attribute: String, error: AXError, value: CFTypeRef?) {
        guard Self.fields.contains(attribute) else { return }
        let classification: String
        if error != .success { classification = "unavailable" }
        else if let text = value as? String { classification = Self.kind(text) }
        else { classification = "non_string" }
        count("source:" + attribute + ":" + classification)
        guard rawKinds.count < 10000 || rawKinds[node] != nil else { return }
        rawKinds[node, default: [:]][attribute] = classification
    }

    func observe(_ node: AXUIElement, role: String, classes: [String], window: Int, depth: Int, childCount: Int) {
        for marker in Set(classes).intersection(Self.markers) { count("marker:" + marker) }
        let exactMarkers = classes.filter { Self.markers.contains($0) }.sorted()
        let hasControls = ["AXButton", "AXLink", "AXMenuItem", "AXPopUpButton"].contains(role)
        guard hasControls || !exactMarkers.isEmpty else { return }
        if rows[node] == nil {
            guard order.count < 300 else { count("trace_entries_dropped"); return }
            order.append(node)
        }
        rows[node] = ["role": Self.roles.contains(role) ? role : "other", "window": window,
                      "depth": depth, "children": childCount, "markers": exactMarkers]
    }

    static func cardShape(_ root: Node) -> [String: Any] {
        guard root.boundedFlatten(maxNodes: 400, maxDepth: 30) != nil else {
            return ["complete": false, "failure": "diagnostic_shape_limit"]
        }
        var outline: [[String: Any]] = []
        func visit(_ node: Node, parent: Int, depth: Int) {
            let index = outline.count
            let classes = Set(node.classes)
            var row: [String: Any] = [
                "index": index, "parent": parent, "depth": depth, "children": node.children.count,
                "role": roles.contains(node.role) || node.role == "AXImage" || node.role == "AXScrollArea" ? node.role : "other",
                "markers": node.classes.filter { markers.contains($0) }.sorted(),
                "enabled": node.enabled, "label_kind": kind(node.label),
                "running_leaf": node.children.isEmpty && node.label.trimmingCharacters(in: .whitespacesAndNewlines) == "Running",
                "in_separator_leaf": node.children.isEmpty && node.label.trimmingCharacters(in: .whitespacesAndNewlines) == "in",
                "risk_stack": ShellRowProfile.riskStackClasses.isSubset(of: classes),
                "risk_region": ShellRowProfile.riskClasses.isSubset(of: classes),
                "card_shell": Set(["ui-11gwrf7", "ui-1n2onr6"]).isSubset(of: classes)
            ]
            if classes.contains(MCPApprovalProfile.line) {
                row["header_parseable"] = FlattenedMCPProfile.header(node) != nil
            }
            if classes.contains(MCPApprovalProfile.code) {
                let text = MCPApprovalProfile.text(node)
                row["parameter_text_complete"] = text != nil
                row["nonempty_json_object"] = text?.data(using: .utf8).flatMap {
                    (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any]
                }.map { !$0.isEmpty } ?? false
            }
            outline.append(row)
            for child in node.children { visit(child, parent: index, depth: depth + 1) }
        }
        visit(root, parent: -1, depth: 0)
        return ["complete": true, "nodes": outline, "contains_raw_text": false, "contains_paths_or_urls": false]
    }

    var snapshot: [String: Any] {
        let traces = order.compactMap { node -> [String: Any]? in
            guard var row = rows[node] else { return nil }
            row["label_sources"] = rawKinds[node] ?? [:]
            return row
        }
        return ["schema": 1, "counters": counts, "control_trace": traces,
                "contains_raw_text": false, "contains_paths_or_urls": false]
    }
}
