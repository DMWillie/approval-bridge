import Foundation

enum CursorCompatibility {
    /// Newest verified renderer; kept for status/diagnostic output.
    static let current = "3.35.11"
    /// Renderers whose full risk-stack envelope (shell, MCP, summary, file, Agents tray/transcript) was checked
    /// against the installed bundle. 3.35.11 keeps every class the current profiles depend on.
    static let currentVersions: Set<String> = ["3.34.23", "3.35.11"]

    static func nativeCard(_ version: String?) -> Bool {
        version == "3.32.25" || currentEnvelope(version)
    }
    static func currentEnvelope(_ version: String?) -> Bool { version.map { currentVersions.contains($0) } ?? false }

    /// Prefix used when the bundle on disk changed after the running process launched (auto-update installed but
    /// Cursor not restarted). Such a version is never treated as verified.
    static let updatedNotRestartedPrefix = "updated-not-restarted:"

    /// Reads CFBundleShortVersionString straight from Contents/Info.plist on every call. `Bundle(url:)` caches its
    /// info dictionary for the lifetime of this process, so after a Cursor auto-update it kept reporting the old
    /// version and silently applied old-version rules to the new renderer.
    static func bundleVersion(bundleURL: URL, launchDate: Date?, fileManager: FileManager = .default) -> String? {
        let plist = bundleURL.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: plist),
              let object = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let info = object as? [String: Any],
              let version = info["CFBundleShortVersionString"] as? String,
              !version.isEmpty, version.count <= 64 else { return nil }
        if let launchDate,
           let modified = (try? fileManager.attributesOfItem(atPath: plist.path))?[.modificationDate] as? Date,
           modified > launchDate.addingTimeInterval(2) {
            return updatedNotRestartedPrefix + version
        }
        return version
    }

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
                "current_candidate": currentEnvelope(version), "live_ui_verified": false]
    }
}
