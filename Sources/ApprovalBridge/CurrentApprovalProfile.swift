import Foundation
import CryptoKit

enum CurrentApprovalProfile {
    struct Envelope {
        let nodes: [Node]
        let ranges: [Range<Int>]
        let shell: Int
        let card: Int
        let run: Int
        let skip: Int
        let risk: Int
    }

    static func envelope(_ root: Node, shell: Bool = false, approveLabels: Set<String> = ["Run"]) -> Envelope? {
        envelopeEvaluation(root, shell: shell, approveLabels: approveLabels).envelope
    }

    /// Shell cards may carry the two native menu triggers rendered by Cursor 3.34.23
    /// ("Shell command options" and the autorun-mode menu). They are never press targets.
    /// Summary cards may pass ["Run", "Allow"]: read-tool approvals use a fixed "Allow" caption.
    static func envelopeEvaluation(_ root: Node, shell: Bool = false, approveLabels: Set<String> = ["Run"]) -> (envelope: Envelope?, failure: String) {
        guard root.role == "AXGroup", root.enabled,
              ShellRowProfile.riskStackClasses.isSubset(of: Set(root.classes)) else { return (nil, "root") }
        let limit = shell ? ApprovalPolicy.maximumCardNodes : 800
        guard let items = FlattenedMCPProfile.layout(root, maxNodes: limit), items.count <= limit else { return (nil, "node_limit") }
        let nodes = items.map(\.node), ranges = items.map(\.descendants)
        let roles = ["AXGroup", "AXStaticText", "AXButton", "AXScrollArea", "AXImage"] + (shell ? ["AXPopUpButton"] : [])
        guard nodes.allSatisfy({ roles.contains($0.role) }) else { return (nil, "unsupported_role") }
        guard !nodes.contains(where: { FileApprovalProfile.isRow($0.classes) ||
                  $0.classes.contains(FileApprovalProfile.settingsClass) ||
                  $0.classes.contains("ui-shell-tool-call__output") }) else { return (nil, "foreign_region") }
        let stacks = nodes.indices.filter { ShellRowProfile.riskStackClasses.isSubset(of: Set(nodes[$0].classes)) }
        let shells = nodes.indices.filter { NativeSummaryProfile.shellClasses.isSubset(of: Set(nodes[$0].classes)) }
        let cards = nodes.indices.filter { NativeSummaryProfile.cardClasses.isSubset(of: Set(nodes[$0].classes)) }
        let risks = nodes.indices.filter { ShellRowProfile.riskClasses.isSubset(of: Set(nodes[$0].classes)) }
        let buttons = nodes.indices.filter { nodes[$0].role == "AXButton" }
        let run = buttons.filter { nodes[$0].classes.contains(shell ? CardProfiles.run : "ui-button") && (shell ? ["Run"] : approveLabels).contains(ApprovalPolicy.buttonLabel(nodes[$0].label)) }
        let skip = buttons.filter { nodes[$0].classes.contains(shell ? CardProfiles.skip : "ui-button") && ApprovalPolicy.buttonLabel(nodes[$0].label) == "Skip" }
        guard stacks == [0] else { return (nil, "risk_stack_boundary") }
        guard shells.count == 1 else { return (nil, "card_shell_count") }
        guard risks.count == 1 else { return (nil, "risk_region_count") }
        guard buttons.count == 2 else { return (nil, "button_count") }
        guard run.count == 1, skip.count == 1, run[0] != skip[0] else { return (nil, "run_skip_pair") }
        guard nodes[run[0]].enabled, nodes[skip[0]].enabled,
              nodes[run[0]].children.isEmpty, nodes[skip[0]].children.isEmpty else { return (nil, "run_skip_state") }
        let body: Int
        if shell {
            let bodies = nodes.indices.filter { nodes[$0].classes.contains(CardProfiles.shellRoot) && nodes[$0].classes.contains(CardProfiles.pending) }
            guard bodies.count <= 1, cards.count <= 1 else { return (nil, "card_body_count") }
            body = bodies.first ?? shells[0]
        } else {
            guard cards.count == 1 else { return (nil, "card_body_count") }
            body = cards[0]
        }
        let shellIndex = shells[0], risk = risks[0]
        guard ranges[shellIndex].contains(body), ranges[body].contains(run[0]), ranges[body].contains(skip[0]),
              !ranges[shellIndex].contains(risk), risk > max(run[0], skip[0]) else { return (nil, "region_order") }
        let footers = nodes.indices.filter { nodes[$0].classes.contains(MCPApprovalProfile.footer) }
        guard footers.count <= 1 else { return (nil, "footer_count") }
        if let footer = footers.first {
            guard ranges[body].contains(footer), ranges[footer].contains(run[0]), ranges[footer].contains(skip[0]) else { return (nil, "footer_placement") }
        } else {
            func parent(_ index: Int) -> Int? { nodes.indices.prefix(index).reversed().first { ranges[$0].contains(index) } }
            guard parent(run[0]) == parent(skip[0]), let owner = parent(run[0]), ranges[body].contains(owner) else { return (nil, "run_skip_parent") }
        }
        return (Envelope(nodes: nodes, ranges: ranges, shell: shellIndex, card: body, run: run[0], skip: skip[0], risk: risk), "none")
    }

    static func pressable(_ node: Node) -> Bool {
        node.sourceFields?["actions"]?.split(separator: ",").contains("AXPress") == true
    }

    /// Non-shell current cards keep the original rule: no non-button group or menu may be pressable.
    static func containsPressableControl(_ root: Node) -> Bool {
        guard let nodes = root.boundedFlatten(maxNodes: ApprovalPolicy.maximumCardNodes) else { return true }
        return nodes.contains { ["AXGroup", "AXPopUpButton"].contains($0.role) && pressable($0) }
    }

    static func emptyOutside(_ e: Envelope, regions: [Int]) -> Bool {
        let excluded = (regions + [e.run, e.skip]).map { e.ranges[$0] }
        return e.nodes.indices.allSatisfy { index in
            if excluded.contains(where: { $0.contains(index) }) { return true }
            let node = e.nodes[index]
            return ["AXGroup", "AXScrollArea"].contains(node.role) && node.label.isEmpty
        }
    }

    static func result(_ root: Node, _ e: Envelope, content: String, kind: ApprovalKind) -> ApprovalMatch? {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        guard let bytes = try? encoder.encode(root), bytes.count <= 256 * 1024 else { return nil }
        return ApprovalMatch(approveIndex: e.run, rejectIndex: e.skip,
            approveLabel: e.nodes[e.run].label, rejectLabel: e.nodes[e.skip].label, content: content,
            fingerprint: SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined(), kind: kind)
    }

    static func mcp(_ root: Node, cursorVersion: String?) -> ApprovalMatch? { mcpEvaluation(root, cursorVersion: cursorVersion).match }

    /// Agents window (3.35.11) names the approval card with `${action} ${providerIdentifier}/${toolName}` (`_0e` in the
    /// renderer) while the visible header shows `${action} ${tool} in ${server}`. The provider identifier is not visible,
    /// so it is accepted only in that exact form, with the same action word and the same tool as the visible header,
    /// and is then forwarded verbatim so the user sees everything the native card carries.
    static func mcpCardName(_ label: String, action: String, tool: String) -> (provider: String, tool: String)? {
        let prefix = action + " "
        guard !action.isEmpty, label.hasPrefix(prefix), label.utf8.count <= 300 else { return nil }
        let rest = String(label.dropFirst(prefix.count))
        guard let slash = rest.lastIndex(of: "/") else { return nil }
        let provider = String(rest[..<slash]), named = String(rest[rest.index(after: slash)...])
        guard named == tool, !provider.isEmpty, provider.utf8.count <= 128,
              provider.range(of: "^[A-Za-z0-9_][A-Za-z0-9_.:@/-]*$", options: .regularExpression) != nil else { return nil }
        return (provider, named)
    }

    static func mcpEvaluation(_ root: Node, cursorVersion: String?) -> (match: ApprovalMatch?, failure: String) {
        guard CursorCompatibility.currentEnvelope(cursorVersion) else { return (nil, "version") }
        let evaluated = envelopeEvaluation(root)
        guard let e = evaluated.envelope else { return (nil, "envelope_" + evaluated.failure) }
        guard !e.nodes.contains(where: { $0.classes.contains(where: { $0.hasPrefix("ui-shell-tool-call") }) }) else { return (nil, "shell_region") }
        let headers = e.nodes.indices.filter { e.nodes[$0].classes.contains(MCPApprovalProfile.line) }
        let codes = e.nodes.indices.filter { e.nodes[$0].classes.contains(MCPApprovalProfile.code) }
        guard headers.count == 1 else { return (nil, "header_count") }
        guard codes.count == 1 else { return (nil, "parameter_block_count") }
        let header = headers[0], code = codes[0]
        guard e.ranges[e.card].contains(header), e.ranges[e.card].contains(code) else { return (nil, "region_outside_card") }
        guard !e.nodes[header].classes.contains("ui-tool-call-line--clickable") else { return (nil, "header_clickable") }
        guard e.ranges[header].upperBound <= code, e.ranges[code].upperBound <= min(e.run, e.skip) else { return (nil, "region_order") }
        guard let identity = FlattenedMCPProfile.header(e.nodes[header]) else { return (nil, "header_identity") }
        guard let args = MCPApprovalProfile.text(e.nodes[code]), !args.isEmpty, args.utf8.count <= MCPApprovalProfile.limit,
              let bytes = args.data(using: .utf8),
              let object = (try? JSONSerialization.jsonObject(with: bytes)) as? [String: Any], !object.isEmpty else { return (nil, "parameters") }
        guard let risk = NativeSummaryProfile.text(e.nodes[e.risk]), !risk.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return (nil, "risk_text") }
        let strong = e.nodes.indices.filter { e.nodes[$0].classes.contains(MCPApprovalProfile.strong) }
        guard strong.count <= 1 else { return (nil, "tool_marker_count") }
        if let index = strong.first {
            guard e.ranges[header].contains(index), MCPApprovalProfile.text(e.nodes[index]) == identity.tool else { return (nil, "tool_marker_mismatch") }
        }
        let headerText = MCPApprovalProfile.text(e.nodes[header]) ?? ""
        let action = e.nodes[header].boundedFlatten(maxNodes: 80, maxDepth: 15)?
            .first(where: { $0.role == "AXStaticText" && $0.children.isEmpty })?.label
            .trimmingCharacters(in: .whitespaces) ?? ""
        var cardName: String?
        let excluded = [header, code, e.risk, e.run, e.skip].map { e.ranges[$0] }
        for index in e.nodes.indices where !excluded.contains(where: { $0.contains(index) }) {
            let node = e.nodes[index]
            guard ["AXGroup", "AXScrollArea"].contains(node.role) else { return (nil, "unexpected_node") }
            if node.label.isEmpty { continue }
            guard index == e.card else { return (nil, "container_label") }
            if collapsed(node.label) == collapsed(headerText) { continue }
            guard mcpCardName(node.label, action: action, tool: identity.tool) != nil else { return (nil, "card_name") }
            cardName = node.label
        }
        var content = "原生显示服务：\(identity.server)\n原生显示工具：\(identity.tool)\n"
        if let cardName { content += "原生卡片无障碍名称（含界面未显示的提供方标识，原文）：\(cardName)\n" }
        content += "完整可见参数（原文）：\n\(args)\n原生风险说明（原文片段分行保留）：\n\(risk)\n仅响应当前同一张原生卡，不持久放行；显示名不是后端请求 ID。"
        guard let match = result(root, e, content: content, kind: .mcp) else { return (nil, "fingerprint_limit") }
        return (match, "none")
    }

    static func shell(_ root: Node, cursorVersion: String?) -> ApprovalMatch? { shellEvaluation(root, cursorVersion: cursorVersion).match }

    private static func collapsed(_ value: String) -> String {
        value.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// Cursor 3.34.23 `ShellToolCallView` pending card, verified against the installed renderer and a live AX capture:
    /// body[aria-labelledby=header] > card > { header row, header-actions menu, command code, mode menu, Skip, Run }.
    /// Every visible text is either forwarded verbatim (header, command, mode label, risk) or rejected.
    /// Menu triggers and their click-forwarding wrappers are tolerated only as leaf-only control islands; they are
    /// never press targets. Each rejection carries a named reason for live diagnostics.
    static func shellEvaluation(_ root: Node, cursorVersion: String?) -> (match: ApprovalMatch?, failure: String) {
        guard CursorCompatibility.currentEnvelope(cursorVersion) else { return (nil, "version") }
        let evaluated = envelopeEvaluation(root, shell: true)
        guard let e = evaluated.envelope else { return (nil, "envelope_" + evaluated.failure) }
        guard !e.nodes.contains(where: { $0.classes.contains(MCPApprovalProfile.code) }) else { return (nil, "mcp_code_region") }
        let codes = e.nodes.indices.filter { ShellRowProfile.commandClasses.isSubset(of: Set(e.nodes[$0].classes)) }
        guard codes.count == 1, let code = codes.first else { return (nil, "command_region_count") }
        guard e.ranges[e.card].contains(code), e.ranges[code].upperBound <= min(e.run, e.skip) else { return (nil, "command_region_order") }
        let codeLeaves = e.ranges[code].filter { e.nodes[$0].children.isEmpty }
        guard codeLeaves.allSatisfy({ e.nodes[$0].role == "AXStaticText" && !e.nodes[$0].label.isEmpty }) else { return (nil, "command_token_unreadable") }
        guard let rendered = ShellRowProfile.literal(e.nodes[code]), rendered.hasPrefix("$ ") else { return (nil, "command_literal") }
        guard let risk = NativeSummaryProfile.text(e.nodes[e.risk]), !risk.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return (nil, "risk_text") }
        func parent(_ index: Int) -> Int? { e.nodes.indices.prefix(index).reversed().first { e.ranges[$0].contains(index) && $0 != index } }
        func within(_ index: Int, _ region: Int) -> Bool { e.ranges[region].contains(index) }

        let popups = e.nodes.indices.filter { e.nodes[$0].role == "AXPopUpButton" }
        guard popups.count <= 2 else { return (nil, "menu_trigger_count") }
        for popup in popups {
            guard e.nodes[popup].children.isEmpty, within(popup, e.card), !within(popup, code), !within(popup, e.risk) else { return (nil, "menu_trigger_placement") }
        }
        var modeLabels: [String] = []
        for popup in popups where popup > code {
            guard popup < min(e.run, e.skip) else { return (nil, "menu_trigger_placement") }
            let label = e.nodes[popup].label.trimmingCharacters(in: .whitespacesAndNewlines)
            if !label.isEmpty { modeLabels.append(label) }
        }
        guard modeLabels.count <= 1 else { return (nil, "mode_label_count") }

        for index in e.nodes.indices where pressable(e.nodes[index]) && ![e.run, e.skip].contains(index) {
            if e.nodes[index].role == "AXPopUpButton" { continue }
            let inner = e.ranges[index].dropFirst()
            guard e.nodes[index].role == "AXGroup", e.nodes[index].label.isEmpty, within(index, e.card),
                  !within(index, code), !within(index, e.risk),
                  inner.contains(where: { e.nodes[$0].role == "AXPopUpButton" }),
                  inner.allSatisfy({ (e.nodes[$0].role == "AXGroup" && e.nodes[$0].label.isEmpty && !pressable(e.nodes[$0])) || e.nodes[$0].role == "AXPopUpButton" })
            else { return (nil, "pressable_container") }
        }

        let outsideTexts = e.nodes.indices.filter {
            e.nodes[$0].role == "AXStaticText" && !within($0, code) && !within($0, e.risk)
        }
        var header: Int?
        var headerText = ""
        if let first = outsideTexts.first {
            guard let candidate = parent(first), e.nodes[candidate].role == "AXGroup", within(candidate, e.card),
                  candidate != e.card, e.ranges[candidate].upperBound <= code,
                  outsideTexts.allSatisfy({ within($0, candidate) }),
                  e.ranges[candidate].allSatisfy({ ["AXGroup", "AXStaticText", "AXImage"].contains(e.nodes[$0].role) && !pressable(e.nodes[$0]) }),
                  let text = NativeSummaryProfile.text(e.nodes[candidate]), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { return (nil, "header_region") }
            header = candidate
            headerText = text
        }
        let headerLeaves = header.map { h in e.ranges[h].filter { e.nodes[$0].role == "AXStaticText" }.map { e.nodes[$0].label } } ?? []
        let acceptedNames = Set([headerLeaves.joined(), headerLeaves.joined(separator: " "), headerText].map(collapsed)).subtracting([""])

        let regions = [code, e.risk, e.run, e.skip] + (header.map { [$0] } ?? []) + popups
        for index in e.nodes.indices where !regions.contains(where: { within(index, $0) }) {
            let node = e.nodes[index]
            guard ["AXGroup", "AXScrollArea", "AXImage"].contains(node.role) else { return (nil, "unexpected_node") }
            if node.label.isEmpty { continue }
            guard index == e.card, acceptedNames.contains(collapsed(node.label)) else { return (nil, "container_label") }
        }
        let command = String(rendered.dropFirst(2))
        guard !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return (nil, "command_empty") }
        guard command.utf8.count <= 16000, !command.contains("\0"), !command.contains("…") else { return (nil, "command_limits") }
        var content = "原生终端审批 · 仅本次\n"
        if !headerText.isEmpty { content += "原生卡片标题（原文）：\n\(headerText)\n" }
        content += "完整可见命令（原文）：\n\(command)\n"
        if let mode = modeLabels.first { content += "原生执行模式（只读展示，桥接不会更改）：\(mode)\n" }
        content += "原生风险说明（原文）：\n\(risk)\n仅响应当前同一张卡片，不更改执行模式。"
        guard let match = result(root, e, content: content, kind: .terminal) else { return (nil, "fingerprint_limit") }
        return (match, "none")
    }
}
