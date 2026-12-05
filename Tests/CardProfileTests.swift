import Foundation

enum CardProfileTests {
    static func fixture() -> Node {
        Node(role: "AXGroup", classes: [CardProfiles.toolCard], children: [
            Node(role: "AXGroup", classes: [CardProfiles.body], children: [
                Node(role: "AXGroup", classes: ["ui-shell-tool-call__token--plain"], children: [
                    Node(role: "AXStaticText", label: "printf SAFE_PROFILE_TEST")
                ]),
                Node(role: "AXButton", classes: [CardProfiles.skip], label: "Skip"),
                Node(role: "AXButton", classes: [CardProfiles.run], label: "Run ⏎")
            ])
        ])
    }

    static func run() {
        let good = fixture()
        let match = ApprovalPolicy.match(good)
        Tests.check(match != nil, "pending native Run/Skip survives omitted AX shell wrapper")
        Tests.check(match?.approveIndex == 5 && match?.rejectIndex == 4, "flattened profile preserves exact native button indices")
        Tests.check(match?.content == "printf SAFE_PROFILE_TEST", "fallback command content comes from this card")
        Tests.check((0..<50).allSatisfy { _ in ApprovalPolicy.match(good) == match }, "fallback fingerprint stable across scans")
        var invalid = good
        invalid.classes = []
        Tests.check(ApprovalPolicy.match(invalid) == nil, "arbitrary AX group with Run/Skip is not a tool card")
        invalid = good
        invalid.role = "AXWebArea"
        Tests.check(ApprovalPolicy.match(invalid) == nil, "whole web area cannot be an approval card")
        invalid = good
        invalid.children[0].classes = []
        Tests.check(ApprovalPolicy.match(invalid) == nil, "missing native body is not matched")
        invalid = good
        invalid.children[0].children[0].classes = []
        Tests.check(ApprovalPolicy.match(invalid) == nil, "plain chat text without shell token marker is rejected")
        invalid = good
        invalid.children[0].children[0].children[0].label = " "
        Tests.check(ApprovalPolicy.match(invalid) == nil, "missing shell command is rejected")
        invalid = good
        invalid.children[0].children[2].enabled = false
        Tests.check(ApprovalPolicy.match(invalid) == nil, "fallback disabled Run rejected")
        invalid = good
        invalid.children[0].children[1].enabled = false
        Tests.check(ApprovalPolicy.match(invalid) == nil, "fallback disabled Skip rejected")
        invalid.children.append(Node(role: "AXButton", classes: [CardProfiles.skip], label: "Skip"))
        Tests.check(ApprovalPolicy.match(invalid) == nil, "outside enabled Skip cannot replace disabled body Skip")
        invalid = good
        invalid.children[0].children[2].enabled = false
        invalid.children.append(Node(role: "AXButton", classes: [CardProfiles.run], label: "Run"))
        Tests.check(ApprovalPolicy.match(invalid) == nil, "outside enabled Run cannot replace disabled body Run")
        invalid = good
        invalid.children.append(Node(role: "AXButton", classes: [CardProfiles.run], label: "Run", enabled: false))
        Tests.check(ApprovalPolicy.match(invalid) == nil, "even a disabled outside duplicate fails the unique button constraint")
        invalid = good
        invalid.children[0].children[2].label = "Always Run"
        Tests.check(ApprovalPolicy.match(invalid) == nil, "fallback never selects permanent allow")
        invalid = good
        invalid.children[0].children[2].classes = []
        Tests.check(ApprovalPolicy.match(invalid) == nil, "matching text without native button marker rejected")
        invalid = good
        invalid.children[0].children.append(invalid.children[0].children[2])
        Tests.check(ApprovalPolicy.match(invalid) == nil, "fallback multiple native Run buttons rejected")
        invalid = good
        invalid.children[0].children.append(Node(role: "AXStaticText", classes: ["ui-shell-tool-call__output"], label: "finished"))
        Tests.check(ApprovalPolicy.match(invalid) == nil, "completed command output cannot be reused as pending approval")
        invalid = good
        invalid.children.append(good)
        Tests.check(ApprovalPolicy.match(invalid) == nil, "nested tool cards rejected rather than mixing commands")
        invalid = good
        let run = invalid.children[0].children.removeLast()
        invalid.children.append(run)
        Tests.check(ApprovalPolicy.match(invalid) == nil, "Run outside the command body is rejected")
        invalid = good
        invalid.children.append(Node(role: "AXGroup", classes: [CardProfiles.body]))
        Tests.check(ApprovalPolicy.match(invalid) == nil, "multiple command bodies rejected")
        invalid = good
        invalid.children[0].children[0].children[0].label = "printf CHANGED"
        Tests.check(ApprovalPolicy.match(invalid)?.fingerprint != match?.fingerprint, "changed command invalidates old fallback approval")
        Tests.check(CardProfiles.isInspectableRoot([CardProfiles.toolCard]), "precise fallback root is eligible for inspection only")
        Tests.check(!CardProfiles.isInspectableRoot(["editor", "Run"]), "unrelated ancestor cannot become fallback root")
    }
}
