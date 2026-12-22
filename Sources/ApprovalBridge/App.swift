import Cocoa
import ApplicationServices
import ServiceManagement

final class BridgeApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow!
    private var message: NSTextField!
    private var preview: NSTextView!
    private var toggle: NSButton!
    private var timer: Timer?
    private var statusItem: NSStatusItem!
    private var statusLabel: NSMenuItem!
    private var pauseItem: NSMenuItem!
    private var loginItem: NSMenuItem!
    private var loginSettingsItem: NSMenuItem!
    private let preferences = MonitoringPreferences()
    private let loginController = LoginItemController()
    private var loginError: String?
    private var firstScan = true
    private let scanner = AccessibilityScanner()
    private var monitoring = false
    private var runMode = BridgeRunMode(arguments: ProcessInfo.processInfo.arguments)
    private var pending: (UUID, LiveCandidate, CancellationToken, TimeInterval)?
    private var relay = ApprovalRelay<LiveCandidate>()
    private var instanceLease: InstanceLease?
    private var clicks = 0
    private var forwarded = 0
    private var lastResult = "桥接已启动，未执行任何原生按钮操作"
    private var questionNotifier = QuestionNotifier()
    private var liveQuestion: LiveQuestion?
    private var questionNotices = 0
    private var questionJumps = 0
    private var backgroundNotifier = BackgroundNotifier()
    private var backgroundWaits: [BackgroundWait] = []
    private var backgroundNotices = 0
    private var backgroundJumps = 0
    private var lastCursorPID: pid_t = 0
    func applicationDidFinishLaunching(_ notification: Notification) {
        instanceLease = try? InstanceLease.acquire()
        guard instanceLease != nil else {
            NSApp.terminate(nil)
            return
        }
        let options = StartupOptions(arguments: ProcessInfo.processInfo.arguments)
        if options.enableMonitoring && runMode.permitsSettingsChanges { preferences.setRequested(true) }
        monitoring = runMode.mayForward(requested: preferences.requested, trusted: AXIsProcessTrusted())
        NSApp.setActivationPolicy(.accessory)
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 730, height: 540),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Cursor → Ping Island · 原生审批原型"
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        let title = NSTextField(labelWithString: "只转发已出现的原生审批，不改变 Cursor 的自动执行规则")
        title.font = .boldSystemFont(ofSize: 15)
        let explanation = NSTextField(wrappingLabelWithString:
            "开启一次监听后会记住选择，下次启动自动恢复；暂停也会记住。\n默认驻留菜单栏，登录时自动启动可在菜单中启停。\n仅识别已支持的终端、工作区外文件及MCP卡片；MCP参数和原生风险说明必须完整，每次需明确允许或拒绝。\n授权缺失、未知布局、多个审批或请求过期：不点击，继续由 Cursor 处理。")
        let permission = NSButton(title: "请求辅助功能授权", target: self, action: #selector(requestPermission))
        let refreshButton = NSButton(title: "刷新识别", target: self, action: #selector(refresh))
        toggle = NSButton(title: "开启监听并记住", target: self, action: #selector(toggleMonitoring))
        toggle.isEnabled = true
        let clear = NSButton(title: "重试当前卡片", target: self, action: #selector(retryCurrent))
        let buttons = NSStackView(views: [permission, refreshButton, toggle, clear])
        buttons.orientation = .horizontal
        buttons.spacing = 8
        message = NSTextField(wrappingLabelWithString: "检查中…")
        message.font = .systemFont(ofSize: 13)
        preview = NSTextView()
        preview.isEditable = false
        preview.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        let scroll = NSScrollView()
        scroll.documentView = preview
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        let footer = NSTextField(wrappingLabelWithString: "关闭窗口继续驻留菜单栏。“暂停”会保存，下次启动仍暂停；“退出”只结束本次运行，保留监听选择与登录项。自动恢复不等于自动批准；不模拟坐标点击、不保存命令正文。")
        footer.textColor = .secondaryLabelColor
        let stack = NSStackView(views: [title, explanation, buttons, message, scroll, footer])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        window.contentView!.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: window.contentView!.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: window.contentView!.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: window.contentView!.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: window.contentView!.bottomAnchor, constant: -20),
            scroll.widthAnchor.constraint(equalTo: stack.widthAnchor), scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 180),
            explanation.widthAnchor.constraint(equalTo: stack.widthAnchor), footer.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
        let menu = NSMenu()
        let item = NSMenuItem()
        menu.addItem(item)
        let applicationMenu = NSMenu()
        applicationMenu.addItem(withTitle: "退出原生审批桥接", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.submenu = applicationMenu
        NSApp.mainMenu = menu
        configureStatusMenu()
        if options.enableLogin && runMode.permitsSettingsChanges {
            do { try loginController.enable() }
            catch { loginError = error.localizedDescription }
        }
        if options.showStatus { showWindow() }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in self?.refresh() }
    }

    private func configureStatusMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "Cursor 桥接"
        let menu = NSMenu()
        menu.autoenablesItems = false
        statusLabel = NSMenuItem(title: "检查中", action: nil, keyEquivalent: "")
        statusLabel.isEnabled = false
        menu.addItem(statusLabel)
        let show = NSMenuItem(title: "显示状态窗口", action: #selector(showWindow), keyEquivalent: "")
        show.target = self
        menu.addItem(show)
        let redisplay = NSMenuItem(title: "重新展示当前待审批", action: #selector(retryCurrent), keyEquivalent: "")
        redisplay.target = self
        menu.addItem(redisplay)
        pauseItem = NSMenuItem(title: "开启监听并记住", action: #selector(toggleMonitoring), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)
        loginItem = NSMenuItem(title: "登录时自动启动", action: #selector(toggleLoginItem), keyEquivalent: "")
        loginItem.target = self
        menu.addItem(loginItem)
        loginSettingsItem = NSMenuItem(title: "打开系统登录项设置", action: #selector(openLoginSettings), keyEquivalent: "")
        loginSettingsItem.target = self
        menu.addItem(loginSettingsItem)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "退出桥接", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
        statusItem.menu = menu
    }

    @objc private func showWindow() {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func stopMonitoring() {
        if runMode.diagnosticsOnly {
            runMode.pauseDiagnostics()
            lastResult = "本次只读采集已暂停；原监听选择未修改"
            refresh()
            return
        }
        preferences.setRequested(false)
        monitoring = false
        pending?.2.cancel()
        pending = nil
        lastResult = "已暂停并记住；下次启动仍暂停，Cursor 继续使用原生审批"
        refresh()
    }

    @objc private func toggleLoginItem() {
        guard runMode.permitsSettingsChanges else { return }
        loginError = nil
        do {
            switch loginController.state {
            case .enabled, .requiresApproval: try loginController.disable()
            case .notRegistered, .notFound: try loginController.enable()
            case .unknown: openLoginSettings(); return
            }
        } catch {
            loginError = error.localizedDescription
            let alert = NSAlert()
            alert.messageText = "登录启动设置未完成"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
        refresh()
    }

    @objc private func openLoginSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    private func updateLoginMenu() {
        let state = loginController.state
        loginItem.isEnabled = runMode.permitsSettingsChanges
        loginItem.state = state == .enabled ? .on : (state == .requiresApproval ? .mixed : .off)
        loginItem.title = state == .requiresApproval ? "登录时自动启动（等待系统批准，可点此关闭）" : "登录时自动启动"
        loginSettingsItem.title = state == .requiresApproval ? "前往系统设置允许登录启动" : "打开系统登录项设置"
        loginItem.toolTip = loginError
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleOpenURL(_:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }

    /// Ping Island opens `<scheme>://focus?q=<token>` when the user clicks a question notice. Only the token of the
    /// question that is still live is honoured; the bridge raises that exact Cursor window and scrolls the tray into
    /// view. It never presses Skip/Continue or any option.
    @objc private func handleOpenURL(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        guard let raw = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue,
              let url = URL(string: raw), let scheme = QuestionLink.scheme(),
              let token = QuestionLink.token(from: url, scheme: scheme) else { return }
        if backgroundNotifier.active.values.contains(where: { $0.token == token }) {
            focusBackground(token)
        } else {
            focusQuestion(token)
        }
    }

    private func focusQuestion(_ token: UUID) {
        guard monitoring, AXIsProcessTrusted(), questionNotifier.token == token,
              let question = liveQuestion, question.snapshot.key == questionNotifier.key else {
            lastResult = "提问提醒已过期，未跳转"
            return
        }
        NSRunningApplication(processIdentifier: question.pid)?.activate()
        _ = AXUIElementPerformAction(question.window, kAXRaiseAction as CFString)
        _ = AXUIElementSetAttributeValue(question.window, kAXMainAttribute as CFString, kCFBooleanTrue)
        _ = AXUIElementPerformAction(question.root, "AXScrollToVisible" as CFString)
        questionJumps += 1
        lastResult = "已跳转到 Cursor 待回答的问题；桥接不会代答"
    }

    /// Read-only notice for a pending question. `result.questions` comes from the same scan as approvals, so a
    /// truncated scan that still identified the question does not hide the notice, and a question never becomes
    /// an approval candidate.
    private func updateQuestionNotice(_ result: ScanResult) {
        let enabled = monitoring && !runMode.diagnosticsOnly && AXIsProcessTrusted()
        let reliable = !result.truncated || !result.questions.isEmpty
        let current = result.questions.count == 1 ? result.questions.first : nil
        if current != nil { liveQuestion = current }
        guard reliable || !enabled else { return }
        let actions = questionNotifier.observe(key: current?.snapshot.key, enabled: enabled, now: RelayClock.now)
        for action in actions {
            switch action {
            case .notify(let token, _):
                guard let question = current else { continue }
                let link = QuestionLink.scheme().map { QuestionLink.url(scheme: $0, token: token) }
                let message = IslandProtocol.questionNotice(token: token, question: question.snapshot.text,
                    optionCount: question.snapshot.optionCount, windowLabel: question.windowLabel, link: link)
                questionNotices += 1
                lastResult = "已向 Ping Island 发送提问提醒；点击提醒可跳回 Cursor 作答"
                DispatchQueue.global(qos: .utility).async {
                    _ = try? IslandClient.exchange(message, timeout: 2, token: CancellationToken())
                }
            case .end(let token):
                if questionNotifier.token == nil { liveQuestion = nil }
                let message = IslandProtocol.questionEnd(token: token)
                DispatchQueue.global(qos: .utility).async {
                    _ = try? IslandClient.exchange(message, timeout: 2, token: CancellationToken())
                }
            }
        }
    }

    /// Activates Cursor and presses the sidebar item of the conversation that is waiting. It never presses an
    /// approval button: once the conversation is visible the regular native-card flow forwards the real request.
    private func focusBackground(_ token: UUID) {
        guard monitoring, !runMode.diagnosticsOnly, AXIsProcessTrusted(),
              let matched = backgroundNotifier.active.first(where: { $0.value.token == token }),
              let wait = backgroundWaits.first(where: { $0.conversationId == matched.key && $0.key == matched.value.key }) else {
            lastResult = "后台审批提醒已过期，未跳转"
            return
        }
        guard lastCursorPID > 0, let cursor = NSRunningApplication(processIdentifier: lastCursorPID), !cursor.isTerminated else {
            lastResult = "未找到 Cursor 进程，未跳转"
            return
        }
        cursor.activate()
        let app = AXUIElementCreateApplication(lastCursorPID)
        AXUIElementSetMessagingTimeout(app, 0.5)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement], let window = windows.first else {
            lastResult = "未能读取 Cursor 窗口，未跳转"
            return
        }
        _ = AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        _ = AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
        let access = AXAccess(source: .system)
        guard let target = ConversationSwitcher.findTarget(in: window, title: wait.title, access: access) else {
            lastResult = "已激活 Cursor，但未在侧边栏找到该会话；请手动打开"
            return
        }
        let error = ConversationSwitcher.press(target)
        guard error == .success else {
            lastResult = "切换到后台会话失败（AXPress \(error.rawValue)）；请在 Cursor 中手动打开"
            return
        }
        backgroundJumps += 1
        lastResult = "已切换到后台会话；待 Cursor 显示原生审批卡后将正常转发"
    }

    /// Read-only notice for conversations Cursor itself reports as parked waiting for approval. While the visible
    /// conversation already yields a native approval candidate (or is being forwarded), background notices are
    /// withdrawn so Ping Island never shows two prompts for the same decision.
    private func updateBackgroundNotices(_ result: ScanResult) {
        let enabled = monitoring && !runMode.diagnosticsOnly && AXIsProcessTrusted()
        let detected = enabled ? BackgroundApprovalWatcher.waits() : []
        backgroundWaits = detected
        let nativeActive = result.candidates.count >= 1 || pending != nil || relay.phase == "waiting"
        let waits = (!enabled || nativeActive) ? [] : detected
        for action in backgroundNotifier.observe(waits, enabled: enabled, now: RelayClock.now) {
            switch action {
            case .notify(let token, let wait):
                let link = QuestionLink.scheme().map { QuestionLink.url(scheme: $0, token: token) }
                let message = IslandProtocol.backgroundNotice(token: token, wait: wait, link: link)
                backgroundNotices += 1
                lastResult = "已向 Ping Island 发送后台审批提醒；点击提醒可切换到该会话"
                DispatchQueue.global(qos: .utility).async {
                    _ = try? IslandClient.exchange(message, timeout: 2, token: CancellationToken())
                }
            case .end(let token):
                let message = IslandProtocol.backgroundEnd(token: token)
                DispatchQueue.global(qos: .utility).async {
                    _ = try? IslandClient.exchange(message, timeout: 2, token: CancellationToken())
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard instanceLease != nil, window != nil else { return }
        monitoring = false
        pending?.2.cancel()
        timer?.invalidate()
        if let token = questionNotifier.token {
            _ = try? IslandClient.exchange(IslandProtocol.questionEnd(token: token), timeout: 1, token: CancellationToken())
        }
        for action in backgroundNotifier.withdrawAll() {
            if case .end(let token) = action {
                _ = try? IslandClient.exchange(IslandProtocol.backgroundEnd(token: token), timeout: 1, token: CancellationToken())
            }
        }
        writeStatus(ScanResult(state: "stopped"))
    }

    @objc private func requestPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        refresh()
    }

    @objc private func toggleMonitoring() {
        if runMode.diagnosticsOnly {
            runMode.toggleDiagnostics()
            refresh()
            return
        }
        if preferences.requested { stopMonitoring(); return }
        let alert = NSAlert()
        alert.messageText = "开启监听并记住此选择？"
        alert.informativeText = "下次启动自动恢复监听；缺少辅助功能授权时会等待，不执行操作。只转发已支持的终端、文件及MCP原生卡片，每次仍需你点允许或拒绝；必须核对完整参数、风险说明与修改目标，两个待处理不能批量批准。菜单中的暂停会持久保存。"
        alert.addButton(withTitle: "开启并记住")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        preferences.setRequested(true)
        lastResult = "已记住开启监听；不会自动批准命令"
        refresh()
    }

    @objc private func retryCurrent() {
        if runMode.diagnosticsOnly { refresh(); return }
        _ = relay.requestRedisplay(now: RelayClock.now)
        pending?.2.cancel()
        pending = nil
        lastResult = "重新核对后展示待审批；旧按钮返回的决定已失效"
        refresh()
    }

    @objc private func refresh() {
        let trusted = AXIsProcessTrusted()
        let wasMonitoring = monitoring
        monitoring = runMode.mayForward(requested: preferences.requested, trusted: trusted)
        if !firstScan && !wasMonitoring && monitoring {
            lastResult = "辅助功能授权已生效，监听已恢复；等待完整扫描结果"
        }
        if firstScan {
            lastResult = preferences.requested
                ? (trusted ? "已恢复监听，等待 Cursor 原生审批" : "已记住开启监听，等待辅助功能授权")
                : "监听已暂停，下次启动也将保持暂停"
            firstScan = false
        }
        let result = runMode.shouldScan(requested: preferences.requested) ? scanner.scan() : ScanResult(state: "paused")
        if runMode.diagnosticsOnly {
            lastResult = "本次仅采集脱敏证据：不转发、不点击、不修改原监听设置"
        }
        let reliable = ApprovalPolicy.reliableScan(state: result.state, truncated: result.truncated)
        let card = result.candidates.count == 1 ? result.candidates.first : nil
        let change = relay.observe(card: card, reliable: reliable, enabled: monitoring, now: RelayClock.now)
        if let id = change.cancelID, let wait = pending, wait.0 == id {
            wait.2.cancel()
            pending = nil
            recordHistory("withdrawn", wait.1)
            lastResult = "旧审批请求已撤回；卡片恢复有效后会自动重新展示，不执行任何操作"
        }
        if let attempt = change.start { forward(attempt) }
        if result.targetPID > 0 { lastCursorPID = result.targetPID }
        updateQuestionNotice(result)
        updateBackgroundNotices(result)
        if relay.phase == "retry_wait" {
            lastResult = "待审批仍保留，连接失败或关闭后自动重试；不会视为允许或拒绝"
        }
        toggle.isEnabled = true
        toggle.title = runMode.diagnosticsOnly
            ? (runMode.diagnosticPaused ? "恢复只读采集" : "暂停只读采集")
            : (preferences.requested ? "暂停监听并记住" : "开启监听并记住")
        updateLoginMenu()
        let descriptions = [
            "paused": "监听已暂停，不读取 Cursor 控件，也不转发审批。",
            "permission_required": "监听设置已保留，但缺少当前版本的辅助功能授权；未进行任何操作，请打开状态窗口完成授权。",
            "no_cursor": "未找到唯一的本机 Cursor 进程。",
            "cursor_window_unavailable": "未能读取 Cursor 窗口。请保留待审批卡片后重试。",
            "cursor_window_minimized": "Cursor 窗口已最小化，不进行操作。",
            "no_supported_approval": "已读取 Cursor 内容控件，但未识别到支持的原生审批；不会猜测或点击。",
            "renderer_tree_unavailable": "授权已生效，但 Cursor 目前只暴露窗口外壳，尚未暴露聊天控件；不是授权失败。",
            "scan_incomplete_no_click": "可访问性扫描不完整，停止识别与点击。",
            "recognized_native_summary_approval": "识别到原生动作摘要审批；完整参数未展示，请核对原生界面，无法确认时拒绝。",
            "recognized_terminal_approval": "识别到一张终端审批；内容如下，请核对。",
            "recognized_file_approval": "识别到工作区外文件审批；请先在 Cursor 核对修改内容，再决定是否批准本次请求。",
            "recognized_mcp_approval": "识别到单次 MCP 请求；请核对显示服务、工具、完整参数及原生风险说明，不批准队列中的其他操作。",
            "ambiguous_multiple_approvals": "检测到多个待审批对象，无法唯一匹配，不进行操作。",
        ]
        let loginNotice = loginError.map { "\n登录启动设置失败：\($0)" } ?? (loginController.state == .requiresApproval ? "\n登录启动等待系统批准，请使用菜单中的系统设置入口。" : "")
        message.stringValue = (descriptions[result.state] ?? result.state) + "\n" + lastResult + loginNotice
        statusLabel.title = runMode.diagnosticsOnly ? "只读诊断 · \(result.state)" :
            (monitoring ? "监听中 · \(result.state)" : (preferences.requested ? "等待辅助功能授权" : "已暂停（已记住）"))
        statusItem.button?.toolTip = message.stringValue
        pauseItem.title = toggle.title
        pauseItem.isEnabled = true
        if runMode.diagnosticsOnly {
            preview.string = "本次只观察原生结构与按钮类别，不向灵动岛发送请求，也不执行 Run/Skip。\n命令正文、路径和签名地址不进入诊断文件。\n原监听偏好与登录项未修改；退出本次诊断进程后，普通启动仍按原设置运行。"
        } else if result.candidates.count == 1, let candidate = result.candidates.first {
            preview.string = "窗口：\(candidate.windowLabel)\n原生按钮：\(candidate.match.approveLabel) / \(candidate.match.rejectLabel)\n\n\(candidate.match.content)"
        } else {
            preview.string = monitoring
                ? "后台监听中，当前没有可转发的唯一审批。普通自动执行不受影响；无需保持此窗口打开。\n未知布局、不完整MCP参数或多个请求仍在 Cursor 原界面确认。"
                : (preferences.requested ? "已保存开启监听，等待系统辅助功能授权；目前不会进行任何按钮操作。" : "监听已暂停，重启后仍暂停；可通过菜单开启。")
        }
        writeStatus(result)
    }

    private func valid(_ original: LiveCandidate, scan: ScanResult, elapsed: TimeInterval) -> Bool {
        NativeDecisionGate.valid(original: original, scan: scan, elapsed: elapsed, active: monitoring && !runMode.diagnosticsOnly && AXIsProcessTrusted())
    }

    private func forward(_ attempt: ApprovalRelay<LiveCandidate>.Attempt) {
        guard !runMode.diagnosticsOnly, monitoring, AXIsProcessTrusted() else { return }
        let id = attempt.id
        let candidate = attempt.card
        let token = CancellationToken()
        pending = (id, candidate, token, attempt.startedAt)
        forwarded += 1
        recordHistory("forwarded", candidate)
        lastResult = "等待明确允许／拒绝；错过后会自动续发，原卡片失效才停止"
        let request = IslandProtocol.request(id: id, content: candidate.match.content, windowLabel: candidate.windowLabel, rejectLabel: candidate.match.rejectLabel, kind: candidate.match.kind)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let outcome: Result<IslandDecision, Error>
            do {
                let bytes = try IslandClient.exchange(request, timeout: RelayTiming.lease, token: token)
                outcome = .success(try IslandProtocol.decision(bytes, expected: id))
            } catch { outcome = .failure(error) }
            DispatchQueue.main.async {
                self?.complete(id: id, outcome: outcome)
                DispatchQueue.global(qos: .utility).async { IslandClient.finish(request) }
            }
        }
    }

    private func complete(id: UUID, outcome: Result<IslandDecision, Error>) {
        guard let wait = pending, wait.0 == id else { return }
        pending = nil
        let reply: RelayOutcome
        switch outcome {
        case .success(.allow): reply = .allow
        case .success(.deny): reply = .deny
        case .success(.dismissed): reply = .dismissed
        case .failure: reply = .unavailable
        }
        let result = scanner.scan()
        let now = RelayClock.now
        let eligible = !wait.2.isCancelled && !result.truncated &&
            valid(wait.1, scan: result, elapsed: now - wait.3)
        let current = result.candidates.count == 1 ? result.candidates.first : nil
        guard let choice = relay.resolve(id: id, outcome: reply, currentCard: current, eligible: eligible, now: now) else {
            recordHistory("not_pressed", wait.1)
            lastResult = "未取得有效操作决定；未点击，仍有效的待审批会自动重新展示"
            refresh()
            return
        }
        let clicked = NativeDecisionGate.perform(choice, original: wait.1, scan: result,
            elapsed: RelayClock.now - wait.3, active: monitoring && !runMode.diagnosticsOnly && AXIsProcessTrusted())
        recordHistory(clicked == .success ? "pressed" : "press_failed", wait.1, choice: choice)
        if clicked == .success {
            clicks += 1
            lastResult = "已向 Cursor 原按钮发送 \(choice == .allow ? "允许一次" : "拒绝／跳过")；不代表命令已执行成功"
        } else { lastResult = "Cursor 拒绝可访问性按钮操作；未重试" }
        refresh()
    }

    private var historyURL: URL { BridgeEnvironment.directory.appendingPathComponent(ApprovalHistory.fileName) }

    private func recordHistory(_ event: String, _ candidate: LiveCandidate, choice: RelayAction? = nil) {
        guard !runMode.diagnosticsOnly else { return }
        ApprovalHistory.record(event: event, kind: candidate.match.kind, choice: choice, at: historyURL)
    }

    private func writeStatus(_ result: ScanResult) {
        let data: [String: Any] = [
            "updated_at": ISO8601DateFormatter().string(from: Date()),
            "accessibility_trusted": AXIsProcessTrusted(), "monitoring_enabled": monitoring,
            "state": result.state, "last_result": lastResult, "nodes_visited": result.nodesVisited,
            "scan_truncated": result.truncated, "recognized_candidates": result.candidates.count,
            "forwarded_requests": forwarded, "native_button_actions": clicks, "pending": pending != nil,
            "supported_profile": "legacy profiles; current 3.34.23/3.35.11 full-risk-envelope candidates for shell, MCP, summary and file; Agents question trays are notice-only and never answered",
            "compatibility_candidate_version": CursorCompatibility.current, "current_renderer_ui_verified": false,
            "mcp_native_verified": false, "cursor_hooks_changed": false,
            "button_hints": runMode.diagnosticsOnly ? [] : result.hints, "role_counts": result.roleCounts,
            "electron_accessibility_activation_result": result.activationResult,
            "electron_accessibility_activation_attempted": result.activationAttempted,
            "window_count": result.windowCount, "focused_window_index": result.focusedWindowIndex,
            "ax_read_errors": result.readErrors, "contents_fallbacks": result.contentsFallbacks,
            "shallow_tree_without_content": runMode.diagnosticsOnly ? [] : result.shallowTree,
            "menu_bar_running": statusItem != nil, "status_window_visible": window.isVisible,
            "close_window_quits": false, "build_profile": "portable-background-notice-v10",
            "diagnostics_only": runMode.diagnosticsOnly,
            "diagnostic_sampling_enabled": runMode.diagnosticsOnly && !runMode.diagnosticPaused,
            "diagnostic_sampling_active": runMode.diagnosticsOnly && !runMode.diagnosticPaused && AXIsProcessTrusted(),
            "unadvertised_contents_skips": result.unadvertisedContentsSkips,
            "contents_self_aliases": result.contentsSelfAliases,
            "self_reference_diagnostics": result.selfReferenceDiagnostics,
            "relay_phase": relay.phase, "request_renewals": relay.renewals,
            "retry_in_seconds": relay.retryDelay(now: RelayClock.now),
            "per_request_lease_seconds": RelayTiming.lease, "pending_total_time_limit": false,
            "app_version": BridgeEnvironment.version, "app_bundle_id": BridgeEnvironment.identifier,
            "saved_monitoring_enabled": preferences.requested,
            "waiting_for_accessibility": runMode.shouldScan(requested: preferences.requested) && !AXIsProcessTrusted(),
            "default_status_window_hidden": true,
            "login_item_status": loginController.state.rawValue,
            "login_item_error": loginError ?? "",
            "process_id": ProcessInfo.processInfo.processIdentifier,
            "scanned_window_count": result.scannedWindowCount, "window_diagnostics": result.windowDiagnostics,
            "card_diagnostics": result.cardDiagnostics,
            "scan_evidence": result.scanEvidence,
            "target_process_id": result.targetPID, "target_version": result.targetVersion,
            "approval_history_file": runMode.diagnosticsOnly ? "" : historyURL.path,
            "approval_history_count": runMode.diagnosticsOnly ? 0 : ApprovalHistory.count(at: historyURL),
            "question_notices_sent": questionNotices, "question_jumps": questionJumps,
            "question_notice_active": questionNotifier.token != nil, "live_questions": result.questions.count,
            "question_link_scheme": QuestionLink.scheme() ?? "",
            "background_waits": backgroundWaits.count,
            "background_wait_ids": backgroundWaits.map { String($0.conversationId.prefix(8)) },
            "background_wait_actions": backgroundWaits.map { $0.action },
            "background_notices_sent": backgroundNotices, "background_jumps": backgroundJumps,
            "background_notice_active": !backgroundNotifier.active.isEmpty,
            "recent_approval_history": runMode.diagnosticsOnly ? [] : ApprovalHistory.recent(at: historyURL),
        ]
        do { try BridgeEnvironment.saveStatus(data) }
        catch { statusItem.button?.toolTip = "诊断状态未能保存；请检查本应用状态目录权限。" }
    }
}

@main
struct EntryPoint {
    static func main() {
        let delegate = BridgeApp()
        NSApplication.shared.delegate = delegate
        withExtendedLifetime(delegate) { NSApplication.shared.run() }
    }
}
