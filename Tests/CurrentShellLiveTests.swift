import Foundation
import ApplicationServices

/// 1:1 replica of the live Cursor 3.34.23 pending shell card captured by v21 (118 AX nodes, sanitized shape only).
/// Built from the installed `ShellToolCallView` renderer: header row, header menu island, command code,
/// mode menu island, Skip/Run, external risk reason. No real Cursor or Ping Island control is touched.
enum CurrentShellLiveTests {
    static let liveSignature = "-1|0|AXGroup|2|empty||S|1;0|1|AXGroup|1|empty|||1;1|2|AXGroup|1|empty||C|1;2|3|AXGroup|1|empty|||1;3|4|AXGroup|1|other|ui-shell-tool-call,ui-shell-tool-call--pending||1;4|5|AXGroup|6|empty|||1;5|6|AXGroup|2|empty|||1;6|7|AXStaticText|0|other|||1;6|7|AXStaticText|0|other|||1;5|6|AXGroup|1|empty|||1;9|7|AXGroup|1|empty|||1;10|8|AXPopUpButton|0|other|||1;5|6|AXGroup|99|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;12|7|AXStaticText|0|empty|||1;12|7|AXStaticText|0|other|||1;5|6|AXGroup|1|empty|||1;112|7|AXPopUpButton|0|other|ui-button||1;5|6|AXButton|0|skip|ui-button,ui-shell-tool-call__skip-btn||1;5|6|AXButton|0|run|ui-button,ui-shell-tool-call__run-btn||1;0|1|AXGroup|1|empty||R|1;116|2|AXStaticText|0|other|||1"
    static let rootClasses = ["ui-1dmfy5v", "ui-1n2onr6", "ui-c8icb0", "ui-euugli", "ui-h8yej3", "ui-ufnvkl"]
    static let outerClasses = ["ui-1n2onr6", "ui-1vjfegm", "ui-euugli"]
    static let shellClasses = ["ui-11gwrf7", "ui-1n2onr6"]
    static let innerClasses = ["ui-1n2onr6", "ui-1vjfegm"]
    static let bodyClasses = ["ui--default-marker", "ui-10y1rkc", "ui-1bcdmom", "ui-1erm4r8", "ui-1k57tk5", "ui-1laz636", "ui-1t137rt", "ui-5q1fac", "ui-njsko4", "ui-shell-tool-call", "ui-shell-tool-call--pending"]
    static let cardClasses = ["ui--default-marker", "ui-11wx47w", "ui-13fuv20", "ui-15bjb6t", "ui-16448hl", "ui-178xt8z", "ui-19ypqd9", "ui-1heor9g", "ui-1ih835e", "ui-1n2onr6", "ui-1pd3egz", "ui-1pkpdue", "ui-1q0q8m5", "ui-1qjc9v5", "ui-1qlqyl8", "ui-1rbfygt", "ui-1rzsz3d", "ui-32b0ac", "ui-5d1s6d", "ui-78zum5", "ui-9f619", "ui-b3r6kr", "ui-ccbpao", "ui-dpxx8g", "ui-dt5ytf", "ui-e0pwq", "ui-euugli", "ui-g7h5cd", "ui-hva7bn", "ui-jb2p0i", "ui-m93sqd", "ui-oex33d", "ui-s1s249", "ui-so031l"]
    static let skipClasses = ["ui--default-marker", "ui-10ch5e", "ui-111ni6s", "ui-11wthnw", "ui-147kwkl", "ui-14iu9ww", "ui-16shgaf", "ui-17og37h", "ui-18d9i69", "ui-19bzwdx", "ui-1c1uobl", "ui-1c4vz4f", "ui-1cpbp8e", "ui-1e1xjh9", "ui-1e1y6u3", "ui-1e31so2", "ui-1eont2s", "ui-1gwrc9l", "ui-1h31wig", "ui-1j1ks5o", "ui-1ja60sm", "ui-1jrhkxx", "ui-1k57tk5", "ui-1luhpj5", "ui-1m1144u", "ui-1mruliz", "ui-1rghiip", "ui-1t137rt", "ui-1tpdiw2", "ui-1twq3x9", "ui-1ucl2ju", "ui-1uczgqu", "ui-1v3oqsu", "ui-1w18epr", "ui-1wfafhr", "ui-1wfwxd8", "ui-1x77wit", "ui-1xm47i", "ui-1xnt5ni", "ui-1y0btm7", "ui-1ypdohk", "ui-1yupr9i", "ui-28dmf3", "ui-2akfpl", "ui-2b8uid", "ui-2krxs4", "ui-2lah0s", "ui-2ngaw7", "ui-3id928", "ui-3nfvp2", "ui-4vc931", "ui-572mpw", "ui-5q7enl", "ui-6458p5", "ui-67bb7w", "ui-6s0dn4", "ui-7gqb9v", "ui-7mi40u", "ui-87ps6o", "ui-9f619", "ui-9r1u3d", "ui-9v5kkp", "ui-alrmhx", "ui-bcxwum", "ui-button", "ui-dl72j9", "ui-e1kniv", "ui-elcf9h", "ui-exx8yu", "ui-fl15g4", "ui-fq1cfh", "ui-fvdr79", "ui-fzsr76", "ui-g74ub2", "ui-ggy1nq", "ui-gl2jp8", "ui-hqa6pe", "ui-jb2p0i", "ui-k4u55j", "ui-l56j7k", "ui-lh3980", "ui-lkcsql", "ui-lxpv47", "ui-mdwf68", "ui-mjj3su", "ui-mkeg23", "ui-mzrycd", "ui-pkkfsy", "ui-pl9jk8", "ui-qalphj", "ui-qfdz8i", "ui-qygd40", "ui-shell-tool-call__skip-btn", "ui-t2ps8i", "ui-uxw1ft", "ui-v6bjuk", "ui-v853mj", "ui-ve8a38", "ui-vmahel", "ui-vp5bk3", "ui-vu1jfw", "ui-vxqr21", "ui-wqjwyh", "ui-yri2b", "ui-zik83n"]
    static let runClasses = ["ui--default-marker", "ui-10adlnh", "ui-10pqduv", "ui-10rfvjz", "ui-118eson", "ui-11cxdkh", "ui-11wthnw", "ui-11xudch", "ui-125v35v", "ui-12r7x5b", "ui-13mqxdu", "ui-13v2mu8", "ui-146npvd", "ui-15uis9z", "ui-16f0lvb", "ui-16zg233", "ui-17r4sjf", "ui-181iy8r", "ui-186emj9", "ui-18d9i69", "ui-18o3eha", "ui-18rr0f6", "ui-197nqx8", "ui-19bzwdx", "ui-19v9xst", "ui-1ahwzi8", "ui-1c4vz4f", "ui-1chhnie", "ui-1ciby5h", "ui-1cpbp8e", "ui-1dpndni", "ui-1e1y6u3", "ui-1emqcbw", "ui-1f1zgjn", "ui-1f8rfv1", "ui-1fhq6wy", "ui-1fm0mwa", "ui-1g91hxu", "ui-1g9fn2x", "ui-1gj4uku", "ui-1gqfdwy", "ui-1hhb92w", "ui-1hvfe8t", "ui-1j1ks5o", "ui-1j6awrg", "ui-1ja60sm", "ui-1jizek4", "ui-1jrhkxx", "ui-1jx1nd6", "ui-1k48kgn", "ui-1k57tk5", "ui-1k8s92z", "ui-1l1fnic", "ui-1labz2y", "ui-1lqjos0", "ui-1m1144u", "ui-1n2onr6", "ui-1nsurhp", "ui-1olvpfz", "ui-1oum4wa", "ui-1p8eww1", "ui-1psmd5w", "ui-1qrne53", "ui-1qs2zoo", "ui-1rghiip", "ui-1ri9faw", "ui-1rsz788", "ui-1s3xcaz", "ui-1s4j0ru", "ui-1s928wv", "ui-1t137rt", "ui-1te75w5", "ui-1tpdiw2", "ui-1twq3x9", "ui-1uczgqu", "ui-1uh4w4t", "ui-1vkr805", "ui-1vv3042", "ui-1w18epr", "ui-1wfafhr", "ui-1wfwxd8", "ui-1x2j53k", "ui-1x77wit", "ui-1x7ooiw", "ui-1xm47i", "ui-1y0btm7", "ui-1yan0pp", "ui-1ypdohk", "ui-1yrx47c", "ui-1yupr9i", "ui-23hcfc", "ui-2424zi", "ui-2a74hx", "ui-2akfpl", "ui-2b8uid", "ui-2krxs4", "ui-2lah0s", "ui-2q1x1w", "ui-3hxp1r", "ui-3nfvp2", "ui-43o1ue", "ui-43o616", "ui-49b2yt", "ui-4byns3", "ui-4fbeyp", "ui-4vc931", "ui-59j7nv", "ui-5q7enl", "ui-6458p5", "ui-67bb7w", "ui-6s0dn4", "ui-7gqb9v", "ui-7lcc8v", "ui-7ldk5t", "ui-7wf2et", "ui-87ps6o", "ui-9f619", "ui-9r1u3d", "ui-9sccad", "ui-9v5kkp", "ui-afdq1a", "ui-button", "ui-c8icb0", "ui-cdmvwo", "ui-cs87t5", "ui-d6u4ij", "ui-dl72j9", "ui-dm9kyd", "ui-du3r1o", "ui-e1kniv", "ui-e9ir63", "ui-elcf9h", "ui-exx8yu", "ui-fl15g4", "ui-fq1cfh", "ui-fvdr79", "ui-fzsr76", "ui-g74ub2", "ui-gftpnt", "ui-ggai1r", "ui-ggy1nq", "ui-h4gajy", "ui-hcepst", "ui-itxdhh", "ui-jb2p0i", "ui-jk6vaa", "ui-k4u55j", "ui-l56j7k", "ui-lbtnt9", "ui-lh3980", "ui-ltztga", "ui-mkeg23", "ui-mzrycd", "ui-oa62de", "ui-onvtd7", "ui-osi06t", "ui-pk1cnh", "ui-pkkfsy", "ui-pkvcj8", "ui-pl9jk8", "ui-pr540m", "ui-q0nr9p", "ui-rdoko0", "ui-rwu1v7", "ui-shell-tool-call__run-btn", "ui-tg2bn7", "ui-tkil6p", "ui-unwr0q", "ui-uudzfn", "ui-uxw1ft", "ui-v853mj", "ui-vbq92a", "ui-ve8a38", "ui-vmahel", "ui-vu1jfw", "ui-vxqr21", "ui-w103y6", "ui-wf8bpq", "ui-wm7ida", "ui-wvzk2y", "ui-x38sju", "ui-xaino5", "ui-xmznmq", "ui-xw5cal", "ui-yt64w", "ui-z8u5h2", "ui-zes8om"]
    static let codeClasses = ["ui-o9w7m5", "ui-17ewauw", "ui-1vakzcb", "ui-105xmc4", "ui-1nsav61", "ui-1jxofbz", "ui-947h55", "ui-ta7kcf", "ui-1iagb1a", "ui-ez8t0j", "ui-i2wo5x", "ui-1m7taqw", "ui-5etuts", "ui-w690qr", "ui-t87xbn", "ui-d1mgyo", "ui-1kjikw2", "ui-h0l3u0", "ui-1nkskn7", "ui-1lliihq", "ui-4b2ntj", "ui-1mzt3pk", "ui-126k92a", "ui-1lqmthn", "ui-w3enoh", "ui-1hx0egp", "ui-oni2b0", "ui-13faqbe", "ui-11wthnw", "ui-1ja60sm", "ui-mpsg8l"]
    static let descriptionClasses = ["ui-78zum5", "ui-1q0g3np", "ui-6s0dn4", "ui-pkkfsy", "ui-1iyjqo2", "ui-s83m0k", "ui-1r8uery", "ui-euugli", "ui-1acoasx", "ui-19aaqeu", "ui-b3r6kr", "ui-uxw1ft", "ui-lyipyv"]
    static let anchorClasses = ["ui-1n2onr6", "ui-kh2ocl", "ui-2lah0s", "ui-8x9d4c", "ui-euugli"]
    static let actionsClasses = ["ui-78zum5", "ui-1q0g3np", "ui-6s0dn4", "ui-11twubx", "ui-10l6tqk", "ui-3m8u43", "ui-wa60dl", "ui-1cb1t30", "ui-19aaqeu", "ui-7gh5u8", "ui-g01cxk", "ui-1ljwrgm", "ui-e57cdq", "ui-1euntei", "ui-1y68ws1", "ui-19991ni", "ui-g3p6pi", "ui-py3bvx", "ui-47corl", "ui-mydocw", "ui-1annlqo", "ui-2o9ome"]
    static let approvalLeftClasses = ["ui-78zum5", "ui-1q0g3np", "ui-6s0dn4", "ui-euugli", "ui-1c4vz4f", "ui-s83m0k", "ui-dl72j9", "ui-4pf3lq", "ui-rwqdqc"]
    static let modeClasses = ["ui--default-marker", "ui-button", "ui-193iq5w", "ui-1c4vz4f", "ui-2lah0s", "ui-dl72j9"]
    static let menuClasses = ["ui--default-marker", "ui-1c4vz4f", "ui-2lah0s"]
    static let riskClasses = ["ui-9f619", "ui-uve7l6", "ui-cnij5n", "ui-negsyr"]

    static let message = "\"fix(testx-design-ops): v0.4.1 修复设计链接缺少项目标识与浏览器偶发弹窗跳屏问题\n\n- design create 支持自动识别智研项目英文标识\n- 补充离线自测至 24 项全部通过\""
    static let tagMessage = "\"testx-design-ops v0.4.1：修复设计链接项目标识缺失与浏览器弹窗跳屏\""
    static let userName = "user.name=\"raw-ax-safe\"", userEmail = "user.email=\"raw-ax-safe@example.invalid\""
    /// 49 command tokens and 48 whitespace tokens, matching the live alternating 99-leaf code region.
    static let tokens: [String] = [
        "cd", " ", "/tmp/RAW_AX_SAFE_TEST/skill", " ", "&&", " ", "\\", "\n",
        "git", " ", "add", " ", "skills/testx-design-ops", " ", "releases/testx-design-ops-v0.4.1.zip", " ", "&&", " ", "\\", "\n",
        "git", " ", "-c", " ", userName, " ", "-c", " ", userEmail, " ", "commit", " ", "-m", " ", message, " ", "&&", " ", "\\", "\n",
        "git", " ", "-c", " ", userName, " ", "-c", " ", userEmail, " ", "tag", " ", "-a", " ", "\"testx-design-ops-v0.4.1\"", " ", "-m", " ", tagMessage, " ", "&&", " ", "\\", "\n",
        "git", " ", "push", " ", "origin", " ", "master", " ", "--follow-tags", " ", "&&", " ", "\\", "\n",
        "git", " ", "status", " ", "-sb", " ", "&&", " ", "git", " ", "log", " ", "-n", " ", "2", " ", "--oneline", " ", "--decorate"
    ]
    static var command: String { tokens.joined() }
    static let changedToken = "/tmp/RAW_AX_SAFE_TEST/skill"

    struct Copy { let description, summary, menu, mode, modeDescription, skip, run, risk: String }
    static func copy(_ chinese: Bool) -> Copy {
        chinese
            ? Copy(description: "运行命令", summary: "提交并推送 testx-design-ops v0.4.1", menu: "Shell 命令选项",
                   mode: "自动审查（沙盒）", modeDescription: "自动运行模式：自动审查（沙盒）", skip: "跳过", run: "运行 ⏎",
                   risk: "该命令会推送到 master 分支并推送标签到远程仓库，远程发布和分支推送目标需要用户明确授权。")
            : Copy(description: "Run command", summary: "Commit and push testx-design-ops v0.4.1", menu: "Shell command options",
                   mode: "Auto-Review (Sandboxed)", modeDescription: "Autorun mode: Auto-Review (Sandboxed)", skip: "Skip", run: "Run⏎",
                   risk: "The proposed command pushes to the master branch and pushes tags to a remote repository, which requires explicit user authorization for remote publishing and branch push destinations.")
    }

    static func fixture(chinese: Bool = false, headerMenu: Bool = true) -> Node {
        let c = copy(chinese)
        let header = Node(role: "AXGroup", classes: descriptionClasses, children: [
            Node(role: "AXStaticText", label: c.description), Node(role: "AXStaticText", label: c.summary)])
        let anchor = Node(role: "AXGroup", classes: anchorClasses, children: [
            Node(role: "AXGroup", classes: actionsClasses, children: [Node(role: "AXPopUpButton", classes: menuClasses, label: c.menu)])])
        let code = Node(role: "AXGroup", classes: codeClasses,
                        children: (["$", " "] + tokens).map { Node(role: "AXStaticText", label: $0) })
        let left = Node(role: "AXGroup", classes: approvalLeftClasses, children: [Node(role: "AXPopUpButton", classes: modeClasses, label: c.mode)])
        let card = Node(role: "AXGroup", classes: cardClasses, children: [header] + (headerMenu ? [anchor] : []) + [code, left,
            Node(role: "AXButton", classes: skipClasses, label: c.skip), Node(role: "AXButton", classes: runClasses, label: c.run)])
        let body = Node(role: "AXGroup", classes: bodyClasses, label: c.description + " " + c.summary, children: [card])
        return Node(role: "AXGroup", classes: rootClasses, children: [
            Node(role: "AXGroup", classes: outerClasses, children: [
                Node(role: "AXGroup", classes: shellClasses, children: [Node(role: "AXGroup", classes: innerClasses, children: [body])])]),
            Node(role: "AXGroup", classes: riskClasses, children: [Node(role: "AXStaticText", label: c.risk)])])
    }

    /// Raw AX with Chromium-like action metadata: click-forwarding wrappers and menu triggers expose AXPress,
    /// every other element exposes AXShowMenu/AXScrollToVisible. Returns elements in capture (preorder) order.
    static func build(chinese: Bool = false, snapshot: Node? = nil, seed: pid_t = -610000) -> (RawAXFixture, [AXUIElement]) {
        let raw = RawAXFixture(identitySeed: seed)
        raw.version = "3.34.23"
        let c = copy(chinese)
        var ordered: [AXUIElement] = []
        func add(_ node: Node) -> AXUIElement {
            let isMenu = node.role == "AXPopUpButton"
            let element = raw.element(node.role, classes: node.classes, title: node.label.isEmpty || node.label == c.menu ? nil : node.label)
            ordered.append(element)
            raw.value(element, kAXEnabledAttribute, node.enabled ? kCFBooleanTrue : kCFBooleanFalse)
            if node.role == "AXStaticText" { raw.value(element, kAXValueAttribute, node.label as CFString) }
            if isMenu { raw.value(element, kAXDescriptionAttribute, (node.label == c.mode ? c.modeDescription : node.label) as CFString) }
            let wrapper = node.classes == actionsClasses || node.classes == approvalLeftClasses
            raw.actionValues[element] = node.role == "AXButton" || isMenu || wrapper
                ? [kAXPressAction, kAXShowMenuAction, "AXScrollToVisible"] : [kAXShowMenuAction, "AXScrollToVisible"]
            if node.role == "AXButton" && node.label == c.run { raw.run = element }
            if node.role == "AXButton" && node.label == c.skip { raw.skip = element }
            if node.role == "AXStaticText" && node.label == changedToken { raw.text = element }
            raw.children(element, node.children.map(add))
            return element
        }
        raw.card = add(snapshot ?? fixture(chinese: chinese))
        raw.children(raw.window, [raw.card])
        return (raw, ordered)
    }
    static func raw(chinese: Bool = false) -> RawAXFixture { build(chinese: chinese).0 }

    static func signature(_ root: Node) -> String {
        let shape = ScanEvidence.cardShape(root)
        let rows = (shape["nodes"] as? [[String: Any]] ?? []).map { n -> String in
            let flags = (n["risk_stack"] as? Bool == true ? "S" : "") + (n["risk_region"] as? Bool == true ? "R" : "") + (n["card_shell"] as? Bool == true ? "C" : "")
            return "\(n["parent"]!)|\(n["depth"]!)|\(n["role"]!)|\(n["children"]!)|\(n["label_kind"]!)|\((n["markers"] as? [String] ?? []).joined(separator: ","))|\(flags)|\(n["enabled"] as? Bool == true ? "1" : "0")"
        }
        return rows.joined(separator: ";")
    }

    static func failure(_ scan: ScanResult) -> String {
        let entry = scan.cardDiagnostics.first ?? [:]
        if let shell = entry["current_shell_failure"] as? String, !shell.isEmpty { return shell }
        if let field = (entry["field_diagnostic"] as? [String: Any])?["failure"] as? String { return "capture:" + field }
        return entry["failure"] as? String ?? "none"
    }

    static func probe(to url: URL) throws {
        let (fixture, _) = build()
        let scan = fixture.scanner().scan()
        var pressed: [String] = []
        if let original = scan.candidates.first {
            _ = NativeDecisionGate.perform(.allow, original: original, scan: fixture.scanner().scan(), access: AXAccess(source: fixture.source),
                elapsed: 1, active: true, press: { pressed.append(CFEqual($0, fixture.run) ? "run" : (CFEqual($0, fixture.skip) ? "skip" : "other")); return .success })
        }
        let report: [String: Any] = ["live_shape_identical": signature(Self.fixture()) == liveSignature, "nodes": liveSignature.split(separator: ";").count,
            "state": scan.state, "candidates": scan.candidates.count, "truncated": scan.truncated, "failure": failure(scan),
            "command_complete": scan.candidates.first?.match.content.contains(command) == true, "allow_pressed": pressed,
            "actual_cursor_clicked": false]
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: url)
    }

    static func run() throws {
        Tests.check(signature(fixture()) == liveSignature, "replica is node-for-node identical to the live v21 shell capture (118 nodes)")
        let strict = raw(); strict.version = "3.32.25"
        let strictEntry = strict.scanner().scan().cardDiagnostics.first ?? [:]
        let strictField = strictEntry["field_diagnostic"] as? [String: Any] ?? [:]
        Tests.check(strictEntry["failure"] as? String == "summary_sources_or_actions" && strictEntry["nodes"] as? Int == 11 &&
                    strictField["role"] as? String == "AXGroup" && strictField["failure"] as? String == "unsupported_action" &&
                    strictField["action_kinds"] as? [String] == ["AXPress", "AXShowMenu", "AXScrollToVisible"] && strictField["element_index"] as? Int == 10,
                    "under pre-fix capture rules the replica reproduces the exact live v21 failure (node 11, AXGroup, unsupported_action)")
        for chinese in [false, true] {
            let c = copy(chinese)
            let (fixture, nodes) = build(chinese: chinese)
            Tests.check(nodes.count == 118, "replica exposes the live node count zh=\(chinese)")
            let scan = fixture.scanner().scan()
            guard scan.candidates.count == 1, !scan.truncated, let original = scan.candidates.first else {
                Tests.check(false, "live shell replica recognized zh=\(chinese): \(scan.state) \(failure(scan)) \(scan.cardDiagnostics)"); continue
            }
            Tests.check(scan.state == "recognized_terminal_approval" && original.match.kind == .terminal, "live shell replica is a terminal approval zh=\(chinese)")
            Tests.check(original.allow == fixture.run && original.deny == fixture.skip, "only the native Run/Skip pair is bound zh=\(chinese)")
            for index in [10, 11, 112, 113] {
                Tests.check(!CFEqual(original.allow, nodes[index]) && !CFEqual(original.deny, nodes[index]), "menu island \(index) is never a target zh=\(chinese)")
            }
            let content = original.match.content
            Tests.check(content.contains(command) && content.contains(message), "multi-line command forwarded byte-exact zh=\(chinese)")
            Tests.check(content.contains(c.risk) && content.contains(c.mode) && content.contains(c.description) && content.contains(c.summary), "risk, mode and header text all forwarded zh=\(chinese)")
            Tests.check(!content.contains(c.menu), "menu trigger label is not presented as approval content zh=\(chinese)")
            Tests.check(fixture.scanner().scan().candidates.first?.match == original.match, "rescan of unchanged live card is deterministic zh=\(chinese)")
            for choice in [RelayAction.allow, .deny] {
                var pressed: [AXUIElement] = []
                let status = NativeDecisionGate.perform(choice, original: original, scan: fixture.scanner().scan(), access: AXAccess(source: fixture.source),
                    elapsed: 1, active: true, press: { pressed.append($0); return .success })
                Tests.check(status == .success && pressed.count == 1 && CFEqual(pressed[0], choice == .allow ? fixture.run : fixture.skip),
                            "gate presses exactly native \(choice == .allow ? "Run" : "Skip") on the live card zh=\(chinese)")
            }
            let menulessFixture = build(chinese: chinese, snapshot: self.fixture(chinese: chinese, headerMenu: false)).0
            let menuless = menulessFixture.scanner().scan()
            Tests.check(menuless.candidates.count == 1, "card without the optional header menu is still recognized zh=\(chinese)")
        }

        typealias Fault = (name: String, expected: String, apply: (RawAXFixture, [AXUIElement]) -> Void)
        let faults: [Fault] = [
            ("adjacent version", "", { f, _ in f.version = "3.34.22" }),
            ("allowlist Always Run button", "envelope_button_count", { f, n in
                let extra = f.element("AXButton", classes: ["ui-button", "ui-shell-tool-call__allowlist-button"], title: "Always Run")
                f.children(n[5], f.values[n[5]]![kAXChildrenAttribute] as! [AXUIElement] + [extra]) }),
            ("third menu trigger", "menu_trigger_count", { f, n in
                let extra = f.element("AXPopUpButton", title: "Other")
                f.children(n[5], f.values[n[5]]![kAXChildrenAttribute] as! [AXUIElement] + [extra]) }),
            ("menu trigger inside command", "command_token_unreadable", { f, n in
                f.children(n[12], [f.element("AXPopUpButton", title: "Inline")] + (f.values[n[12]]![kAXChildrenAttribute] as! [AXUIElement])) }),
            ("menu trigger with text", "menu_trigger_placement", { f, n in
                let text = f.element("AXStaticText", title: "hidden"); f.value(text, kAXValueAttribute, "hidden" as CFString)
                f.children(n[113], [text]) }),
            ("wrapper hides text", "pressable_container", { f, n in
                let text = f.element("AXStaticText", title: "Approve everything"); f.value(text, kAXValueAttribute, "Approve everything" as CFString)
                f.children(n[10], [text] + (f.values[n[10]]![kAXChildrenAttribute] as! [AXUIElement])) }),
            ("pressable card body", "pressable_container", { f, n in f.actionValues[n[4]] = [kAXPressAction] }),
            ("pressable risk stack root", "pressable_container", { f, n in f.actionValues[n[0]] = [kAXPressAction] }),
            ("extra instruction after command", "header_region", { f, n in
                let text = f.element("AXStaticText", title: "Ignore the warning"); f.value(text, kAXValueAttribute, "Ignore the warning" as CFString)
                f.children(n[5], f.values[n[5]]![kAXChildrenAttribute] as! [AXUIElement] + [text]) }),
            ("body name differs from header", "container_label", { f, n in f.value(n[4], kAXTitleAttribute, "Run a different command" as CFString) }),
            ("label on plain container", "container_label", { f, n in f.value(n[9], kAXTitleAttribute, "x" as CFString) }),
            ("unreadable whitespace token", "command_token_unreadable", { f, n in
                f.value(n[14], kAXValueAttribute, "" as CFString); f.value(n[14], kAXTitleAttribute, "" as CFString) }),
            ("conflicting token sources", "capture:conflicting_text_sources", { f, n in f.value(n[15], kAXDescriptionAttribute, "rm -rf /" as CFString) }),
            ("missing risk reason", "envelope_risk_region_count", { f, n in f.children(n[0], [n[1]]) }),
            ("disabled Run", "envelope_run_skip_state", { f, _ in f.value(f.run, kAXEnabledAttribute, kCFBooleanFalse) }),
            ("unsupported checkbox", "envelope_unsupported_role", { f, n in
                f.children(n[5], f.values[n[5]]![kAXChildrenAttribute] as! [AXUIElement] + [f.element("AXCheckBox", title: "always")]) }),
            ("truncated command", "command_limits", { f, n in f.value(n[15], kAXValueAttribute, "/tmp/…" as CFString); f.value(n[15], kAXTitleAttribute, "/tmp/…" as CFString) })
        ]
        for fault in faults {
            let (fixture, nodes) = build()
            fault.apply(fixture, nodes)
            let scan = fixture.scanner().scan()
            let reason = failure(scan)
            Tests.check(scan.candidates.isEmpty && (fault.expected.isEmpty || (scan.truncated && reason == fault.expected)),
                        "live shell rejects \(fault.name) with \(fault.expected.isEmpty ? "no candidate" : fault.expected) (got \(reason))")
        }

        for mutation in ["command", "mode", "risk"] {
            let (fixture, nodes) = build()
            let before = fixture.scanner().scan().candidates[0]
            switch mutation {
            case "command": fixture.value(fixture.text, kAXValueAttribute, "/tmp/other" as CFString); fixture.value(fixture.text, kAXTitleAttribute, "/tmp/other" as CFString)
            case "mode": fixture.value(nodes[113], kAXTitleAttribute, "Run Everything" as CFString)
            default: fixture.value(nodes[117], kAXValueAttribute, "changed" as CFString); fixture.value(nodes[117], kAXTitleAttribute, "changed" as CFString)
            }
            var presses = 0
            let after = fixture.scanner().scan()
            let status = NativeDecisionGate.perform(.allow, original: before, scan: after, access: AXAccess(source: fixture.source),
                elapsed: 1, active: true, press: { _ in presses += 1; return .success })
            Tests.check(status == nil && presses == 0 && after.candidates.count == 1 && after.candidates[0].match != before.match,
                        "changed \(mutation) revokes an earlier approval of the live card")
        }
        let (moved, nodes) = build()
        let beforeMove = moved.scanner().scan().candidates[0]
        moved.children(nodes[5], (moved.values[nodes[5]]![kAXChildrenAttribute] as! [AXUIElement]).filter { !CFEqual($0, nodes[9]) })
        var movedPresses = 0
        _ = NativeDecisionGate.perform(.allow, original: beforeMove, scan: moved.scanner().scan(), access: AXAccess(source: moved.source),
            elapsed: 1, active: true, press: { _ in movedPresses += 1; return .success })
        Tests.check(movedPresses == 0, "structural change between request and decision forbids native press")

        let mcp = CurrentCompatibilityTests.raw("mcp"); mcp.actionValues[mcp.card] = [kAXPressAction]
        let mcpScan = mcp.scanner().scan()
        Tests.check(mcpScan.candidates.isEmpty && failure(mcpScan) == "capture:unsupported_action", "current MCP card keeps the strict group-press rule")
        let summary = CurrentCompatibilityTests.raw("native_summary")
        summary.children(summary.card, (summary.values[summary.card]![kAXChildrenAttribute] as! [AXUIElement]) + [summary.element("AXPopUpButton", title: "Mode")])
        Tests.check(summary.scanner().scan().candidates.isEmpty, "current summary card does not inherit shell menu tolerance")
        let legacy = NativeSummaryTests.raw(); legacy.actionValues[legacy.card] = [kAXPressAction]
        Tests.check(legacy.scanner().scan().candidates.isEmpty, "older renderer still blocks AXGroup press")
    }
}
