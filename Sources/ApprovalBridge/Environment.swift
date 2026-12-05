import Cocoa
import Security

/// Local-only storage; no paths or preferences from the development prototype are reused.
enum BridgeEnvironment {
    static let identifier = "org.approvalbridge.desktop"
    static let version = "0.3.0"
    static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ApprovalBridge", isDirectory: true)
    }
    static var statusURL: URL { directory.appendingPathComponent("status.json") }
    static var socketPath: String {
        ProcessInfo.processInfo.environment["APPROVAL_BRIDGE_SOCKET"] ?? "/tmp/island.sock"
    }

    static func cursorURL() -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: ApprovalPolicy.cursorBundle)?.resolvingSymlinksInPath()
    }

    static func authenticCursor(_ url: URL) -> Bool {
        guard Bundle(url: url)?.bundleIdentifier == ApprovalPolicy.cursorBundle else { return false }
        var code: SecStaticCode?
        var requirement: SecRequirement?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess,
              SecRequirementCreateWithString(("identifier \"" + ApprovalPolicy.cursorBundle + "\" and anchor apple generic") as CFString, [], &requirement) == errSecSuccess,
              let code, let requirement else { return false }
        return SecStaticCodeCheckValidity(code, [], requirement) == errSecSuccess
    }

    static func prepareDirectory(_ directory: URL) throws {
        let manager = FileManager.default
        if manager.fileExists(atPath: directory.path) {
            let attrs = try manager.attributesOfItem(atPath: directory.path)
            guard attrs[.type] as? FileAttributeType == .typeDirectory,
                  (attrs[.ownerAccountID] as? NSNumber)?.uint32Value == getuid() else {
                throw CocoaError(.fileWriteNoPermission)
            }
        } else {
            try manager.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        }
        try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
    }

    static func saveStatus(_ value: [String: Any]) throws {
        try prepareDirectory(directory)
        let data = try JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: statusURL, options: [.atomic])
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: statusURL.path)
    }
}

final class InstanceLease {
    private let fd: Int32
    private init(fd: Int32) { self.fd = fd }
    deinit { close(fd) }

    static func acquire(directory: URL = BridgeEnvironment.directory) throws -> InstanceLease? {
        try BridgeEnvironment.prepareDirectory(directory)
        let fd = open(directory.appendingPathComponent("instance.lock").path, O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw CocoaError(.fileWriteNoPermission) }
        var details = stat()
        guard fstat(fd, &details) == 0, (details.st_mode & S_IFMT) == S_IFREG, details.st_uid == getuid() else {
            close(fd)
            throw CocoaError(.fileWriteNoPermission)
        }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            let failure = errno
            close(fd)
            if failure == EWOULDBLOCK { return nil }
            throw CocoaError(.fileWriteUnknown)
        }
        return InstanceLease(fd: fd)
    }
}
