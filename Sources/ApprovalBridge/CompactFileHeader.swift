import Foundation

/// Pinned to the observed Cursor deferred file-detail renderer, not generic button text.
enum CompactFileHeader {
    static let supportedVersion = "3.32.10"
    static let headerClasses: Set<String> = ["ui-19aaqeu", "ui-1yn0g08", "ui-1ypdohk"]
    static let pathClass = "ui-4b2ntj"

    struct Target {
        let action: String
        let path: String
        let headerIndex: Int
    }

    static func isHeader(_ node: Node) -> Bool {
        node.role == "AXButton" && headerClasses.isSubset(of: Set(node.classes)) &&
        !node.classes.contains("ui-button") && !node.classes.contains(FileApprovalProfile.settingsClass)
    }

    static func parse(_ nodes: [Node], cursorVersion: String?) -> Target? {
        guard cursorVersion == supportedVersion,
              !nodes.contains(where: { $0.classes.contains(FileApprovalProfile.line) || $0.classes.contains(FileApprovalProfile.actionClass) || $0.classes.contains(FileApprovalProfile.pathClass) }) else { return nil }
        let headers = nodes.indices.filter { isHeader(nodes[$0]) }
        guard headers.count == 1 else { return nil }
        let index = headers[0]
        let header = nodes[index]
        guard header.enabled, let descendants = header.boundedFlatten(maxNodes: 32, maxDepth: 12),
              !descendants.dropFirst().contains(where: {
                  !["AXGroup", "AXStaticText"].contains($0.role) || ($0.role == "AXGroup" && !$0.label.isEmpty)
              }),
              let action = ["Edit", "Write", "Create"].first(where: { header.label.hasPrefix($0 + " /") }) else { return nil }
        let path = String(header.label.dropFirst(action.count + 1))
        guard FileApprovalProfile.validAbsolutePath(path) else { return nil }
        let texts = descendants.dropFirst().filter { $0.role == "AXStaticText" }.map(\.label)
        if !texts.isEmpty {
            let matchesLabel = texts.joined() == header.label
            let splitActionPath = texts == [action, path]
            guard matchesLabel || splitActionPath else { return nil }
        }
        let pathNodes = descendants.dropFirst().filter { $0.classes.contains(pathClass) }
        guard pathNodes.count <= 1 else { return nil }
        if let pathNode = pathNodes.first {
            guard let subtree = pathNode.boundedFlatten(maxNodes: 16, maxDepth: 8) else { return nil }
            let value = subtree.filter { $0.role == "AXStaticText" }.map(\.label).joined()
            guard value == path else { return nil }
        }
        return Target(action: action, path: path, headerIndex: index)
    }

    static func diagnostics(_ nodes: [Node], cursorVersion: String?) -> [String: Int] {
        let headers = nodes.filter(isHeader)
        let children = headers.flatMap { Array(($0.boundedFlatten(maxNodes: 32, maxDepth: 12) ?? []).dropFirst()) }
        return ["version_supported": cursorVersion == supportedVersion ? 1 : 0,
                "header_buttons": headers.count,
                "header_enabled": headers.filter(\.enabled).count,
                "header_full_label": headers.filter { h in ["Edit /", "Write /", "Create /"].contains(where: h.label.hasPrefix) }.count,
                "header_static_texts": children.filter { $0.role == "AXStaticText" }.count,
                "header_labelled_groups": children.filter { $0.role == "AXGroup" && !$0.label.isEmpty }.count,
                "header_path_markers": children.filter { $0.classes.contains(pathClass) }.count,
                "parse_valid": parse(nodes, cursorVersion: cursorVersion) == nil ? 0 : 1]
    }
}
