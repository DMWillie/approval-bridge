import Cocoa
import ApplicationServices

/// Injectable boundary for the production scanner; tests never contact another application.
struct AXSource {
    var read: (AXUIElement, String) -> (AXError, CFTypeRef?)
    var names: (AXUIElement) -> (AXError, [String]?)
    var actions: (AXUIElement) -> (AXError, [String]?)

    static var system: AXSource {
        AXSource(read: { element, attribute in
            var value: CFTypeRef?
            let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
            return (error, value)
        }, names: { element in
            var value: CFArray?
            let error = AXUIElementCopyAttributeNames(element, &value)
            return (error, value as? [String])
        }, actions: { element in
            var value: CFArray?
            let error = AXUIElementCopyActionNames(element, &value)
            return (error, value as? [String])
        })
    }
}

final class AXAccess {
    let source: AXSource
    private(set) var readErrors: [String: Int] = [:]
    private var nameCache: [AXUIElement: (AXError, [String]?)] = [:]
    private var caching = false
    let evidence = ScanEvidence()
    init(source: AXSource = .system) { self.source = source }
    func beginScan() { readErrors = [:]; nameCache = [:]; evidence.reset(); caching = true }
    private func failure(_ attribute: String, _ reason: String) { readErrors[attribute + ":" + reason, default: 0] += 1 }

    private func declaredValue(_ element: AXUIElement, _ attribute: String, required: Bool = false) -> CFTypeRef? {
        let (error, names) = attributeNames(element)
        guard error == .success, let names else { failure("attribute_names", String(error.rawValue)); return nil }
        guard names.contains(attribute) else {
            if required { failure(attribute, "missing_required") }
            return nil
        }
        let (readError, value) = read(element, attribute)
        if readError == .noValue && !required { return nil }
        guard readError == .success, let value else { failure(attribute, String(readError.rawValue)); return nil }
        return value
    }

    func read(_ element: AXUIElement, _ attribute: String) -> (AXError, CFTypeRef?) {
        let (error, value) = source.read(element, attribute)
        evidence.recordRead(element, attribute: attribute, error: error, value: value)
        return (error, error == .success ? value : nil)
    }
    func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? { declaredValue(element, attribute) }
    func text(_ element: AXUIElement, _ attribute: String) -> String {
        guard let value = declaredValue(element, attribute, required: attribute == kAXRoleAttribute) else { return "" }
        guard let text = value as? String else { failure(attribute, "invalid_string"); return "" }
        if attribute == kAXRoleAttribute && text.isEmpty { failure(attribute, "empty_role") }
        return text
    }
    func attributeNames(_ element: AXUIElement) -> (AXError, [String]?) {
        if caching, let entry = nameCache[element] { return entry }
        let entry = source.names(element)
        if caching { nameCache[element] = entry }
        return entry
    }
    func attributes(_ element: AXUIElement) -> [String] { attributeNames(element).1 ?? [] }
    func flag(_ element: AXUIElement, _ attribute: String, fallback: Bool = false) -> Bool {
        guard let value = declaredValue(element, attribute) else { return fallback }
        guard CFGetTypeID(value) == CFBooleanGetTypeID(), let flag = value as? Bool else {
            failure(attribute, "invalid_boolean"); return false
        }
        return flag
    }
    func classes(_ element: AXUIElement) -> [String] {
        guard let raw = declaredValue(element, "AXDOMClassList") else { return [] }
        if let values = raw as? [String] { return Array(Set(values)).sorted() }
        if let text = raw as? String { return Array(Set(text.split(whereSeparator: \.isWhitespace).map(String.init))).sorted() }
        failure("AXDOMClassList", "invalid_type")
        return []
    }
    func label(_ element: AXUIElement) -> String {
        let role = text(element, kAXRoleAttribute)
        if role == kAXStaticTextRole || role == kAXTextAreaRole {
            if let raw = declaredValue(element, kAXValueAttribute) {
                guard let value = raw as? String else { failure(kAXValueAttribute, "invalid_string"); return "" }
                return value
            }
        }
        let title = text(element, kAXTitleAttribute)
        let description = text(element, kAXDescriptionAttribute)
        let titleUsable = !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let descriptionUsable = !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if role == kAXButtonRole, titleUsable, descriptionUsable,
           ApprovalPolicy.buttonLabel(title) != ApprovalPolicy.buttonLabel(description) {
            failure("button_label", "conflicting_sources")
            return ""
        }
        if titleUsable { return title }
        if descriptionUsable { return description }
        let value = text(element, kAXValueAttribute)
        if !value.isEmpty { return value }
        return role == kAXStaticTextRole ? title : ""
    }
    private(set) var summaryFieldDiagnostic: [String: Any] = [:]
    func noteSummaryFailure(index: Int) { summaryFieldDiagnostic["element_index"] = index }

    /// `permitCurrentControls` is only set for 3.34.23 native-card roots. It lets menu wrappers and
    /// menu triggers carry AXPress as recorded metadata; profiles still decide whether that shape is allowed,
    /// and only the exact native Run/Skip buttons can ever become press targets.
    func summaryFields(_ element: AXUIElement, role: String, permitCurrentControls: Bool = false) -> [String: String]? {
        let safeRoles = ["AXGroup", "AXStaticText", "AXButton", "AXLink", "AXImage", "AXPopUpButton"]
        summaryFieldDiagnostic = ["role": safeRoles.contains(role) ? role : "other", "current_controls_permitted": permitCurrentControls]
        func reject(_ reason: String) -> [String: String]? {
            summaryFieldDiagnostic["failure"] = reason
            return nil
        }
        var fields: [String: String] = [:]
        var kinds: [String: String] = [:]
        for attribute in [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute] {
            let value = text(element, attribute)
            kinds[attribute] = ScanEvidence.kind(value)
            summaryFieldDiagnostic["source_kinds"] = kinds
            guard value.utf8.count <= 12000 else { return reject("text_limit") }
            fields[attribute] = value
        }
        guard readErrors.isEmpty else { return reject("attribute_read_error") }
        let texts = fields.values.filter { !$0.isEmpty }.map { role == kAXButtonRole ? ApprovalPolicy.buttonLabel($0) : $0 }
        let menuTrigger = permitCurrentControls && role == kAXPopUpButtonRole
        guard menuTrigger || Set(texts).count <= 1 else { return reject("conflicting_text_sources") }
        guard !flag(element, "AXHidden") else { return reject("hidden_node") }
        let (error, actions) = source.actions(element)
        summaryFieldDiagnostic["actions_error"] = error.rawValue
        guard error == .success, let actions else { return reject("action_read_error") }
        let known = ["AXPress", "AXShowMenu", "AXScrollToVisible"]
        summaryFieldDiagnostic["action_kinds"] = actions.prefix(8).map { known.contains($0) ? $0 : "other" }
        summaryFieldDiagnostic["action_count"] = actions.count
        guard actions.count <= 8 else { return reject("action_limit") }
        let settingsLink = role == "AXLink" && NativeFileProfile.settingsClasses.isSubset(of: Set(classes(element)))
        let currentControl = permitCurrentControls && (role == "AXGroup" || role == kAXPopUpButtonRole)
        guard actions.allSatisfy({ $0 == "AXScrollToVisible" || $0 == "AXShowMenu" ||
            ((role == kAXButtonRole || settingsLink || currentControl) && $0 == kAXPressAction) }) else { return reject("unsupported_action") }
        fields["actions"] = actions.sorted().joined(separator: ",")
        guard readErrors.isEmpty else { return reject("attribute_read_error") }
        summaryFieldDiagnostic["failure"] = "none"
        return fields
    }

    func rect(_ element: AXUIElement) -> CGRect? {
        guard let position = declaredValue(element, kAXPositionAttribute, required: true),
              let size = declaredValue(element, kAXSizeAttribute, required: true) else { return nil }
        guard CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else {
            failure("geometry", "invalid_type"); return nil
        }
        var point = CGPoint.zero
        var dimensions = CGSize.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &point),
              AXValueGetValue(size as! AXValue, .cgSize, &dimensions),
              point.x.isFinite, point.y.isFinite, dimensions.width.isFinite, dimensions.height.isFinite else {
            failure("geometry", "invalid_value"); return nil
        }
        guard dimensions.width > 0, dimensions.height > 0 else { return nil }
        return CGRect(origin: point, size: dimensions)
    }
    func hasPress(_ element: AXUIElement) -> Bool {
        let (error, names) = source.actions(element)
        guard error == .success, let names else { failure("action_names", String(error.rawValue)); return false }
        return names.contains(kAXPressAction)
    }
    func same(_ a: AXUIElement, _ b: AXUIElement) -> Bool { CFEqual(a, b) }
    func visible(_ candidate: LiveCandidate) -> Bool {
        guard !flag(candidate.window, kAXMinimizedAttribute), !flag(candidate.window, "AXHidden"),
              !flag(candidate.root, "AXHidden"),
              let window = rect(candidate.window), let root = rect(candidate.root),
              let allow = rect(candidate.allow), let deny = rect(candidate.deny),
              window.intersects(root), window.contains(allow), window.contains(deny),
              !flag(candidate.allow, "AXHidden"), !flag(candidate.deny, "AXHidden") else { return false }
        return hasPress(candidate.allow) && hasPress(candidate.deny)
    }
}

let AXRead = AXAccess()

struct AXScanTarget {
    let root: AXUIElement
    let processIdentifier: pid_t
    let launchDate: Date?
    let version: String?
}

struct AXScanEnvironment {
    var trusted: () -> Bool
    var target: () -> AXScanTarget?
    var activate: (AXUIElement) -> AXError
}
