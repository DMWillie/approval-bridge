import Cocoa
import ApplicationServices

/// Raw AX responses, not preconstructed matcher Nodes. No real AX reads or actions occur.
final class RawAXFixture {
    var values: [AXUIElement: [String: CFTypeRef]] = [:]
    var errors: [AXUIElement: [String: AXError]] = [:]
    var actionErrors: [AXUIElement: AXError] = [:]
    var actionValues: [AXUIElement: [String]] = [:]
    var reads: [(AXUIElement, String)] = []
    var sequence: pid_t = -50000
    var root: AXUIElement!
    var window: AXUIElement!
    var card: AXUIElement!
    var run: AXUIElement!
    var skip: AXUIElement!
    var text: AXUIElement!
    var version = "3.32.10"

    func element(_ role: String, classes: [String] = [], title: String? = nil) -> AXUIElement {
        sequence -= 1
        let value = AXUIElementCreateApplication(sequence)
        var point = CGPoint(x: role == "AXWindow" ? 0 : 20, y: role == "AXWindow" ? 0 : 20)
        var size = CGSize(width: role == "AXWindow" ? 1000 : 200, height: role == "AXWindow" ? 800 : 80)
        var attributes: [String: CFTypeRef] = [kAXRoleAttribute: role as CFString,
            "AXDOMClassList": classes as CFArray, kAXEnabledAttribute: kCFBooleanTrue,
            kAXPositionAttribute: AXValueCreate(.cgPoint, &point)!, kAXSizeAttribute: AXValueCreate(.cgSize, &size)!,
            kAXChildrenAttribute: [] as CFArray]
        if let title { attributes[kAXTitleAttribute] = title as CFString }
        values[value] = attributes
        return value
    }
    func children(_ parent: AXUIElement, _ list: [AXUIElement]) { values[parent]![kAXChildrenAttribute] = list as CFArray }
    func contents(_ parent: AXUIElement, _ list: [AXUIElement]) { values[parent]![kAXContentsAttribute] = list as CFArray }
    func value(_ node: AXUIElement, _ key: String, _ value: CFTypeRef) { values[node]![key] = value }
    func failure(_ node: AXUIElement, _ key: String) { errors[node, default: [:]][key] = .cannotComplete }

    init(file: Bool = false, splitContents: Bool = false, identitySeed: pid_t = -50000) {
        sequence = identitySeed
        root = element("AXApplication")
        window = element("AXWindow", title: "isolated scanner test")
        value(window, kAXMinimizedAttribute, kCFBooleanFalse)
        value(root, kAXWindowsAttribute, [window!] as CFArray)
        value(root, kAXFocusedWindowAttribute, window)
        if file {
            card = element("AXGroup", classes: [FileApprovalProfile.row, FileApprovalProfile.transcriptRow])
            let line = element("AXGroup", classes: [FileApprovalProfile.line])
            let action = element("AXStaticText", classes: [FileApprovalProfile.actionClass], title: "Edit")
            text = element("AXStaticText", classes: [FileApprovalProfile.pathClass], title: "/example/test.txt")
            children(line, [action, text])
            run = element("AXButton", classes: ["ui-button"], title: "Run")
            skip = element("AXButton", classes: ["ui-button"], title: "Skip")
            let warning = element("AXStaticText", title: FileApprovalProfile.editReason)
            let settings = element("AXButton", classes: [FileApprovalProfile.settingsClass], title: "Settings")
            children(card, [line, run, skip, warning, settings])
        } else {
            card = element("AXGroup", classes: [CardProfiles.shellRoot, CardProfiles.pending])
            text = element("AXStaticText", title: "printf RAW_AX_SAFE_TEST")
            run = element("AXButton", classes: [CardProfiles.run], title: "Run")
            skip = element("AXButton", classes: [CardProfiles.skip], title: "Skip")
            children(card, [text, run, skip])
        }
        if splitContents {
            let toolbar = element("AXToolbar")
            children(window, [toolbar])
            contents(window, [card])
        } else { children(window, [card]) }
    }

    var source: AXSource {
        AXSource(read: { [unowned self] node, key in
            reads.append((node, key))
            if let error = errors[node]?[key] { return (error, nil) }
            guard let value = values[node]?[key] else { return (.attributeUnsupported, nil) }
            return (.success, value)
        }, names: { [unowned self] node in
            guard let fields = values[node] else { return (.invalidUIElement, nil) }
            return (.success, Array(fields.keys))
        }, actions: { [unowned self] node in
            if let error = actionErrors[node] { return (error, nil) }
            return (.success, actionValues[node] ?? ((values[node]?[kAXRoleAttribute] as? String) == "AXButton" ? [kAXPressAction] : []))
        })
    }
    func scanner() -> AccessibilityScanner {
        AccessibilityScanner(access: AXAccess(source: source), environment: AXScanEnvironment(
            trusted: { true }, target: { [unowned self] in
                AXScanTarget(root: root, processIdentifier: -123, launchDate: Date(timeIntervalSince1970: 1), version: version)
            }, activate: { _ in .success }))
    }
}

enum ScannerIntegrationTests {
    struct Finding {
        let name: String
        let passed: Bool
        let state: String
        let candidates: Int
        let errors: [String: Int]
    }
    static func findings() -> [Finding] {
        var cases: [Finding] = []
        func evaluate(_ name: String, _ fixture: RawAXFixture, _ check: (ScanResult) -> Bool) {
            let result = fixture.scanner().scan()
            cases.append(Finding(name: name, passed: check(result), state: result.state,
                                 candidates: result.candidates.count, errors: result.readErrors))
        }
        evaluate("ordinary terminal traversal", RawAXFixture()) { $0.candidates.count == 1 && !$0.truncated }
        evaluate("ordinary file traversal", RawAXFixture(file: true)) { $0.candidates.count == 1 && $0.state == "recognized_file_approval" }
        evaluate("nonempty Children must not hide Contents approval", RawAXFixture(splitContents: true)) { $0.candidates.count == 1 && !$0.truncated }
        let erroredContents = RawAXFixture()
        erroredContents.contents(erroredContents.window, [erroredContents.card])
        erroredContents.failure(erroredContents.window, kAXContentsAttribute)
        evaluate("advertised Contents failure cannot look complete", erroredContents) { $0.truncated && $0.candidates.isEmpty }
        let overlapping = RawAXFixture()
        overlapping.contents(overlapping.window, [overlapping.card])
        evaluate("overlapping Children and Contents deduplicated", overlapping) { $0.candidates.count == 1 && !$0.truncated }
        let missingRole = RawAXFixture(file: true)
        missingRole.failure(missingRole.run, kAXRoleAttribute)
        evaluate("role failure cannot report reliable no approval", missingRole) { $0.truncated && !$0.readErrors.isEmpty && $0.candidates.isEmpty }
        let missingClasses = RawAXFixture(file: true)
        missingClasses.failure(missingClasses.card, "AXDOMClassList")
        evaluate("classes failure cannot report reliable no approval", missingClasses) { $0.truncated && !$0.readErrors.isEmpty && $0.candidates.isEmpty }
        let whitespace = RawAXFixture(file: true)
        whitespace.value(whitespace.run, kAXTitleAttribute, " " as CFString)
        whitespace.value(whitespace.run, kAXDescriptionAttribute, "Run" as CFString)
        evaluate("blank Title cannot hide valid Run description", whitespace) { $0.candidates.count == 1 && !$0.truncated }
        let textValue = RawAXFixture()
        textValue.values[textValue.text]!.removeValue(forKey: kAXTitleAttribute)
        textValue.value(textValue.text, kAXDescriptionAttribute, "text" as CFString)
        textValue.value(textValue.text, kAXValueAttribute, "printf RAW_AX_VALUE_TEST" as CFString)
        evaluate("static Value becomes displayed content and fingerprint", textValue) { $0.candidates.first?.match.content == "printf RAW_AX_VALUE_TEST" }
        let conflict = RawAXFixture(file: true)
        conflict.value(conflict.run, kAXDescriptionAttribute, "Deny" as CFString)
        evaluate("conflicting button labels cannot silently approve", conflict) { $0.truncated && $0.candidates.isEmpty }
        let cycle = RawAXFixture()
        let a = cycle.element("AXGroup"), b = cycle.element("AXGroup")
        cycle.children(cycle.window, [a, cycle.card])
        cycle.children(a, [b]); cycle.children(b, [a])
        evaluate("cycle makes whole scan incomplete", cycle) { $0.truncated && $0.candidates.isEmpty }
        let shared = RawAXFixture(file: true)
        let unrelated = shared.element("AXGroup")
        shared.children(unrelated, [shared.run])
        shared.children(shared.window, [unrelated, shared.card])
        evaluate("shared button revisited under true file row", shared) { $0.candidates.count == 1 && !$0.truncated }
        return cases
    }

    static func probe(to url: URL) throws {
        let results = findings()
        let report: [String: Any] = ["boundary": "production AccessibilityScanner.scan with raw AXSource and isolated element identities; no OS AX reads or actions",
            "cases": results.map { ["name": $0.name, "passed": $0.passed, "state": $0.state, "candidates": $0.candidates, "errors": $0.errors] as [String: Any] },
            "passed": results.filter(\.passed).count, "total": results.count,
            "real_cursor_ui_verified": false, "native_clicks": 0]
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: url)
        print(String(data: try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]), encoding: .utf8)!)
    }
    static func run() {
        for result in findings() { Tests.check(result.passed, "raw AX integration: " + result.name) }
        for property in ["actions", "geometry"] {
            let fixture = RawAXFixture()
            if property == "actions" { fixture.actionErrors[fixture.run] = .cannotComplete }
            else { fixture.value(fixture.run, kAXPositionAttribute, "wrong type" as CFString) }
            let result = fixture.scanner().scan()
            Tests.check(result.truncated && result.candidates.isEmpty && !result.readErrors.isEmpty,
                        "candidate \(property) read failure cannot be silently dropped")
        }
        let fixture = RawAXFixture()
        let scan = fixture.scanner().scan()
        let original = scan.candidates[0]
        for lateChange in ["hidden", "hidden_error", "missing_launch_date"] {
            fixture.values[fixture.window]!.removeValue(forKey: "AXHidden")
            fixture.errors[fixture.window] = [:]
            var candidate = original
            var current = scan
            if lateChange == "hidden" { fixture.value(fixture.window, "AXHidden", kCFBooleanTrue) }
            if lateChange == "hidden_error" { fixture.value(fixture.window, "AXHidden", kCFBooleanFalse); fixture.failure(fixture.window, "AXHidden") }
            if lateChange == "missing_launch_date" {
                candidate = LiveCandidate(pid: original.pid, launchDate: nil, window: original.window, root: original.root,
                    allow: original.allow, deny: original.deny, match: original.match, windowLabel: original.windowLabel)
                current.candidates = [candidate]
            }
            var calls = 0
            let decision = NativeDecisionGate.perform(.allow, original: candidate, scan: current,
                access: AXAccess(source: fixture.source), elapsed: 1, active: true,
                press: { _ in calls += 1; return .success })
            Tests.check(decision == nil && calls == 0, "late final gate change fails closed: \(lateChange)")
        }
    }
}
