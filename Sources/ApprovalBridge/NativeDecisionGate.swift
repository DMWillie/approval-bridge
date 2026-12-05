import Foundation
import ApplicationServices

/// The same final gate is used by the app and isolated scan-to-decision integration tests.
enum NativeDecisionGate {
    static func valid(original: LiveCandidate, scan: ScanResult, access: AXAccess = AXRead,
                      elapsed: TimeInterval, active: Bool) -> Bool {
        guard !scan.truncated, scan.candidates.count == 1, let current = scan.candidates.first,
              original.launchDate != nil, current.launchDate != nil else { return false }
        access.beginScan()
        let visible = access.visible(current)
        let enabled = access.flag(current.allow, kAXEnabledAttribute) && access.flag(current.deny, kAXEnabledAttribute)
        guard access.readErrors.isEmpty else { return false }
        return ApprovalPolicy.permitsClick(original: original.match, current: current.match,
            sameProcess: original.pid == current.pid && original.launchDate == current.launchDate,
            sameWindow: access.same(original.window, current.window),
            sameElements: access.same(original.root, current.root) && access.same(original.allow, current.allow) && access.same(original.deny, current.deny),
            visible: visible, enabled: enabled, elapsed: elapsed, active: active)
    }

    static func perform(_ choice: RelayAction, original: LiveCandidate, scan: ScanResult,
                        access: AXAccess = AXRead, elapsed: TimeInterval, active: Bool,
                        press: (AXUIElement) -> AXError = { AXUIElementPerformAction($0, kAXPressAction as CFString) }) -> AXError? {
        guard valid(original: original, scan: scan, access: access, elapsed: elapsed, active: active) else { return nil }
        return press(choice == .allow ? original.allow : original.deny)
    }
}
