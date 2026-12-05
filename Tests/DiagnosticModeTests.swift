import Foundation
import ApplicationServices

enum DiagnosticModeTests {
    static func run() {
        let diagnostic = BridgeRunMode(arguments: ["app", "--diagnostics-only", "--enable-monitoring", "--enable-login"])
        Tests.check(diagnostic.diagnosticsOnly, "diagnostics flag selects immutable read-only process policy")
        Tests.check(!diagnostic.permitsSettingsChanges, "read-only launch does not apply enable-monitoring or enable-login overrides")
        for saved in [false, true] {
            for trusted in [false, true] {
                Tests.check(!diagnostic.mayForward(requested: saved, trusted: trusted), "diagnostic never forwards regardless of saved setting and trust: \(saved)/\(trusted)")
                Tests.check(diagnostic.shouldScan(requested: saved), "explicit diagnostic request does not overwrite saved listener preference: \(saved)/\(trusted)")
            }
        }
        var paused = diagnostic
        paused.pauseDiagnostics()
        Tests.check(!paused.shouldScan(requested: true) && !paused.shouldScan(requested: false), "pause stops only diagnostic sampling for this process")
        Tests.check(!paused.mayForward(requested: true, trusted: true), "paused diagnostic cannot fall through to normal monitoring")
        paused.toggleDiagnostics()
        Tests.check(paused.shouldScan(requested: false) && !paused.mayForward(requested: true, trusted: true), "resuming diagnostics resumes reads, never native actions")
        let ordinary = BridgeRunMode(arguments: ["app"])
        Tests.check(!ordinary.diagnosticsOnly && ordinary.permitsSettingsChanges, "ordinary restart uses normal saved preference policy")
        for saved in [false, true] {
            for trusted in [false, true] {
                Tests.check(ordinary.mayForward(requested: saved, trusted: trusted) == (saved && trusted), "ordinary mode still requires explicit saved consent and real permission")
                Tests.check(ordinary.shouldScan(requested: saved) == saved, "ordinary pause behavior unchanged")
            }
        }
        let fixture = RawAXFixture()
        let scan = fixture.scanner().scan()
        let candidate = scan.candidates[0]
        var relay = ApprovalRelay<LiveCandidate>()
        for time in [0.0, 90.0, 180.0, 7200.0] {
            let transition = relay.observe(card: candidate, reliable: !scan.truncated,
                enabled: diagnostic.mayForward(requested: true, trusted: true), now: time)
            Tests.check(transition.start == nil && relay.attempt == nil, "diagnostic valid candidate cannot create any socket request even after waiting")
        }
        for choice: RelayAction in [.allow, .deny] {
            var presses = 0
            let output = NativeDecisionGate.perform(choice, original: candidate, scan: scan,
                access: AXAccess(source: fixture.source), elapsed: 1,
                active: diagnostic.mayForward(requested: true, trusted: true), press: { _ in presses += 1; return .success })
            Tests.check(presses == 0 && output == nil, "diagnostic blocks both native allow and deny even for valid input")
        }
    }
}
