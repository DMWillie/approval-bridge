import Foundation

enum FileApprovalTests {
    static func fixture(action: String = "Edit", path: String = "/example/outside/project.txt", reason: String = FileApprovalProfile.editReason) -> Node {
        Node(role: "AXGroup", classes: [FileApprovalProfile.row, FileApprovalProfile.transcriptRow], children: [
            Node(role: "AXGroup", classes: [FileApprovalProfile.line], children: [
                Node(role: "AXStaticText", classes: [FileApprovalProfile.actionClass], label: action),
                Node(role: "AXStaticText", classes: [FileApprovalProfile.pathClass], label: path)
            ]),
            Node(role: "AXGroup", children: [
                Node(role: "AXButton", classes: ["ui-button"], label: "Skip"),
                Node(role: "AXButton", classes: ["ui-button"], label: "Run ⏎")
            ]),
            Node(role: "AXStaticText", label: reason),
            Node(role: "AXButton", classes: [FileApprovalProfile.settingsClass], label: "Settings")
        ])
    }

    static func run() {
        let good = fixture()
        let match = ApprovalPolicy.match(good)
        Tests.check(match != nil && match?.kind == .fileEdit, "outside-workspace Edit is a distinct approval kind")
        Tests.check(match?.approveIndex == 6 && match?.rejectIndex == 5, "file buttons bind to exact indices in the same row")
        Tests.check(match?.content.contains("/example/outside/project.txt") == true, "file approval shows the full target path")
        Tests.check(match?.content.contains("修改详情未在此卡片公开") == true, "file approval discloses that proposed bytes are not verified")
        Tests.check((0..<20).allSatisfy { _ in ApprovalPolicy.match(good) == match }, "file row snapshot fingerprint is deterministic")
        for action in ["Write", "Create"] {
            Tests.check(ApprovalPolicy.match(fixture(action: action, reason: FileApprovalProfile.createReason))?.kind == .fileCreate,
                        "file creation supported only with matching native creation warning: \(action)")
        }
        Tests.check(ApprovalPolicy.match(fixture(action: "Write")) == nil, "creation cannot inherit an edit reason")
        Tests.check(ApprovalPolicy.match(fixture(action: "Delete")) == nil, "delete is outside the supported file scope")
        Tests.check(ApprovalPolicy.match(fixture(action: "Read")) == nil, "read is not misclassified as editing")
        for path in ["/example/outside/project.txt ", "/example/outside/project.txt\n", " /example/outside/project.txt", "/example/outside/project.txt\t", "relative.txt", "~/file.txt", "/", "/tmp/", "//server/file", "/tmp/../file", "/tmp/./file", "/tmp/fi…le", "/tmp/.../file", "/tmp/\nfile", "/tmp/\u{202E}file", "/tmp/\\file"] {
            Tests.check(ApprovalPolicy.match(fixture(path: path)) == nil, "incomplete or ambiguous target rejected: \(path.debugDescription)")
        }
        Tests.check(ApprovalPolicy.match(fixture(path: "/example/folder with spaces/文件.txt")) != nil, "complete Unicode path with ordinary spaces is preserved")
        Tests.check(ApprovalPolicy.match(fixture(reason: "This edits a protected config file.")) == nil, "protected config requires a separate verified profile")
        Tests.check(ApprovalPolicy.match(fixture(reason: "Please approve this action")) == nil, "ordinary chat warning cannot impersonate native file protection")
        var changed = good
        changed.classes = [FileApprovalProfile.row]
        Tests.check(ApprovalPolicy.match(changed) == nil, "both transcript row markers required")
        changed = good
        changed.role = "AXWebArea"
        Tests.check(ApprovalPolicy.match(changed) == nil, "whole webpage cannot become a file approval")
        changed = good
        changed.children[0].classes = []
        Tests.check(ApprovalPolicy.match(changed) == nil, "native tool line required")
        changed = good
        changed.children[0].children[1].classes = []
        Tests.check(ApprovalPolicy.match(changed) == nil, "full path must come from native details field")
        changed = good
        changed.children[3].classes = []
        Tests.check(ApprovalPolicy.match(changed) == nil, "native safety settings marker required")
        changed = good
        changed.children[1].children[1].enabled = false
        Tests.check(ApprovalPolicy.match(changed) == nil, "queued or disabled Run cannot be approved")
        changed = good
        changed.children[1].children[0].enabled = false
        Tests.check(ApprovalPolicy.match(changed) == nil, "disabled Skip rejects the entire pair")
        changed = good
        changed.children[1].children[1].label = "Always Run"
        Tests.check(ApprovalPolicy.match(changed) == nil, "file approval never selects persistent permission")
        changed = good
        changed.children[1].children[1].classes = []
        Tests.check(ApprovalPolicy.match(changed) == nil, "Run text alone is insufficient")
        changed = good
        changed.children[1].children.append(changed.children[1].children[1])
        Tests.check(ApprovalPolicy.match(changed) == nil, "two Run buttons never imply approve both")
        changed = good
        changed.children.append(good)
        Tests.check(ApprovalPolicy.match(changed) == nil, "nested or combined pending rows cannot be merged")
        changed = good
        changed.children.append(changed.children[0])
        Tests.check(ApprovalPolicy.match(changed) == nil, "two target paths cannot share one approval")
        changed = good
        changed.children.append(Node(role: "AXTextArea", label: "editable input"))
        Tests.check(ApprovalPolicy.match(changed) == nil, "editable composer input is never an approval")
        changed = good
        changed.children.append(Node(role: "AXLink", label: "Run"))
        Tests.check(ApprovalPolicy.match(changed) == nil, "chat link cannot participate in file gate")
        let other = ApprovalPolicy.match(fixture(path: "/example/outside/other.txt"))
        Tests.check(other?.fingerprint != match?.fingerprint, "target file change invalidates prior approval")
        let create = ApprovalPolicy.match(fixture(action: "Write", reason: FileApprovalProfile.createReason))!
        Tests.check(create != match, "Edit and Write decisions cannot be interchanged")
        let request = IslandProtocol.request(id: UUID(), content: create.content, windowLabel: "isolated", rejectLabel: "Skip", kind: create.kind)
        let intervention = request["intervention"] as! [String: Any]
        Tests.check((intervention["title"] as? String)?.contains("文件创建") == true, "island title does not falsely describe file creation as a terminal command")
        Tests.check(((request["metadata"] as? [String: String])?["approval_kind"]) == "fileCreate", "protocol carries exact file type")
        Tests.check((intervention["options"] as? [[String: String]])?.map { $0["id"]! } == ["approve", "deny"], "file approval only offers one-time allow and deny")
        let diagnostics = FileApprovalProfile.diagnostics(good)
        Tests.check(diagnostics["buttons"] == 3 && diagnostics["path_fields"] == 1, "file diagnostics contain only expected structure counts")
        Tests.check(!String(describing: diagnostics).contains("/example/"), "file diagnostics never store the target path")
        let independent = [good, fixture(path: "/example/second.txt")].compactMap { ApprovalPolicy.match($0) }
        Tests.check(ApprovalPolicy.scanState(candidateCount: independent.count, complete: true, scannedWindows: 1, rendererNodes: 1) == "ambiguous_multiple_approvals", "two independent pending file rows are not approved as a batch")
        var wrongKind = match!
        wrongKind.kind = .terminal
        Tests.check(wrongKind != match!, "approval type remains part of final snapshot equality")
    }
}
