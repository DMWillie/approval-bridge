import Foundation

/// Per-process diagnostic policy. Does not alter persisted monitoring or login settings.
struct BridgeRunMode {
    let diagnosticsOnly: Bool
    private(set) var diagnosticPaused = false

    init(arguments: [String]) {
        diagnosticsOnly = arguments.contains("--diagnostics-only")
    }

    var permitsSettingsChanges: Bool { !diagnosticsOnly }

    func shouldScan(requested: Bool) -> Bool {
        diagnosticsOnly ? !diagnosticPaused : requested
    }

    func mayForward(requested: Bool, trusted: Bool) -> Bool {
        !diagnosticsOnly && requested && trusted
    }

    mutating func pauseDiagnostics() {
        if diagnosticsOnly { diagnosticPaused = true }
    }

    mutating func toggleDiagnostics() {
        if diagnosticsOnly { diagnosticPaused.toggle() }
    }
}
