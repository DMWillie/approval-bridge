import Foundation
import ApplicationServices

struct AXChildReadResult<Element> {
    var elements: [Element] = []
    var usedContents = false
    var skippedUnadvertisedContents = false
    var contentsSelfAliases = 0
    var failure: String?
}

/// Attribute absence is normal; failure to enumerate or read an advertised attribute is not.
enum AXChildReader {
    static func children<Element: Hashable>(
        ofType: Element.Type,
        owner: Element? = nil,
        attributes: () -> (AXError, [String]?),
        read: (String) -> (AXError, Any?)
    ) -> AXChildReadResult<Element> {
        var result = AXChildReadResult<Element>()
        let (error, names) = attributes()
        guard error == .success, let names else {
            result.failure = error == .success ? "attribute_names:invalid_type" : "attribute_names:\(error.rawValue)"
            return result
        }
        let supported = Set(names)
        var collected: [Element] = []
        var seen = Set<Element>()
        for attribute in [kAXChildrenAttribute, kAXContentsAttribute] {
            guard supported.contains(attribute) else {
                if attribute == kAXContentsAttribute { result.skippedUnadvertisedContents = true }
                continue
            }
            let (readError, value) = read(attribute)
            if readError == .noValue { continue }
            guard readError == .success else {
                result.failure = "\(attribute):\(readError.rawValue)"
                return result
            }
            guard let elements = value as? [Element], elements.count <= 10000 else {
                result.failure = "\(attribute):invalid_or_oversized_array"
                return result
            }
            for element in elements {
                if let owner, element == owner {
                    guard attribute == kAXContentsAttribute else {
                        result.failure = "AXChildren:self_reference"
                        return result
                    }
                    result.contentsSelfAliases += 1
                    continue
                }
                guard seen.insert(element).inserted else { continue }
                guard collected.count < 10000 else {
                    result.failure = "combined_children:oversized_array"
                    return result
                }
                collected.append(element)
                if attribute == kAXContentsAttribute { result.usedContents = true }
            }
        }
        result.elements = collected
        return result
    }
}
