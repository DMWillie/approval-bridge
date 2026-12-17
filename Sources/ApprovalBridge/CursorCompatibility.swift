import Foundation

enum CursorCompatibility {
    static let current = "3.34.23"
    static func nativeCard(_ version: String?) -> Bool {
        version == "3.32.25" || version == current
    }
    static func currentEnvelope(_ version: String?) -> Bool { version == current }

    static func diagnostic(_ root: Node, version: String?) -> [String: Any] {
        let family: String
        let supported: Bool
        if NativeSummaryProfile.isRoot(root.classes) {
            if ShellRowProfile.present(in: root) {
                family = "shell_risk_stack"; supported = currentEnvelope(version)
            } else if MCPApprovalProfile.present(in: root) {
                family = "mcp_risk_stack"; supported = currentEnvelope(version)
            } else {
                family = NativeFileProfile.hasFileSignals(root) ? "native_file" : "native_summary"
                supported = nativeCard(version)
            }
        } else if FileApprovalProfile.isRow(root.classes) && ShellRowProfile.present(in: root) {
            family = "legacy_shell_row"; supported = version == "3.32.24"
        } else if FileApprovalProfile.isRow(root.classes) && MCPApprovalProfile.present(in: root) {
            family = "legacy_mcp_row"; supported = version == "3.32.24"
        } else {
            family = "structural_or_unknown"; supported = true
        }
        return ["layout_family": family, "version_supported": supported,
                "current_candidate": version == current, "live_ui_verified": false]
    }
}
