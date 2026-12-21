import Cocoa
import ApplicationServices

struct LiveCandidate {
    let pid: pid_t
    let launchDate: Date?
    let window: AXUIElement
    let root: AXUIElement
    let allow: AXUIElement
    let deny: AXUIElement
    let match: ApprovalMatch
    let windowLabel: String
}

extension LiveCandidate: Equatable {
    static func == (first: LiveCandidate, second: LiveCandidate) -> Bool {
        first.pid == second.pid && first.launchDate == second.launchDate && first.match == second.match &&
        CFEqual(first.window, second.window) && CFEqual(first.root, second.root) &&
        CFEqual(first.allow, second.allow) && CFEqual(first.deny, second.deny)
    }
}

struct LiveQuestion {
    let pid: pid_t
    let window: AXUIElement
    let root: AXUIElement
    let snapshot: AgentQuestionProfile.Snapshot
    let windowLabel: String
}

struct ScanResult {
    var candidates: [LiveCandidate] = []
    var questions: [LiveQuestion] = []
    var hints: [[String: Any]] = []
    var state: String = "no_cursor"
    var nodesVisited = 0
    var truncated = false
    var roleCounts: [String: Int] = [:]
    var activationResult: Int32 = 0
    var activationAttempted = false
    var windowCount = 0
    var focusedWindowIndex = -1
    var scannedWindowCount = 0
    var windowDiagnostics: [[String: Any]] = []
    var shallowTree: [[String: Any]] = []
    var readErrors: [String: Int] = [:]
    var contentsFallbacks = 0
    var contentsSelfAliases = 0
    var selfReferenceDiagnostics: [[String: Any]] = []
    var unadvertisedContentsSkips = 0
    var cardDiagnostics: [[String: Any]] = []
    var scanEvidence: [String: Any] = [:]
    var targetVersion: String = "unknown"
    var targetPID: pid_t = 0
}


final class AccessibilityScanner {
    private let budget = 10000
    private var deadline = 0.0
    private var result = ScanResult()
    private var visited = Set<AXUIElement>()
    private var inspectedRoots = Set<AXUIElement>()
    private var unresolvedRuns: [AXUIElement: AXUIElement] = [:]
    private var activationIdentity: String?
    private var currentWindowIndex = -1
    private var verifiedApplicationIdentity: String?
    private let access: AXAccess
    private let environment: AXScanEnvironment?

    init(access: AXAccess = AXAccess(), environment: AXScanEnvironment? = nil) {
        self.access = access
        self.environment = environment
    }

    func scan() -> ScanResult {
        result = ScanResult()
        visited.removeAll()
        inspectedRoots.removeAll()
        unresolvedRuns.removeAll()
        access.beginScan()
        guard environment?.trusted() ?? AXIsProcessTrusted() else { result.state = "permission_required"; return result }
        let application: AXScanTarget
        if let environment {
            guard let target = environment.target() else { return result }
            application = target
        } else {
            guard let expectedURL = BridgeEnvironment.cursorURL() else { return result }
            let applications = NSRunningApplication.runningApplications(withBundleIdentifier: ApprovalPolicy.cursorBundle)
                .filter { $0.bundleURL?.resolvingSymlinksInPath() == expectedURL }
            guard applications.count == 1, let running = applications.first else { return result }
            let verifiedIdentity = "\(running.processIdentifier):\(running.launchDate?.timeIntervalSince1970 ?? 0):\(expectedURL.path)"
            if verifiedApplicationIdentity != verifiedIdentity {
                guard BridgeEnvironment.authenticCursor(expectedURL) else { result.state = "untrusted_target_application"; return result }
                verifiedApplicationIdentity = verifiedIdentity
            }
            let root = AXUIElementCreateApplication(running.processIdentifier)
            AXUIElementSetMessagingTimeout(root, 0.3)
            application = AXScanTarget(root: root, processIdentifier: running.processIdentifier, launchDate: running.launchDate,
                version: running.bundleURL.flatMap { CursorCompatibility.bundleVersion(bundleURL: $0, launchDate: running.launchDate) })
        }
        result.targetPID = application.processIdentifier
        result.targetVersion = application.version ?? "unknown"
        let root = application.root
        let identity = "\(application.processIdentifier):\(application.launchDate?.timeIntervalSince1970 ?? 0)"
        if activationIdentity != identity {
            result.activationAttempted = true
            result.activationResult = (environment?.activate(root) ?? AXUIElementSetAttributeValue(root, "AXManualAccessibility" as CFString, kCFBooleanTrue)).rawValue
            if result.activationResult == 0 { activationIdentity = identity }
        }
        let (windowsError, windowsValue) = access.read(root, kAXWindowsAttribute)
        guard windowsError == .success, let listedWindows = windowsValue as? [AXUIElement] else {
            result.readErrors["windows:\(windowsError.rawValue)", default: 0] += 1
            result.state = "cursor_window_unavailable"
            return result
        }
        var windows: [AXUIElement] = []
        for window in listedWindows where !windows.contains(where: { access.same($0, window) }) { windows.append(window) }
        result.windowCount = windows.count
        guard !windows.isEmpty else { result.state = "cursor_window_unavailable"; return result }
        guard windows.count <= ApprovalPolicy.maximumWindows else {
            result.truncated = true
            result.state = "scan_incomplete_no_click"
            return result
        }
        if let focus = access.value(root, kAXFocusedWindowAttribute), CFGetTypeID(focus) == AXUIElementGetTypeID() {
            result.focusedWindowIndex = windows.firstIndex(where: { access.same($0, focus as! AXUIElement) }) ?? -1
        }
        deadline = ProcessInfo.processInfo.systemUptime + 6.0
        for (index, window) in windows.enumerated() {
            currentWindowIndex = index
            if access.flag(window, kAXMinimizedAttribute) || access.flag(window, "AXHidden") {
                result.windowDiagnostics.append(["window_index": index, "state": "not_visible_skipped"])
                continue
            }
            if ProcessInfo.processInfo.systemUptime >= deadline || result.nodesVisited >= budget {
                result.truncated = true
                result.windowDiagnostics.append(["window_index": index, "state": "scan_budget_exceeded"])
                break
            }
            visited.removeAll()
            let priorNodes = result.nodesVisited
            let priorCandidates = result.candidates.count
            let priorCards = result.cardDiagnostics.count
            let priorWebAreas = result.roleCounts["AXWebArea", default: 0]
            walk(window, window: window, application: application, ancestors: [], depth: 0)
            result.scannedWindowCount += 1
            result.windowDiagnostics.append(["window_index": index, "focused": index == result.focusedWindowIndex,
                "nodes": result.nodesVisited - priorNodes, "candidates": result.candidates.count - priorCandidates,
                "pending_cards": result.cardDiagnostics.count - priorCards,
                "web_areas": result.roleCounts["AXWebArea", default: 0] - priorWebAreas])
        }
        for (button, window) in unresolvedRuns where !result.candidates.contains(where: {
            access.same($0.allow, button) && access.same($0.window, window)
        }) {
            result.truncated = true
            recordCardDiagnostic(["matched": false, "failure": "generic_run_without_supported_container"])
        }
        result.scanEvidence = access.evidence.snapshot
        currentWindowIndex = -1
        for (key, count) in access.readErrors { result.readErrors[key, default: 0] += count }
        if !access.readErrors.isEmpty { result.truncated = true }
        result.state = ApprovalPolicy.scanState(candidateCount: result.candidates.count, complete: !result.truncated,
            scannedWindows: result.scannedWindowCount, rendererNodes: result.roleCounts["AXWebArea", default: 0] + result.roleCounts["AXStaticText", default: 0])
        if result.truncated { result.candidates = [] }
        if result.candidates.count == 1 {
            switch result.candidates[0].match.kind {
            case .terminal: break
            case .fileEdit, .fileCreate: result.state = "recognized_file_approval"
            case .mcp: result.state = "recognized_mcp_approval"
            case .nativeSummary: result.state = "recognized_native_summary_approval"
            }
        }
        return result
    }

    private func walk(_ element: AXUIElement, window: AXUIElement, application: AXScanTarget,
                      ancestors: [[String: Any]], depth: Int, lineage: [AXUIElement] = []) {
        guard depth < 65, result.nodesVisited < budget, ProcessInfo.processInfo.systemUptime < deadline else {
            result.truncated = true
            return
        }
        guard !lineage.contains(where: { access.same($0, element) }) else {
            result.readErrors["tree:cycle", default: 0] += 1
            result.truncated = true
            return
        }
        let firstVisit = visited.insert(element).inserted
        result.nodesVisited += 1
        let role = access.text(element, kAXRoleAttribute)
        result.roleCounts[role, default: 0] += 1
        let classes = access.classes(element)
        let identifier = access.text(element, kAXIdentifierAttribute)
        let childElements = childrenForScan(element)
        access.evidence.observe(element, role: role, classes: classes, window: currentWindowIndex, depth: depth, childCount: childElements.count)
        if result.shallowTree.count < 40, depth <= 12 {
            result.shallowTree.append(["window_index": currentWindowIndex, "depth": depth,
                "role": role, "children": childElements.count])
        }
        if classes.contains(CardProfiles.shellRoot), classes.contains(CardProfiles.pending),
           !CursorCompatibility.currentEnvelope(application.version),
           !lineage.contains(where: { ShellRowProfile.riskStackClasses.isSubset(of: Set(access.classes($0))) }) {
            inspectCard(element, window: window, application: application)
        }
        if role == kAXButtonRole, classes.contains(CardProfiles.run),
           !result.candidates.contains(where: { access.same($0.allow, element) }) {
            if CursorCompatibility.currentEnvelope(application.version) ||
                (application.version != ShellRowProfile.version && lineage.contains(where: { ShellRowProfile.riskStackClasses.isSubset(of: Set(access.classes($0))) })) {
                inspectCurrentEnvelope(lineage, window: window, application: application, expectedRun: element)
            } else if let container = lineage.reversed().first(where: { CardProfiles.isInspectableRoot(access.classes($0)) }) {
                inspectCard(container, window: window, application: application, expectedRun: element)
            } else if application.version == ShellRowProfile.version,
                      let row = lineage.reversed().first(where: { FileApprovalProfile.isRow(access.classes($0)) }) {
                inspectCard(row, window: window, application: application, expectedRun: element)
            } else {
                result.truncated = true
                recordCardDiagnostic(["matched": false, "failure": "native_run_without_supported_container",
                    "ancestor_markers": lineage.suffix(12).map { access.classes($0).filter { $0.hasPrefix("ui-shell-tool-call") || $0.hasPrefix("ui-tool-call-card") } }])
            }
        }
        let trayRoot = lineage.reversed().first(where: { AgentTrayProfile.isRoot(access.classes($0)) })
        let trayHandled = trayRoot != nil && CursorCompatibility.currentEnvelope(application.version)
        if role == kAXButtonRole, classes.contains("ui-button"), trayHandled, let trayRoot,
           ["Run", "Skip"].contains(ApprovalPolicy.visibleButtonLabel(access.label(element))) {
            let isRun = ApprovalPolicy.visibleButtonLabel(access.label(element)) == "Run"
            inspectCard(trayRoot, window: window, application: application, expectedRun: isRun ? element : nil)
        }
        if role == kAXButtonRole, classes.contains("ui-button"), !classes.contains(CardProfiles.run), !trayHandled,
           ApprovalPolicy.buttonLabel(access.label(element)) == "Run" ||
            (CursorCompatibility.currentEnvelope(application.version) && ApprovalPolicy.buttonLabel(access.label(element)) == "Allow") {
            if CursorCompatibility.currentEnvelope(application.version) {
                inspectCurrentEnvelope(lineage, window: window, application: application, expectedRun: element)
            } else if let row = lineage.reversed().first(where: { FileApprovalProfile.isRow(access.classes($0)) }) {
                inspectCard(row, window: window, application: application, expectedRun: element)
            } else {
                let stacks = lineage.filter { ShellRowProfile.riskStackClasses.isSubset(of: Set(access.classes($0))) }
                let shells = lineage.filter { NativeSummaryProfile.shellClasses.isSubset(of: Set(access.classes($0))) }
                if stacks.count > 1 || shells.count > 1 {
                    result.truncated = true
                    recordCardDiagnostic(["matched": false, "failure": "nested_summary_boundary"])
                } else if let container = stacks.first ?? shells.first {
                    inspectCard(container, window: window, application: application, expectedRun: element)
                } else { unresolvedRuns[element] = window }
            }
        }
        if classes.contains(MCPApprovalProfile.code),
           !lineage.contains(where: { FileApprovalProfile.isRow(access.classes($0)) }) {
            let container = lineage.reversed().first { ShellRowProfile.riskStackClasses.isSubset(of: Set(access.classes($0))) }
                ?? lineage.reversed().first { Set(["ui-11gwrf7", "ui-1n2onr6"]).isSubset(of: Set(access.classes($0))) }
                ?? element
            if CursorCompatibility.currentEnvelope(application.version) {
                inspectCurrentEnvelope(lineage, window: window, application: application)
            } else { inspectUnverifiedMCP(container, application: application) }
        }
        if role == kAXButtonRole {
            let label = access.label(element)
            let nativeApprovalButton = classes.contains("ui-shell-tool-call__run-btn") || classes.contains("ui-shell-tool-call__skip-btn")
            let labels = ApprovalPolicy.approveLabels.union(ApprovalPolicy.rejectLabels)
            if (nativeApprovalButton || labels.contains(label) || labels.contains(ApprovalPolicy.visibleButtonLabel(label))), result.hints.count < 30 {
                result.hints.append(["window_index": currentWindowIndex, "role": role,
                    "native_run_button": classes.contains("ui-shell-tool-call__run-btn"),
                    "native_skip_button": classes.contains("ui-shell-tool-call__skip-btn")])
            }
        }
        guard firstVisit else { return }
        let branch = ancestors + [["role": role, "classes": classes, "identifier": identifier]]
        for child in childElements { walk(child, window: window, application: application, ancestors: branch, depth: depth + 1, lineage: lineage + [element]) }
    }

    private func inspectCurrentEnvelope(_ lineage: [AXUIElement], window: AXUIElement,
                                        application: AXScanTarget, expectedRun: AXUIElement? = nil) {
        let stacks = lineage.filter { ShellRowProfile.riskStackClasses.isSubset(of: Set(access.classes($0))) }
        let shells = lineage.filter { NativeSummaryProfile.shellClasses.isSubset(of: Set(access.classes($0))) }
        guard stacks.count == 1, shells.count <= 1, let root = stacks.first else {
            result.truncated = true
            recordCardDiagnostic(["matched": false, "failure": "current_approval_boundary_unavailable",
                "risk_stacks": stacks.count, "shells": shells.count, "approval_eligible": false])
            return
        }
        inspectCard(root, window: window, application: application, expectedRun: expectedRun)
    }

    private func inspectUnverifiedMCP(_ element: AXUIElement, application: AXScanTarget) {
        result.truncated = true
        guard inspectedRoots.insert(element).inserted else { return }
        var elements: [AXUIElement] = []
        var failure = ""
        guard let snapshot = capture(element, elements: &elements, depth: 0, failure: &failure, headerDescendant: true) else {
            recordCardDiagnostic(["profile": "unverified_mcp_container", "matched": false,
                "nodes": elements.count, "failure": failure])
            return
        }
        recordCardDiagnostic(["profile": "unverified_mcp_container", "matched": false,
            "nodes": elements.count, "failure": "missing_supported_transcript_row",
            "mcp_structure": MCPApprovalProfile.diagnostics(snapshot, cursorVersion: application.version),
            "capture_scope": snapshot.classes.contains(MCPApprovalProfile.code) ? "parameter_only" :
                (ShellRowProfile.riskStackClasses.isSubset(of: Set(snapshot.classes)) ? "reason_stack" : "card_shell"),
            "native_card_completeness_verified": false,
            "shape": ScanEvidence.cardShape(snapshot), "approval_eligible": false])
    }

    private func inspectCard(_ element: AXUIElement, window: AXUIElement, application: AXScanTarget, expectedRun: AXUIElement? = nil) {
        guard inspectedRoots.insert(element).inserted else { return }
        var elements: [AXUIElement] = []
        var failure = ""
        let rootClasses = access.classes(element)
        let trayRoot = AgentTrayProfile.isRoot(rootClasses)
        if trayRoot, CursorCompatibility.currentEnvelope(application.version) {
            // Questionnaire trays are not approvals. A plain capture reads only roles, classes and text/button labels
            // (never option values) and nothing in the tray is ever pressed.
            var questionElements: [AXUIElement] = []
            var questionFailure = ""
            if let snapshot = capture(element, elements: &questionElements, depth: 0, failure: &questionFailure),
               let question = AgentQuestionProfile.evaluate(snapshot, cursorVersion: application.version).snapshot {
                result.questions.append(LiveQuestion(pid: application.processIdentifier, window: window, root: element,
                    snapshot: question, windowLabel: String(access.text(window, kAXTitleAttribute).prefix(240))))
                recordCardDiagnostic(["profile": "agent_question", "matched": true, "nodes": questionElements.count,
                    "options": question.optionCount, "approval_eligible": false])
                return
            }
        }
        let nativeRoot = NativeSummaryProfile.isRoot(rootClasses) || trayRoot
        let permitCurrentControls = nativeRoot && CursorCompatibility.currentEnvelope(application.version)
        var captured = capture(element, elements: &elements, depth: 0, failure: &failure,
                               headerDescendant: nativeRoot, summaryCapture: nativeRoot,
                               permitCurrentControls: permitCurrentControls)
        if permitCurrentControls, !trayRoot, let first = captured, !ShellRowProfile.present(in: first),
           CurrentApprovalProfile.containsPressableControl(first) ||
            (first.boundedFlatten(maxNodes: ApprovalPolicy.maximumCardNodes)?.contains { $0.role == kAXPopUpButtonRole } ?? true) {
            elements = []
            failure = ""
            captured = capture(element, elements: &elements, depth: 0, failure: &failure,
                               headerDescendant: nativeRoot, summaryCapture: nativeRoot)
        }
        guard let snapshot = captured else {
            result.truncated = true
            let fieldDiagnostic = failure == "summary_sources_or_actions" ? access.summaryFieldDiagnostic : [:]
            var observation: [String: Any] = [:]
            var trayStructure: [String: Any] = [:]
            if failure == "summary_sources_or_actions" {
                var diagnosticElements: [AXUIElement] = []
                var diagnosticFailure = ""
                if let observed = capture(element, elements: &diagnosticElements, depth: 0,
                                          failure: &diagnosticFailure, headerDescendant: true) {
                    observation = ScanEvidence.cardShape(observed)
                    if trayRoot { trayStructure = AgentTrayProfile.diagnostics(observed) }
                } else { observation = ["complete": false, "failure": diagnosticFailure] }
            }
            recordCardDiagnostic(["nodes": elements.count, "matched": false, "failure": failure,
                "profile": trayRoot ? "agent_tray_3.34.23" : "unknown",
                "field_diagnostic": fieldDiagnostic, "diagnostic_only_shape": observation,
                "agent_tray_structure": trayStructure, "approval_eligible": false])
            return
        }
        let cursorVersion = application.version
        guard let match = ApprovalPolicy.match(snapshot, cursorVersion: cursorVersion), match.approveIndex < elements.count, match.rejectIndex < elements.count else {
            result.truncated = true
            recordCardDiagnostic(["nodes": elements.count, "matched": false,
                "profile": CardProfiles.rootProfile(snapshot) ?? "unknown", "failure": "content_or_button_constraints",
                "compatibility": CursorCompatibility.diagnostic(snapshot, version: cursorVersion),
                "current_shell_failure": NativeSummaryProfile.isRoot(snapshot.classes) && ShellRowProfile.present(in: snapshot) ? CurrentApprovalProfile.shellEvaluation(snapshot, cursorVersion: cursorVersion).failure : "",
                "agent_tray_failure": trayRoot ? AgentTrayProfile.evaluate(snapshot, cursorVersion: cursorVersion).failure : "",
                "native_summary_failure": NativeSummaryProfile.isRoot(snapshot.classes) && !ShellRowProfile.present(in: snapshot) &&
                    !MCPApprovalProfile.present(in: snapshot) && !NativeFileProfile.hasFileSignals(snapshot)
                    ? NativeSummaryProfile.evaluate(snapshot, cursorVersion: cursorVersion).failure : "",
                "current_mcp_failure": NativeSummaryProfile.isRoot(snapshot.classes) && !ShellRowProfile.present(in: snapshot) &&
                    MCPApprovalProfile.present(in: snapshot) ? CurrentApprovalProfile.mcpEvaluation(snapshot, cursorVersion: cursorVersion).failure : "",
                "agent_tray_structure": trayRoot ? AgentTrayProfile.diagnostics(snapshot) : [:],
                "tray_shape": trayRoot ? ScanEvidence.cardShape(snapshot) : [:],
                "native_file_structure": NativeSummaryProfile.isRoot(snapshot.classes) && NativeFileProfile.hasFileSignals(snapshot) ? NativeFileProfile.diagnostics(snapshot) : [:],
                "summary_shape": NativeSummaryProfile.isRoot(snapshot.classes) ? ScanEvidence.cardShape(snapshot) : [:],
                "shell_row_structure": FileApprovalProfile.isRow(snapshot.classes) && ShellRowProfile.present(in: snapshot) ? ShellRowProfile.diagnostics(snapshot, cursorVersion: cursorVersion) : [:],
                "file_structure": FileApprovalProfile.isRow(snapshot.classes) && !MCPApprovalProfile.present(in: snapshot) && !ShellRowProfile.present(in: snapshot) ? FileApprovalProfile.diagnostics(snapshot, cursorVersion: cursorVersion) : [:],
                "mcp_structure": MCPApprovalProfile.present(in: snapshot) ? MCPApprovalProfile.diagnostics(snapshot, cursorVersion: cursorVersion) : [:]])
            return
        }
        if let expectedRun, !access.same(expectedRun, elements[match.approveIndex]) {
            result.truncated = true
            recordCardDiagnostic(["matched": false, "failure": "run_button_identity_changed"])
            return
        }
        let candidate = LiveCandidate(pid: application.processIdentifier, launchDate: application.launchDate,
            window: window, root: element, allow: elements[match.approveIndex], deny: elements[match.rejectIndex],
            match: match, windowLabel: String(access.text(window, kAXTitleAttribute).prefix(240)))
        let visible = access.visible(candidate)
        if visible && !result.candidates.contains(where: { access.same($0.allow, candidate.allow) && access.same($0.deny, candidate.deny) }) {
            result.candidates.append(candidate)
        }
        recordCardDiagnostic(["nodes": elements.count, "matched": true, "visible": visible,
            "profile": CardProfiles.rootProfile(snapshot) ?? "unknown",
            "native_file_structure": NativeSummaryProfile.isRoot(snapshot.classes) && NativeFileProfile.hasFileSignals(snapshot) ? NativeFileProfile.diagnostics(snapshot) : [:]])
    }

    private func childrenForScan(_ element: AXUIElement) -> [AXUIElement] {
        let read = AXChildReader.children(ofType: AXUIElement.self, owner: element,
            attributes: { access.attributeNames(element) },
            read: { attribute in
                let (error, value) = access.read(element, attribute)
                return (error, value)
            })
        if read.contentsSelfAliases > 0 || read.failure == "AXChildren:self_reference" {
            let role = access.text(element, kAXRoleAttribute)
            let safeRole = ["AXWindow", "AXWebArea", "AXGroup", "AXScrollArea", "AXStaticText", "AXButton"].contains(role) ? role : "other"
            if result.selfReferenceDiagnostics.count < 24 {
                result.selfReferenceDiagnostics.append(["window": currentWindowIndex, "role": safeRole,
                    "attribute": read.failure == "AXChildren:self_reference" ? "AXChildren" : "AXContents",
                    "contents_alias_count": read.contentsSelfAliases, "read_failed": read.failure != nil])
            }
        }
        if let failure = read.failure {
            result.readErrors[failure, default: 0] += 1
            result.truncated = true
            return []
        }
        result.contentsSelfAliases += read.contentsSelfAliases
        if read.skippedUnadvertisedContents { result.unadvertisedContentsSkips += 1 }
        if read.usedContents { result.contentsFallbacks += 1 }
        if read.elements.contains(where: { access.same($0, element) }) {
            result.readErrors["children:self_reference", default: 0] += 1
            result.truncated = true
            return []
        }
        return read.elements
    }

    private func recordCardDiagnostic(_ details: [String: Any]) {
        if result.cardDiagnostics.count < 24 {
            var entry = details
            entry["window_index"] = currentWindowIndex
            result.cardDiagnostics.append(entry)
        }
    }

    private func capture(_ element: AXUIElement, elements: inout [AXUIElement], depth: Int, failure: inout String, headerDescendant: Bool = false, summaryCapture: Bool = false, permitCurrentControls: Bool = false) -> Node? {
        guard depth < 40 else { failure = "depth_limit"; return nil }
        guard elements.count < ApprovalPolicy.maximumCardNodes else { failure = "node_limit"; return nil }
        guard ProcessInfo.processInfo.systemUptime < deadline else { failure = "scan_deadline"; return nil }
        guard !elements.contains(where: { access.same($0, element) }) else { failure = "duplicate_element"; return nil }
        elements.append(element)
        let role = access.text(element, kAXRoleAttribute)
        var node = Node(role: role, classes: access.classes(element), identifier: access.text(element, kAXIdentifierAttribute),
                        enabled: access.flag(element, kAXEnabledAttribute, fallback: role != kAXButtonRole))
        if headerDescendant || MCPApprovalProfile.isTextRegion(node) || ShellRowProfile.isTextRegion(node) || [kAXStaticTextRole, kAXTextAreaRole, kAXButtonRole, kAXPopUpButtonRole].contains(role) {
            let label = access.label(element)
            guard label.count <= 12000 else { failure = "text_limit"; return nil }
            node.label = label
        }
        if summaryCapture {
            guard let fields = access.summaryFields(element, role: role, permitCurrentControls: permitCurrentControls) else {
                access.noteSummaryFailure(index: elements.count - 1)
                failure = "summary_sources_or_actions"; return nil
            }
            node.sourceFields = fields
        }
        for child in childrenForScan(element) {
            guard let captured = capture(child, elements: &elements, depth: depth + 1, failure: &failure,
                                         headerDescendant: headerDescendant || CompactFileHeader.isHeader(node) || ShellRowProfile.isTextRegion(node) || MCPApprovalProfile.isTextRegion(node),
                                         summaryCapture: summaryCapture,
                                         permitCurrentControls: permitCurrentControls) else { return nil }
            node.children.append(captured)
        }
        return node
    }
}
