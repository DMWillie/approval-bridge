import Foundation
import ApplicationServices

/// Runs the real scanner with an isolated AX graph; no operating-system reads or native clicks.
enum SelfReferenceTests {
    struct CaseResult {
        let name: String
        let passed: Bool
        let state: String
        let candidates: Int
        let errors: [String: Int]
    }

    static func cases() -> [CaseResult] {
        var results: [CaseResult] = []
        func record(_ name: String, fixture: RawAXFixture, expected: (ScanResult) -> Bool) {
            let scan = fixture.scanner().scan()
            results.append(CaseResult(name: name, passed: expected(scan), state: scan.state,
                                      candidates: scan.candidates.count, errors: scan.readErrors))
        }
        for family in ["terminal", "file", "mcp"] {
            func make(_ seed: pid_t = -50000) -> RawAXFixture {
                family == "mcp" ? MCPProfileTests.raw(identitySeed: seed) : RawAXFixture(file: family == "file", identitySeed: seed)
            }
            let ordinary = make()
            let expected = ordinary.scanner().scan().candidates.first!
            for target in ["window", "card", "leaf"] {
                let fixture = make()
                let node = target == "window" ? fixture.window! : (target == "card" ? fixture.card! : fixture.text!)
                fixture.contents(node, [node])
                // In the MCP fixture, the card was reached through Contents before this change.
                if target == "window" { fixture.children(fixture.window, [fixture.card]) }
                record("\(family) \(target) Contents self-alias keeps same candidate", fixture: fixture) { scan in
                    !scan.truncated && scan.candidates.count == 1 && scan.candidates[0].match == expected.match
                }
            }
            let extra = make()
            let toolbar = extra.element("AXToolbar")
            extra.children(extra.window, [toolbar])
            extra.contents(extra.window, [extra.window, extra.card, extra.window, extra.card])
            record("\(family) alias does not drop independent Contents card", fixture: extra) {
                !$0.truncated && $0.candidates.count == 1 && $0.candidates[0].match == expected.match
            }
            let badChildren = make()
            badChildren.children(badChildren.window, [badChildren.window, badChildren.card])
            badChildren.contents(badChildren.window, [badChildren.window, badChildren.card])
            record("\(family) Children self-reference still blocks all actions", fixture: badChildren) { $0.truncated && $0.candidates.isEmpty }
            let cyclic = make()
            let first = cyclic.element("AXGroup"), second = cyclic.element("AXGroup")
            cyclic.children(cyclic.window, [cyclic.card, first])
            cyclic.contents(first, [first, second])
            cyclic.children(second, [first])
            record("\(family) ancestor loop remains an error", fixture: cyclic) { $0.truncated && $0.candidates.isEmpty }
            let failed = make()
            failed.children(failed.window, [failed.card])
            failed.contents(failed.window, [failed.window, failed.card])
            failed.failure(failed.window, kAXContentsAttribute)
            record("\(family) Contents failure is not bypassed as an alias", fixture: failed) { $0.truncated && $0.candidates.isEmpty }
            let failedChildren = make()
            failedChildren.contents(failedChildren.window, [failedChildren.window, failedChildren.card])
            failedChildren.failure(failedChildren.window, kAXChildrenAttribute)
            record("\(family) Children failure cannot be replaced by valid Contents", fixture: failedChildren) { $0.truncated && $0.candidates.isEmpty }

            let host = make()
            let other = make(-70000)
            host.values.merge(other.values) { existing, _ in existing }
            host.children(host.window, [host.card])
            host.contents(host.window, [host.window, other.card])
            record("\(family) self-alias preserves two distinct approvals", fixture: host) {
                !$0.truncated && $0.candidates.count == 2 && $0.state == "ambiguous_multiple_approvals"
            }
            let windows = make()
            let additional = make(-80000)
            windows.values.merge(additional.values) { existing, _ in existing }
            windows.value(windows.root, kAXWindowsAttribute, [windows.window!, additional.window!] as CFArray)
            windows.children(windows.window, [windows.card])
            windows.contents(windows.window, [windows.window, windows.card])
            windows.children(additional.window, [additional.card])
            windows.contents(additional.window, [additional.window, additional.card])
            record("\(family) multi-window alias cannot hide a second request", fixture: windows) {
                !$0.truncated && $0.candidates.count == 2 && $0.scannedWindowCount == 2
            }
        }
        return results
    }

    static func probe(to url: URL) throws {
        let findings = cases()
        let report: [String: Any] = ["scope": "isolated AX graph through production scanner; real UI and self-reference source unverified",
            "passed": findings.filter(\.passed).count, "total": findings.count,
            "native_actions": 0, "cases": findings.map { ["name": $0.name, "passed": $0.passed, "state": $0.state, "candidates": $0.candidates, "errors": $0.errors] as [String: Any] }]
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: url)
        print("self-reference cases: \(findings.filter(\.passed).count)/\(findings.count)")
        for finding in findings where !finding.passed { print("REPRODUCED", finding.name, finding.state, finding.errors) }
    }

    static func run() {
        for finding in cases() { Tests.check(finding.passed, "self-reference integration: " + finding.name) }
        let alias = RawAXFixture()
        alias.contents(alias.window, [alias.window])
        let result = alias.scanner().scan()
        Tests.check(result.contentsSelfAliases == 1 && result.selfReferenceDiagnostics.count == 1,
                    "alias source count records the actual Contents access")
        Tests.check(result.selfReferenceDiagnostics.first?["attribute"] as? String == "AXContents",
                    "Contents provenance is not mislabeled as Children")
        let cycle = RawAXFixture()
        cycle.children(cycle.window, [cycle.window, cycle.card])
        let error = cycle.scanner().scan()
        Tests.check(error.readErrors["AXChildren:self_reference"] == 1 && error.contentsSelfAliases == 0,
                    "real Children self-reference remains distinguishable and blocked")
        let info = String(describing: result.selfReferenceDiagnostics)
        Tests.check(!info.contains("RAW_AX_SAFE_TEST") && !info.contains("isolated scanner test"),
                    "reference source diagnostics contain no command or window title")
    }
}
