import Foundation
import CryptoKit

enum NativeFileProfile {
    static let version = "3.32.25"
    static let settingsClasses: Set<String> = ["mg-jbqb8w", "mg-ng3xce", "mg-19aaqeu", "mg-7gh5u8", "mg-1ypdohk", "mg-ln7xf2", "mg-1ghz6dp", "mg-1717udv", "mg-ujl8zx", "mg-rys4gj"]
    static let warningSuffix = " You can change this behavior in Settings."

    static func isSettings(_ node: Node) -> Bool {
        ["AXLink", "AXButton"].contains(node.role) && settingsClasses.isSubset(of: Set(node.classes))
    }

    static func hasFileSignals(_ root: Node) -> Bool {
        guard let nodes = root.boundedFlatten(maxNodes: 160) else { return false }
        func startsFileAction(_ text: String) -> Bool { ApprovalText.startsFileAction(text) }
        return nodes.contains { node in
            if isSettings(node) || node.classes.contains(FileApprovalProfile.settingsClass) ||
               ApprovalText.containsFileWarning(node.label) ||
               startsFileAction(node.label) { return true }
            guard node.classes.contains(MCPApprovalProfile.line) || CompactFileHeader.isHeader(node),
                  let header = node.boundedFlatten(maxNodes: 80, maxDepth: 25) else { return false }
            return startsFileAction(header.filter { $0.children.isEmpty }.map(\.label).joined())
        }
    }

    static func literal(_ node: Node) -> String? {
        guard let nodes = node.boundedFlatten(maxNodes: 80, maxDepth: 25),
              nodes.allSatisfy({ ["AXGroup", "AXStaticText"].contains($0.role) }) else { return nil }
        if node.children.isEmpty {
            return node.role == "AXStaticText" ? node.label : (node.label.isEmpty ? "" : nil)
        }
        var parts: [String] = []
        for child in node.children {
            guard let part = literal(child) else { return nil }
            parts.append(part)
        }
        let value = parts.joined()
        guard value.utf8.count <= 8192, node.label.isEmpty || node.label.utf8.elementsEqual(value.utf8) else { return nil }
        return value
    }

    static func diagnostics(_ root: Node) -> [String: Any] {
        guard let nodes = root.boundedFlatten(maxNodes: 160, maxDepth: 30) else { return ["complete": false] }
        let headers = nodes.filter { $0.classes.contains(MCPApprovalProfile.line) || CompactFileHeader.isHeader($0) }
        let cards = nodes.filter { NativeSummaryProfile.cardClasses.isSubset(of: Set($0.classes)) }
        var headerText: String?
        if headers.count == 1 {
            var header = headers[0]
            header.role = header.children.isEmpty ? "AXStaticText" : "AXGroup"
            headerText = literal(header)
        }
        return ["complete": true, "headers": headers.count, "cards": cards.count,
            "settings": nodes.filter { isSettings($0) }.count,
            "risk_regions": nodes.filter { ShellRowProfile.riskClasses.isSubset(of: Set($0.classes)) }.count,
            "header_text_consistent": headerText != nil,
            "full_target_parsed": headerText.flatMap(ApprovalText.fileHeader) != nil,
            "card_label_present": cards.count == 1 && !cards[0].label.isEmpty,
            "card_label_equals_header": cards.count == 1 && headerText.map { cards[0].label.utf8.elementsEqual($0.utf8) } == true,
            "contains_raw_text": false]
    }

    static func match(_ root: Node, cursorVersion: String?) -> ApprovalMatch? {
        guard CursorCompatibility.nativeCard(cursorVersion), let flat = root.boundedFlatten(maxNodes: 160, maxDepth: 30),
              ShellRowProfile.riskStackClasses.isSubset(of: Set(root.classes)), hasFileSignals(root) else { return nil }
        let lines = flat.indices.filter { flat[$0].classes.contains(MCPApprovalProfile.line) || CompactFileHeader.isHeader(flat[$0]) }
        let settings = flat.indices.filter { isSettings(flat[$0]) }
        let risks = flat.indices.filter { ShellRowProfile.riskClasses.isSubset(of: Set(flat[$0].classes)) }
        guard lines.count == 1, settings.count == 1, risks.count == 1 else { return nil }
        let headerIndex = lines[0], settingsIndex = settings[0], riskIndex = risks[0]
        var header = flat[headerIndex]
        guard header.enabled, ["AXGroup", "AXStaticText", "AXButton"].contains(header.role),
              !header.classes.contains("ui-tool-call-line--clickable"),
              header.role != "AXButton" || CompactFileHeader.isHeader(header) else { return nil }
        let rawLabel = header.label
        header.role = header.children.isEmpty ? "AXStaticText" : "AXGroup"
        guard let joined = literal(header), let target = ApprovalText.fileHeader(joined),
              let kind = ApprovalText.fileKind(target.action) else { return nil }
        let action = target.action, path = target.path
        guard rawLabel.isEmpty || rawLabel.utf8.elementsEqual(joined.utf8) else { return nil }
        let setting = flat[settingsIndex]
        guard setting.enabled, setting.label.isEmpty || ApprovalText.button(setting.label) == "Settings" else { return nil }
        var settingText = setting
        settingText.role = setting.children.isEmpty ? "AXStaticText" : "AXGroup"
        guard let settingsLabel = literal(settingText), ApprovalText.button(settingsLabel) == "Settings" else { return nil }
        let cards = flat.indices.filter { NativeSummaryProfile.cardClasses.isSubset(of: Set(flat[$0].classes)) }
        guard cards.count == 1, let cardIndex = cards.first, cardIndex != headerIndex,
              flat[cardIndex].role == "AXGroup", flat[cardIndex].enabled,
              let layout = FlattenedMCPProfile.layout(root), layout[cardIndex].descendants.contains(headerIndex),
              flat[cardIndex].label.isEmpty || (CursorCompatibility.currentEnvelope(cursorVersion) && flat[cardIndex].label.utf8.elementsEqual(joined.utf8)) else { return nil }
        var cursor = 0
        func project(_ node: Node) -> Node {
            let index = cursor
            cursor += 1
            var projected = node
            projected.children = node.children.map(project)
            if index == cardIndex { projected.label = "" }
            if index == settingsIndex { projected.role = node.children.isEmpty ? "AXStaticText" : "AXGroup" }
            if index == headerIndex {
                projected.role = "AXGroup"
                if node.children.isEmpty { projected.role = "AXStaticText" }
            }
            return projected
        }
        var projected = project(root)
        guard cursor == flat.count else { return nil }
        let projectedFlat = projected.boundedFlatten()!
        guard let warning = literal(projectedFlat[riskIndex]) else { return nil }
        guard ApprovalText.warning(warning, kind: kind, complete: true, settingsLabel: settingsLabel),
              layout[riskIndex].descendants.contains(settingsIndex),
              !layout[headerIndex].descendants.contains(settingsIndex) else { return nil }
        // Projection preserves preorder indices; Settings and an optional file-detail header are never action targets.
        cursor = 0
        func markHeader(_ node: Node) -> Node {
            let index = cursor; cursor += 1
            var copy = node
            copy.children = node.children.map(markHeader)
            if index == headerIndex {
                copy.role = "AXGroup"
                if !copy.classes.contains(MCPApprovalProfile.line) { copy.classes.append(MCPApprovalProfile.line) }
            }
            return copy
        }
        guard !flat[headerIndex].children.isEmpty else { return nil }
        projected = markHeader(projected)
        guard let matched = NativeSummaryProfile.match(projected, cursorVersion: cursorVersion, permitsFileProjection: true),
              matched.approveIndex != settingsIndex, matched.rejectIndex != settingsIndex,
              matched.approveIndex != headerIndex, matched.rejectIndex != headerIndex else { return nil }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        guard let bytes = try? encoder.encode(root), bytes.count <= 256 * 1024 else { return nil }
        let hash = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        let content = "操作：\(action)\n文件（原生完整路径）：\(path)\n原生安全提示（原文）：\n\(warning)\n修改正文和差异未在此审批卡展示；请先在 Cursor 核对。仅允许或拒绝当前文件请求，不操作 Settings、不更改永久放行规则。"
        return ApprovalMatch(approveIndex: matched.approveIndex, rejectIndex: matched.rejectIndex,
            approveLabel: matched.approveLabel, rejectLabel: matched.rejectLabel, content: content,
            fingerprint: hash, kind: kind)
    }
}
