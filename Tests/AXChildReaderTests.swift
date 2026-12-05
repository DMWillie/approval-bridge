import Foundation
import ApplicationServices

enum AXChildReaderTests {
    static func run() {
        let children = kAXChildrenAttribute
        let contents = kAXContentsAttribute

        func sample(_ names: [String]?, error: AXError = .success,
                    values: [String: (AXError, Any?)] = [:]) -> (AXChildReadResult<String>, [String]) {
            var calls: [String] = []
            let result = AXChildReader.children(ofType: String.self, attributes: { (error, names) }, read: { key in
                calls.append(key)
                return values[key] ?? (.failure, nil)
            })
            return (result, calls)
        }

        let leaf = sample([children], values: [children: (.success, [String]())])
        Tests.check(leaf.0.failure == nil && leaf.0.elements.isEmpty, "advertised empty Children is a complete leaf")
        Tests.check(leaf.1 == [children], "never query missing AXContents even if that query would return -25200")
        Tests.check(leaf.0.skippedUnadvertisedContents, "count skipped optional Contents without reporting an AX error")
        let noAttributes = sample([])
        Tests.check(noAttributes.0.failure == nil && noAttributes.1.isEmpty, "leaf with no child attributes performs no value reads")
        let noValue = sample([children], values: [children: (.noValue, nil)])
        Tests.check(noValue.0.failure == nil && noValue.1 == [children], "documented noValue for Children is an empty leaf")

        let normal = sample([children, contents], values: [children: (.success, ["child"]), contents: (.success, ["child"])])
        Tests.check(normal.0.elements == ["child"] && normal.1 == [children, contents], "both advertised branches read even when Children nonempty")
        Tests.check(!normal.0.usedContents, "overlapping Contents does not duplicate an existing child")
        let disjoint = sample([children, contents], values: [children: (.success, ["toolbar"]), contents: (.success, ["approval"])])
        Tests.check(disjoint.0.elements == ["toolbar", "approval"] && disjoint.0.usedContents, "disjoint Contents approval not hidden by toolbar children")
        let lateFailure = sample([children, contents], values: [children: (.success, ["toolbar"]), contents: (.cannotComplete, nil)])
        Tests.check(lateFailure.0.failure != nil && lateFailure.0.elements.isEmpty, "partial success never returned when other advertised branch failed")
        let fallback = sample([children, contents], values: [children: (.success, [String]()), contents: (.success, ["content"])])
        Tests.check(fallback.0.elements == ["content"] && fallback.1 == [children, contents], "declared Contents is read after empty Children")
        Tests.check(fallback.0.usedContents && fallback.0.failure == nil, "declared Contents fallback remains supported")
        let contentsOnly = sample([contents], values: [contents: (.success, ["content"])])
        Tests.check(contentsOnly.1 == [contents] && contentsOnly.0.elements == ["content"], "Contents-only container does not probe unsupported Children")
        let emptyFallback = sample([children, contents], values: [children: (.noValue, nil), contents: (.noValue, nil)])
        Tests.check(emptyFallback.0.failure == nil && emptyFallback.0.elements.isEmpty, "declared noValue fields represent a complete empty container")

        for error in [AXError.failure, .cannotComplete, .apiDisabled, .invalidUIElement, .attributeUnsupported] {
            let enumeration = sample(nil, error: error)
            Tests.check(enumeration.0.failure != nil && enumeration.1.isEmpty, "enumeration failure never becomes unsupported-attribute success: \(error.rawValue)")
            let failedChild = sample([children, contents], values: [children: (error, nil), contents: (.success, ["hidden"])])
            Tests.check(failedChild.0.failure != nil && failedChild.1 == [children], "failed advertised Children cannot fall through and hide a branch: \(error.rawValue)")
            let failedContents = sample([children, contents], values: [children: (.success, [String]()), contents: (error, nil)])
            Tests.check(failedContents.0.failure != nil && failedContents.0.elements.isEmpty, "failed advertised Contents still blocks the scan: \(error.rawValue)")
        }
        let missingNames = sample(nil)
        Tests.check(missingNames.0.failure != nil && missingNames.1.isEmpty, "successful attribute enumeration with malformed result is rejected")
        for value: Any? in [nil, "not-an-array", [1, 2], ["key": "value"]] {
            let malformed = sample([contents], values: [contents: (.success, value)])
            Tests.check(malformed.0.failure != nil, "wrong type or nil successful Contents cannot be treated as an empty leaf")
        }
        let huge = sample([children], values: [children: (.success, Array(repeating: "node", count: 10001))])
        Tests.check(huge.0.failure != nil, "oversized direct children fail closed")
        let duplicated = sample([children, children, contents, contents], values: [children: (.success, [String]()), contents: (.success, ["x"])])
        Tests.check(duplicated.1 == [children, contents], "duplicate advertised names do not cause duplicate traversal")

        var leavesComplete = true
        var contentsQueries = 0
        for _ in 0..<640 {
            let result = AXChildReader.children(ofType: String.self, attributes: { (.success, [children]) }, read: { key in
                if key == contents { contentsQueries += 1; return (.failure, nil) }
                return (.success, [String]())
            })
            leavesComplete = leavesComplete && result.failure == nil
        }
        Tests.check(leavesComplete && contentsQueries == 0, "640 ordinary leaves no longer poison a complete scan")
        let completeState = ApprovalPolicy.scanState(candidateCount: 1, complete: leavesComplete, scannedWindows: 1, rendererNodes: 640)
        Tests.check(completeState == "recognized_terminal_approval", "optional attribute absence does not suppress an otherwise valid approval")
        let realFailure = sample([contents], values: [contents: (.failure, nil)])
        let failedState = ApprovalPolicy.scanState(candidateCount: 1, complete: realFailure.0.failure == nil, scannedWindows: 1, rendererNodes: 640)
        Tests.check(failedState == "scan_incomplete_no_click", "real branch read failure still prevents clicking an apparent unique approval")
        let aliases = AXChildReader.children(ofType: String.self, owner: "parent", attributes: { (.success, [children, contents]) }, read: { key in
            (.success, key == children ? ["approval1"] : ["parent", "approval2", "parent", "approval1"])
        })
        Tests.check(aliases.elements == ["approval1", "approval2"] && aliases.failure == nil, "only self Contents edge is removed; every independent child remains")
        Tests.check(aliases.contentsSelfAliases == 2 && aliases.usedContents, "alias provenance and count remain visible")
        let bad = AXChildReader.children(ofType: String.self, owner: "parent", attributes: { (.success, [children, contents]) }, read: { _ in (.success, ["parent", "approval"]) })
        Tests.check(bad.failure == "AXChildren:self_reference" && bad.elements.isEmpty, "Children self loop is never forgiven by Contents normalization")
        let malformed = AXChildReader.children(ofType: String.self, owner: "parent", attributes: { (.success, [contents]) }, read: { _ in (.success, ["parent", 3] as [Any]) })
        Tests.check(malformed.failure != nil && malformed.contentsSelfAliases == 0, "full array type validated before alias handling")
        let oversized = AXChildReader.children(ofType: String.self, owner: "parent", attributes: { (.success, [contents]) }, read: { _ in (.success, Array(repeating: "parent", count: 10001)) })
        Tests.check(oversized.failure != nil && oversized.contentsSelfAliases == 0, "array size bound cannot be bypassed with self aliases")
        let noOwner = AXChildReader.children(ofType: String.self, attributes: { (.success, [contents]) }, read: { _ in (.success, ["parent"]) })
        Tests.check(noOwner.elements == ["parent"] && noOwner.contentsSelfAliases == 0, "absence of owner never triggers guess-based removal")
    }
}
