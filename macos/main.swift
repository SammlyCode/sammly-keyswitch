import AppKit
import ApplicationServices
import Carbon
import ServiceManagement

// Manual registered shortcut; automatic mode inspects only Space keyDown and
// invalidating navigation keyCodes without reading typed characters from events.
private let appName = "Sammly KeySwitch"
private let website = URL(string: "https://sammly.com/")!
private let signature: OSType = 0x534B5357 // SKSW

final class KeySwitchApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var status: NSStatusItem!
    private var hotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var converter: KeyboardConverter?
    private var automatic: AutoCorrection?
    private var autoEnabled = false
    private var keyMonitor: Any?
    private var mouseMonitor: Any?
    private var appObserver: NSObjectProtocol?
    private var permissionTimer: Timer?
    private var automaticEpoch: UInt64 = 0
    private var autoSpaceSeen = false
    private let autoMonitorMenuTag = 7301
    private var pendingClipboardRestore: (() -> Void)?

    private let browserBundles: Set<String> = [
        "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.dev", "com.google.Chrome.canary",
        "com.microsoft.edgemac", "com.brave.Browser", "company.thebrowser.Browser",
        "com.apple.Safari", "org.mozilla.firefox", "com.vivaldi.Vivaldi", "com.operasoftware.Opera",
        "com.kagi.kagimacOS"
    ]

    private let autoNativeBundles: Set<String> = [
        "com.apple.TextEdit", "com.apple.Notes", "com.apple.mail",
        "com.apple.iWork.Pages", "com.apple.Stickies", "com.apple.MobileSMS",
        "com.microsoft.Word"
    ]

    private let invalidatingKeyCodes: Set<UInt16> = [
        UInt16(kVK_Return), UInt16(kVK_ANSI_KeypadEnter), UInt16(kVK_Tab), UInt16(kVK_Escape),
        UInt16(kVK_Delete), UInt16(kVK_ForwardDelete),
        UInt16(kVK_LeftArrow), UInt16(kVK_RightArrow), UInt16(kVK_UpArrow), UInt16(kVK_DownArrow),
        UInt16(kVK_Home), UInt16(kVK_End), UInt16(kVK_PageUp), UInt16(kVK_PageDown)
    ]

    private var enabled = true
    private var switchLayout = true
    private var busy = false
    private var browserPaste = true
    private var resultLabel = "Ready · جاهز"
    private let prefsStore = AppPreferencesStore()
    private var onboardingDone = false
    private var wasTrusted = false
    private var permissionAlertShownThisSession = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let url = Bundle.main.url(forResource: "layout", withExtension: "json"),
              let bytes = try? Data(contentsOf: url),
              let engine = try? KeyboardConverter(data: bytes) else {
            NSApp.terminate(nil)
            return
        }
        converter = engine
        if let words = Bundle.main.url(forResource: "auto-words", withExtension: "json"),
           let data = try? Data(contentsOf: words) {
            automatic = try? AutoCorrection(converter: engine, data: data)
        }

        let state = prefsStore.loadState()
        enabled = state.enabled
        autoEnabled = state.autoCorrect
        switchLayout = state.switchLayout
        browserPaste = state.browserPaste
        onboardingDone = state.onboardingDone
        wasTrusted = AXIsProcessTrusted()

        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let result = InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let pointer = userData else { return OSStatus(eventNotHandledErr) }
            let app = Unmanaged<KeySwitchApp>.fromOpaque(pointer).takeUnretainedValue()
            DispatchQueue.main.async { app.convertSelection() }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &eventHandler)
        if result != noErr { resultLabel = "Manual shortcut unavailable" }

        registerShortcut()
        if !wasTrusted && enabled {
            resultLabel = "Accessibility required · الصلاحيات مطلوبة"
        } else if !enabled {
            resultLabel = "Paused · متوقف"
        }
        rebuildMenu()

        appObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.automaticEpoch &+= 1
        }

        DispatchQueue.main.async {
            self.runFirstLaunchOrPermissionCheck()
            self.refreshAutoMonitor()
        }
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.pollAccessibilityAndMonitors()
        }
    }

    private func isInstalledInApplications() -> Bool {
        let path = Bundle.main.bundleURL.path
        return path.hasPrefix("/Applications/") || path.hasPrefix(NSHomeDirectory() + "/Applications/")
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func runFirstLaunchOrPermissionCheck() {
        if !isInstalledInApplications() {
            if !onboardingDone {
                let a = NSAlert()
                a.messageText = "Move to Applications · انقل التطبيق إلى Applications"
                a.informativeText = "For reliable Accessibility permissions and Launch at login, move Sammly KeySwitch.app into your Applications folder and open it from there.\n\nلعمل الصلاحيات وبدء التشغيل بشكل مستقر، يُفضّل نقل التطبيق إلى مجلد Applications."
                a.addButton(withTitle: "Continue · متابعة")
                a.addButton(withTitle: "Quit · خروج")
                NSApp.activate(ignoringOtherApps: true)
                if a.runModal() == .alertSecondButtonReturn {
                    NSApp.terminate(nil)
                    return
                }
            }
            return
        }

        if !onboardingDone {
            let a = NSAlert()
            a.messageText = "Welcome to Sammly KeySwitch · أهلاً بك في صمملي"
            a.informativeText = "Automatic Arabic ↔ English keyboard-layout correction after Space, plus manual shortcut Control + Option + L.\n\n• Enabled, Auto Correct, Keyboard Switching, and Browser Compatibility are ready by default.\n• 100% offline: no keystroke logging, cloud inference, or telemetry.\n• Requires Accessibility permission on the next step.\n\nتصحيح تلقائي للغة الكتابة بعد المسافة، أو يدوياً عبر Control + Option + L. يعمل محلياً بالكامل بدون أي تتبع."
            let loginCheck = NSButton(checkboxWithTitle: "Launch at login · بدء التشغيل مع النظام", target: nil, action: nil)
            loginCheck.state = .on
            loginCheck.sizeToFit()
            a.accessoryView = loginCheck
            a.addButton(withTitle: "Continue · متابعة")
            a.addButton(withTitle: "Manual only · يدوي فقط")
            NSApp.activate(ignoringOtherApps: true)
            let enableAuto = a.runModal() == .alertFirstButtonReturn
            let wantsLogin = loginCheck.state == .on

            autoEnabled = enableAuto
            onboardingDone = true
            prefsStore.completeOnboarding(autoCorrect: enableAuto)
            if wantsLogin { enableLogin() }
            rebuildMenu()
        }

        if !AXIsProcessTrusted() {
            promptForAccessibilityIfNeeded()
        } else {
            refreshAutoMonitor()
            updateReadyStatusAfterPermission()
        }
    }

    private func promptForAccessibilityIfNeeded() {
        guard !AXIsProcessTrusted(), !permissionAlertShownThisSession else { return }
        permissionAlertShownThisSession = true
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        guard !AXIsProcessTrusted() else {
            refreshAutoMonitor()
            updateReadyStatusAfterPermission()
            return
        }
        let a = NSAlert()
        a.messageText = "Accessibility Permission Required · الصلاحيات مطلوبة"
        a.informativeText = "Enable Sammly KeySwitch in System Settings → Privacy & Security → Accessibility. KeySwitch activates automatically as soon as you grant permission—no restart required.\n\nفعّل Sammly KeySwitch من إعدادات النظام ← الخصوصية والأمان ← إمكانية الوصول، وسيبدأ العمل تلقائياً دون إعادة تشغيل."
        a.addButton(withTitle: "Open Accessibility Settings · فتح الإعدادات")
        a.addButton(withTitle: "Later · لاحقاً")
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertFirstButtonReturn {
            openAccessibilitySettings()
        }
    }

    private func pollAccessibilityAndMonitors() {
        let trusted = AXIsProcessTrusted()
        if trusted != wasTrusted {
            wasTrusted = trusted
            if trusted {
                permissionAlertShownThisSession = false
                refreshAutoMonitor()
                updateReadyStatusAfterPermission()
                return
            } else {
                removeEventMonitors()
                if enabled {
                    resultLabel = "Accessibility required · الصلاحيات مطلوبة"
                }
                rebuildMenu()
                if onboardingDone {
                    promptForAccessibilityIfNeeded()
                }
                return
            }
        }
        refreshAutoMonitor()
    }

    private func updateReadyStatusAfterPermission() {
        if !enabled {
            resultLabel = "Paused · متوقف"
        } else if !AXIsProcessTrusted() {
            resultLabel = "Accessibility required · الصلاحيات مطلوبة"
        } else if hotKey == nil {
            resultLabel = "Manual shortcut unavailable"
        } else if autoEnabled && keyMonitor == nil {
            resultLabel = "Auto: monitor unavailable"
        } else {
            resultLabel = autoEnabled ? "Ready · جاهز" : "Manual only · يدوي"
        }
        rebuildMenu()
    }

    private func refreshAutoMonitor() {
        let wanted = enabled && autoEnabled && automatic != nil && AXIsProcessTrusted()
        if !wanted {
            removeEventMonitors()
            return
        }
        guard keyMonitor == nil else { return }
        autoSpaceSeen = false
        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return }
            // Never read event.characters or retain typed keys.
            if event.keyCode == UInt16(kVK_Space) {
                guard !event.isARepeat,
                      event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty,
                      InputSourceManager.isKeyboardLayoutActive() else {
                    self.automaticEpoch &+= 1
                    return
                }
                self.spacePressed()
            } else if self.invalidatingKeyCodes.contains(event.keyCode) {
                self.automaticEpoch &+= 1
            }
        }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.automaticEpoch &+= 1
        }
        if resultLabel.hasPrefix("Accessibility required") && AXIsProcessTrusted() {
            resultLabel = "Ready · جاهز"
            rebuildMenu()
        }
    }

    private func removeEventMonitors() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
            automaticEpoch &+= 1
        }
        if let monitor = mouseMonitor {
            NSEvent.removeMonitor(monitor)
            mouseMonitor = nil
        }
    }

    @objc private func toggleAuto() {
        autoEnabled.toggle()
        prefsStore.saveAutoCorrect(autoEnabled)
        onboardingDone = true
        automaticEpoch &+= 1
        autoSpaceSeen = false
        refreshAutoMonitor()
        if autoEnabled && !AXIsProcessTrusted() { requestAccess() }
        report(autoEnabled ? (keyMonitor != nil ? "Auto Correct on · تلقائي" : "Auto waiting for Accessibility · الصلاحيات") : "Manual only · يدوي")
    }

    private func registerShortcut() {
        if let h = hotKey { UnregisterEventHotKey(h); hotKey = nil }
        guard enabled else { return }
        guard eventHandler != nil else { resultLabel = "Manual shortcut unavailable"; return }
        let id = EventHotKeyID(signature: signature, id: 1)
        let rc = RegisterEventHotKey(UInt32(kVK_ANSI_L), UInt32(controlKey | optionKey), id, GetApplicationEventTarget(), 0, &hotKey)
        if rc != noErr { resultLabel = "Manual shortcut in use · الاختصار مشغول" }
    }

    private func item(_ title: String, _ action: Selector? = nil, checked: Bool? = nil) -> NSMenuItem {
        let x = NSMenuItem(title: title, action: action, keyEquivalent: "")
        x.target = self
        if let checked { x.state = checked ? .on : .off }
        return x
    }

    private var autoStatusText: String {
        if !autoEnabled { return "Auto: off · متوقف" }
        if !enabled { return "Auto: paused · متوقف مؤقتاً" }
        if !AXIsProcessTrusted() { return "Auto: Accessibility required" }
        if keyMonitor == nil { return "Auto: monitor unavailable" }
        return autoSpaceSeen ? "Monitor: Space received · المسافة" : "Monitor: waiting for Space · المسافة"
    }

    private func autoReport(_ message: String) {
        resultLabel = message
        if let menu = status.menu, menu.items.count > 1 {
            menu.items[1].title = message
        }
    }

    private func rebuildMenu() {
        if let url = Bundle.main.url(forResource: "menu-bar-template", withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            image.size = NSSize(width: 18, height: 18)
            image.isTemplate = true
            status.button?.image = image
            status.button?.imagePosition = .imageLeft
            status.button?.title = enabled ? "" : "⏸"
            status.button?.alphaValue = enabled ? 1 : 0.55
        } else {
            status.button?.title = enabled ? "w↔ص" : "w↔ص ⏸"
        }
        status.button?.toolTip = appName
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self

        let heading = item("Sammly KeySwitch · 1")
        heading.isEnabled = false
        menu.addItem(heading)

        let info = item(resultLabel)
        info.isEnabled = false
        menu.addItem(info)

        menu.addItem(.separator())
        menu.addItem(item("Enabled · تفعيل", #selector(toggleEnabled), checked: enabled))

        let autoItem = item("Auto Correct · تصحيح تلقائي", #selector(toggleAuto), checked: autoEnabled)
        autoItem.isEnabled = automatic != nil
        menu.addItem(autoItem)

        let autoStatus = item(autoStatusText)
        autoStatus.tag = autoMonitorMenuTag
        autoStatus.isEnabled = false
        menu.addItem(autoStatus)

        menu.addItem(item("Switch keyboard · تبديل اللغة", #selector(toggleLayout), checked: switchLayout))
        menu.addItem(item("Browser compatibility · توافق المتصفح", #selector(toggleBrowserPaste), checked: browserPaste))
        menu.addItem(item("Launch at login · بدء التشغيل", #selector(toggleLogin), checked: SMAppService.mainApp.status == .enabled))
        if SMAppService.mainApp.status == .requiresApproval {
            menu.addItem(item("Approve in Login Items · السماح", #selector(openLoginSettings)))
        }
        menu.addItem(item(AXIsProcessTrusted() ? "Accessibility: allowed · الصلاحيات" : "Grant Accessibility · منح الصلاحية", #selector(requestAccess)))
        let shortcut = item(enabled && hotKey == nil ? "Manual shortcut unavailable" : "Select text → Control + Option + L")
        shortcut.isEnabled = false
        menu.addItem(shortcut)

        menu.addItem(.separator())
        menu.addItem(item("About · صمملي", #selector(about)))
        menu.addItem(item("Visit sammly.com", #selector(visit)))
        menu.addItem(item("How to uninstall · إزالة البرنامج", #selector(uninstallHelp)))
        menu.addItem(item("Quit · خروج", #selector(quit)))
        status.menu = menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshAutoMonitor()
        if enabled && !AXIsProcessTrusted() { resultLabel = "Accessibility required · الصلاحيات مطلوبة" }
        else if resultLabel.hasPrefix("Accessibility required") && AXIsProcessTrusted() { resultLabel = "Ready · جاهز" }
        if menu.items.count > 1 { menu.items[1].title = resultLabel }
        for menuItem in menu.items {
            if menuItem.tag == autoMonitorMenuTag { menuItem.title = autoStatusText }
            if menuItem.action == #selector(toggleLogin) { menuItem.state = SMAppService.mainApp.status == .enabled ? .on : .off }
            if menuItem.action == #selector(requestAccess) {
                menuItem.title = AXIsProcessTrusted() ? "Accessibility: allowed · الصلاحيات" : "Grant Accessibility · منح الصلاحية"
            }
        }
    }

    private func report(_ message: String, failed: Bool = false) {
        resultLabel = message
        rebuildMenu()
        if failed { NSSound.beep() }
    }

    @objc private func toggleEnabled() {
        enabled.toggle()
        automaticEpoch &+= 1
        registerShortcut()
        refreshAutoMonitor()
        prefsStore.saveEnabled(enabled)
        if !enabled { resultLabel = "Paused · متوقف" }
        else if !AXIsProcessTrusted() { resultLabel = "Accessibility required · الصلاحيات مطلوبة" }
        else if hotKey == nil { resultLabel = "Manual shortcut unavailable" }
        else { resultLabel = "Ready · جاهز" }
        rebuildMenu()
    }

    @objc private func toggleLayout() {
        switchLayout.toggle()
        prefsStore.saveSwitchLayout(switchLayout)
        rebuildMenu()
    }

    @objc private func toggleBrowserPaste() {
        browserPaste.toggle()
        prefsStore.saveBrowserPaste(browserPaste)
        rebuildMenu()
    }

    @objc private func openLoginSettings() { SMAppService.openSystemSettingsLoginItems() }

    private func enableLogin() {
        do {
            if SMAppService.mainApp.status != .enabled && SMAppService.mainApp.status != .requiresApproval {
                try SMAppService.mainApp.register()
            }
        } catch {
            report("Login setting unavailable · إعداد غير متاح", failed: true)
            return
        }
        if SMAppService.mainApp.status == .requiresApproval {
            report("Approve in Login Items · السماح")
            openLoginSettings()
        } else {
            report(SMAppService.mainApp.status == .enabled ? "Login enabled · بدء التشغيل مفعّل" : "Login not enabled · غير مفعّل")
        }
    }

    @objc private func toggleLogin() {
        if SMAppService.mainApp.status == .requiresApproval { openLoginSettings(); return }
        if SMAppService.mainApp.status == .enabled {
            do {
                try SMAppService.mainApp.unregister()
                report("Login disabled · بدء التشغيل متوقف")
            } catch {
                report("Login setting unavailable", failed: true)
            }
        } else {
            enableLogin()
        }
    }

    @objc private func requestAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if !AXIsProcessTrusted() { openAccessibilitySettings() }
        refreshAutoMonitor()
        report(AXIsProcessTrusted() ? "Ready · جاهز" : "Enable in Privacy & Security · فعّل الصلاحية")
    }

    @objc private func about() {
        let a = NSAlert()
        a.messageText = "Sammly KeySwitch · 1"
        a.informativeText = "تصحيح لغة الكيبورد العربي والإنجليزي\nFree open-source utility by Sammly · صمملي\nAuto Correct: fixes Arabic ↔ English layout mistakes after Space in supported editors and browsers.\nManual: select text, then Control + Option + L.\nNo typed-text logging. Browser compatibility may temporarily use the clipboard.\nhttps://sammly.com/"
        if let url = Bundle.main.url(forResource: "sammly-logo", withExtension: "png"), let image = NSImage(contentsOf: url) {
            let v = NSImageView(frame: NSRect(x: 0, y: 0, width: 96, height: 96))
            v.image = image
            v.imageScaling = .scaleProportionallyDown
            v.wantsLayer = true
            v.layer?.backgroundColor = NSColor.white.cgColor
            v.layer?.cornerRadius = 12
            a.accessoryView = v
        }
        a.addButton(withTitle: "OK")
        a.addButton(withTitle: "sammly.com")
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertSecondButtonReturn { visit() }
    }

    @objc private func visit() { NSWorkspace.shared.open(website) }

    @objc private func uninstallHelp() {
        let a = NSAlert()
        a.messageText = "Remove Sammly KeySwitch"
        a.informativeText = "Turn off Launch at login, quit the app, then move Sammly KeySwitch.app from Applications to Trash. Remove its Accessibility entry in System Settings if desired. No files are deleted automatically."
        a.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }

    @objc private func quit() { NSApp.terminate(nil) }

    func applicationWillTerminate(_ notification: Notification) {
        pendingClipboardRestore?()
        pendingClipboardRestore = nil
        permissionTimer?.invalidate()
        removeEventMonitors()
        if let obs = appObserver { NSWorkspace.shared.notificationCenter.removeObserver(obs) }
        if let h = hotKey { UnregisterEventHotKey(h) }
        if let e = eventHandler { RemoveEventHandler(e) }
    }

    private func modifiersReleased() -> Bool {
        let flags = CGEventSource.flagsState(.combinedSessionState)
        return flags.intersection([.maskControl, .maskAlternate, .maskCommand, .maskShift]).isEmpty
    }

    private func automaticTarget(_ pid: pid_t) -> AXUIElement? {
        guard enabled, autoEnabled else { return nil }
        return AccessibilityBridge.automaticTarget(
            pid: pid,
            allowedNativeBundles: autoNativeBundles,
            browserBundles: browserBundles
        )
    }

    private func sameCaret(_ pid: pid_t, _ el: AXUIElement, _ location: Int) -> Bool {
        guard let now = automaticTarget(pid), CFEqual(el, now), modifiersReleased(),
              let r = AccessibilityBridge.range(now), r.length == 0, r.location == location else { return false }
        return true
    }

    private func isTrailingSpace(_ el: AXUIElement, caret: Int) -> Bool {
        guard caret > 0,
              let last = AccessibilityBridge.textInRange(el, CFRange(location: caret - 1, length: 1)),
              let scalar = last.unicodeScalars.first,
              last.unicodeScalars.count == 1 else { return false }
        return AutoCorrection.isSpaceBoundary(scalar)
    }

    private func spacePressed() {
        guard enabled, autoEnabled else { return }
        autoSpaceSeen = true
        guard !busy else { return }
        automaticEpoch &+= 1
        let epoch = automaticEpoch
        guard let front = NSWorkspace.shared.frontmostApplication else {
            autoReport("Auto: no focused application")
            return
        }
        let pid = front.processIdentifier
        guard let el = automaticTarget(pid) else {
            autoReport("Auto: editor unsupported or protected")
            return
        }
        guard let r = AccessibilityBridge.range(el), r.length == 0, r.location >= 0 else {
            autoReport("Auto: caret unavailable or text selected")
            return
        }
        // Space keyDown precedes the target editor's Space insertion; wait briefly for commit.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.022) { [weak self] in
            self?.settledSpace(epoch, pid, el, r.location, attempts: 4)
        }
    }

    private func settledSpace(_ epoch: UInt64, _ pid: pid_t, _ el: AXUIElement, _ anchor: Int, attempts: Int) {
        guard automaticEpoch == epoch, enabled, autoEnabled, !busy else { return }
        guard let now = automaticTarget(pid), CFEqual(el, now) else {
            autoReport("Auto: focus changed; skipped")
            return
        }
        guard modifiersReleased(),
              let r = AccessibilityBridge.range(now), r.length == 0,
              r.location == anchor || (anchor < Int.max && r.location == anchor + 1) else {
            autoReport("Auto: caret moved; skipped")
            return
        }
        if isTrailingSpace(now, caret: r.location) {
            correctLastWord(pid, now, r.location)
            return
        }
        if attempts > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.015) { [weak self] in
                self?.settledSpace(epoch, pid, el, anchor, attempts: attempts - 1)
            }
        } else {
            autoReport("Auto: trailing Space not accessible")
        }
    }

    private func correctLastWord(_ pid: pid_t, _ el: AXUIElement, _ caret: Int) {
        guard let automatic else { autoReport("Auto: dictionary unavailable"); return }
        guard sameCaret(pid, el, caret) else { autoReport("Auto: caret changed; skipped"); return }
        guard caret >= 4 else { autoReport("Auto: word too short"); return }

        guard let tailInfo = AccessibilityBridge.paragraphTail(el, caret: caret) else {
            autoReport("Auto: text range unavailable")
            return
        }
        guard let candidate = automatic.candidate(tail: tailInfo.tail, atDocumentStart: tailInfo.atStart) else {
            autoReport("Auto: no confident match · لا تغيير")
            return
        }

        let originalLength = candidate.original.utf16.count
        let target = CFRange(location: caret - originalLength, length: originalLength)
        let result = KeyboardConverter.Result(text: candidate.replacement, direction: candidate.direction)
        guard target.location >= 0, sameCaret(pid, el, caret),
              AccessibilityBridge.textInRange(el, target) == candidate.original else {
            autoReport("Auto: candidate changed; skipped")
            return
        }

        let bundle = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? ""
        let isBrowser = browserBundles.contains(bundle)
        let usePaste = isBrowser && browserPaste
        let direct = !usePaste && AccessibilityBridge.canSet(el, kAXSelectedTextAttribute as CFString)
        guard direct || usePaste else {
            autoReport(isBrowser ? "Auto: enable Browser compatibility" : "Auto: replacement unsupported")
            return
        }

        let snapshot = usePaste ? ClipboardManager.snapshot(automaticOnly: true) : nil
        if usePaste && snapshot == nil {
            autoReport("Auto: clipboard protected or too large")
            return
        }
        guard sameCaret(pid, el, caret),
              AccessibilityBridge.textInRange(el, target) == candidate.original else {
            autoReport("Auto: target changed; skipped")
            return
        }

        busy = true
        guard AccessibilityBridge.setRange(el, target) else {
            busy = false
            autoReport("Auto: selection unsupported")
            return
        }
        finishAutomaticSelection(pid, el, target, candidate.original, caret, result, snapshot, attempts: 8)
    }

    private func autoSelectionMatches(_ pid: pid_t, _ el: AXUIElement, _ target: CFRange, _ expected: String) -> Bool {
        guard AXIsProcessTrusted(), !IsSecureEventInputEnabled(),
              NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
              let now = AccessibilityBridge.focusedElement(for: pid),
              CFEqual(el, now), AccessibilityBridge.isEditable(now),
              let r = AccessibilityBridge.range(now),
              r.location == target.location, r.length == target.length,
              let actual = AccessibilityBridge.textInRange(now, r),
              AccessibilityBridge.normalizeSpaces(actual) == AccessibilityBridge.normalizeSpaces(expected) else {
            return false
        }
        return true
    }

    private func finishAutomaticSelection(_ pid: pid_t, _ el: AXUIElement, _ target: CFRange, _ text: String, _ caret: Int,
                                          _ result: KeyboardConverter.Result, _ snapshot: ClipboardSnapshot?, attempts: Int) {
        guard enabled, autoEnabled, let now = automaticTarget(pid), CFEqual(now, el), modifiersReleased() else {
            restoreAutoCaret(pid, el, target, text, caret)
            busy = false
            autoReport("Auto: focus or modifiers changed")
            return
        }
        if !autoSelectionMatches(pid, el, target, text) {
            let currentRange = AccessibilityBridge.range(now)
            let rangeStillSettling = currentRange.map { $0.location == caret || $0.location == target.location } ?? false
            let targetUnchanged = AccessibilityBridge.textInRange(now, target).map(AccessibilityBridge.normalizeSpaces)
                == AccessibilityBridge.normalizeSpaces(text)
            if attempts > 0, rangeStillSettling, targetUnchanged {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.015) { [weak self] in
                    self?.finishAutomaticSelection(pid, el, target, text, caret, result, snapshot, attempts: attempts - 1)
                }
                return
            }
            restoreAutoCaret(pid, el, target, text, caret)
            busy = false
            autoReport("Auto: selection changed; skipped")
            return
        }

        if let snapshot {
            guard browserPaste else {
                restoreAutoCaret(pid, el, target, text, caret)
                busy = false
                return
            }
            pasteReplacement(pid, el, target, text, result, automaticCaret: caret, prepared: snapshot)
            return
        }

        guard AccessibilityBridge.canSet(el, kAXSelectedTextAttribute as CFString) else {
            restoreAutoCaret(pid, el, target, text, caret)
            busy = false
            autoReport("Auto: text replacement unavailable")
            return
        }
        let rc = AXUIElementSetAttributeValue(el, kAXSelectedTextAttribute as CFString, result.text as CFString)
        if rc == .success {
            finishAutomaticVerification(pid, el, target, text, caret, result, restore: nil, attempts: 4)
        } else {
            restoreAutoCaret(pid, el, target, text, caret)
            busy = false
            autoReport("Auto: editor rejected replacement · تحقق من النص")
        }
    }

    private func restoreAutoCaret(_ pid: pid_t, _ el: AXUIElement, _ target: CFRange, _ text: String, _ caret: Int) {
        if autoSelectionMatches(pid, el, target, text), modifiersReleased() {
            _ = AccessibilityBridge.setRange(el, CFRange(location: caret, length: 0))
        }
    }

    private func finishAutomaticVerification(_ pid: pid_t, _ el: AXUIElement, _ target: CFRange, _ original: String,
                                              _ originalCaret: Int, _ result: KeyboardConverter.Result,
                                              restore: (() -> Void)?, attempts: Int) {
        let n = result.text.utf16.count
        let replacementRange = CFRange(location: target.location, length: n)
        let end = target.location + n
        if enabled, autoEnabled, let now = automaticTarget(pid), CFEqual(el, now),
           let actual = AccessibilityBridge.textInRange(el, replacementRange),
           AccessibilityBridge.normalizeSpaces(actual) == result.text,
           modifiersReleased() {
            if autoSelectionMatches(pid, el, replacementRange, result.text) {
                _ = AccessibilityBridge.setRange(el, CFRange(location: end, length: 0))
            }
            if sameCaret(pid, el, end) {
                restore?()
                pendingClipboardRestore = nil
                busy = false
                let message = "Auto corrected · تم التصحيح تلقائياً"
                if switchLayout {
                    autoReport(InputSourceManager.selectLayout(result.direction) ? message : message + " · add target keyboard")
                } else {
                    autoReport(message)
                }
                return
            }
        }

        if attempts > 0, enabled, autoEnabled, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { [weak self] in
                self?.finishAutomaticVerification(pid, el, target, original, originalCaret, result, restore: restore, attempts: attempts - 1)
            }
            return
        }

        restore?()
        pendingClipboardRestore = nil
        restoreAutoCaret(pid, el, target, original, originalCaret)
        busy = false
        autoReport("Auto: replacement not verified · لم يتم التحقق")
    }

    // MARK: - Manual Correction (Control + Option + L)

    private func convertSelection() {
        guard enabled, !busy, let converter else { return }
        guard AXIsProcessTrusted() else {
            report("Grant Accessibility · امنح الصلاحية", failed: true)
            return
        }
        guard let front = NSWorkspace.shared.frontmostApplication,
              let el = AccessibilityBridge.focusedElement(for: front.processIdentifier),
              AccessibilityBridge.isEditable(el) else {
            report("Editor unsupported or secure · محرر غير مدعوم", failed: true)
            return
        }
        guard let text = AccessibilityBridge.selectedText(el),
              let r = AccessibilityBridge.range(el), r.length > 0 else {
            report("Select text first · حدد النص أولاً", failed: true)
            return
        }
        guard let result = converter.convert(text) else {
            report("Mixed or unsupported text · نص مختلط", failed: true)
            return
        }
        busy = true
        finishWhenReleased(front.processIdentifier, el, r, text, result, 60)
    }

    private func stillSelected(_ pid: pid_t, _ el: AXUIElement, _ r: CFRange, _ text: String) -> Bool {
        guard enabled, AXIsProcessTrusted(),
              NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
              let now = AccessibilityBridge.focusedElement(for: pid),
              CFEqual(el, now), AccessibilityBridge.isEditable(now),
              AccessibilityBridge.selectedText(now) == text,
              let n = AccessibilityBridge.range(now),
              n.location == r.location, n.length == r.length else { return false }
        return true
    }

    private func finishWhenReleased(_ pid: pid_t, _ el: AXUIElement, _ r: CFRange, _ text: String, _ result: KeyboardConverter.Result, _ attempts: Int) {
        guard stillSelected(pid, el, r, text) else {
            busy = false
            report("Selection changed · تغير التحديد", failed: true)
            return
        }
        if !modifiersReleased() {
            guard attempts > 0 else {
                busy = false
                report("Release shortcut keys · اترك المفاتيح", failed: true)
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.025) {
                self.finishWhenReleased(pid, el, r, text, result, attempts - 1)
            }
            return
        }

        let bundle = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? ""
        if browserPaste, browserBundles.contains(bundle), AccessibilityBridge.canSet(el, kAXSelectedTextRangeAttribute as CFString) {
            pasteReplacement(pid, el, r, text, result)
            return
        }

        if AccessibilityBridge.canSet(el, kAXSelectedTextAttribute as CFString) {
            let rc = AXUIElementSetAttributeValue(el, kAXSelectedTextAttribute as CFString, result.text as CFString)
            if rc == .success {
                verifyDirectManualReplacement(pid, el, r, text, result, attempts: 3)
                return
            }
        }

        if browserPaste, AccessibilityBridge.canSet(el, kAXSelectedTextRangeAttribute as CFString) {
            pasteReplacement(pid, el, r, text, result)
            return
        }

        busy = false
        report("Editor rejected replacement · المحرر رفض التحويل", failed: true)
    }

    private func verifyDirectManualReplacement(_ pid: pid_t, _ el: AXUIElement, _ r: CFRange, _ original: String, _ result: KeyboardConverter.Result, attempts: Int) {
        let n = result.text.utf16.count
        let checkRange = CFRange(location: r.location, length: n)
        if let actual = AccessibilityBridge.textInRange(el, checkRange, maxLen: 4096),
           AccessibilityBridge.normalizeSpaces(actual) == AccessibilityBridge.normalizeSpaces(result.text) {
            busy = false
            converted(result)
            return
        }
        if attempts > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.025) {
                self.verifyDirectManualReplacement(pid, el, r, original, result, attempts: attempts - 1)
            }
            return
        }
        // Some WebKit/Electron controls return .success for AXSelectedText without mutating DOM.
        if browserPaste, stillSelected(pid, el, r, original),
           AccessibilityBridge.canSet(el, kAXSelectedTextRangeAttribute as CFString) {
            pasteReplacement(pid, el, r, original, result)
            return
        }
        busy = false
        report("Editor rejected replacement · المحرر رفض التحويل", failed: true)
    }

    private func converted(_ result: KeyboardConverter.Result, pasted: Bool = false) {
        let message = pasted ? "Paste sent · تحقق من النص" : "Converted · تم التصحيح"
        if switchLayout {
            report(InputSourceManager.selectLayout(result.direction) ? message : message + " · add target keyboard")
        } else {
            report(message)
        }
    }

    private func pasteReplacement(_ pid: pid_t, _ el: AXUIElement, _ r: CFRange, _ text: String, _ result: KeyboardConverter.Result,
                                  automaticCaret: Int? = nil, prepared: ClipboardSnapshot? = nil) {
        func abort(_ message: String) {
            if let caret = automaticCaret { restoreAutoCaret(pid, el, r, text, caret) }
            busy = false
            if automaticCaret != nil { autoReport(message) } else { report(message, failed: true) }
        }
        func targetStillSelected() -> Bool {
            if automaticCaret != nil {
                return enabled && autoEnabled && browserPaste && autoSelectionMatches(pid, el, r, text)
            }
            return stillSelected(pid, el, r, text)
        }

        guard let snapshot = prepared ?? ClipboardManager.snapshot(automaticOnly: automaticCaret != nil) else {
            abort("Clipboard protected or too large · الحافظة محمية")
            return
        }
        guard targetStillSelected(), modifiersReleased(),
              let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false),
              let own = ClipboardManager.writeTemporaryText(result.text, expecting: snapshot.initialChangeCount) else {
            abort("Target or clipboard changed · حاول مجدداً")
            return
        }

        down.flags = .maskCommand
        up.flags = .maskCommand

        let restore: () -> Void = {
            ClipboardManager.restoreIfUnchanged(snapshot, ownChangeCount: own)
        }
        pendingClipboardRestore = restore

        guard targetStillSelected(), modifiersReleased() else {
            restore()
            pendingClipboardRestore = nil
            abort("Paste cancelled · تم الإلغاء")
            return
        }

        down.postToPid(pid)
        up.postToPid(pid)

        if let caret = automaticCaret {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.035) { [weak self] in
                self?.finishAutomaticVerification(pid, el, r, text, caret, result, restore: restore, attempts: 10)
            }
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { [weak self] in
            self?.finishManualVerification(pid, el, r, result, restore: restore, attempts: 12)
        }
    }

    private func finishManualVerification(_ pid: pid_t, _ el: AXUIElement, _ r: CFRange,
                                          _ result: KeyboardConverter.Result, restore: @escaping () -> Void, attempts: Int) {
        let n = result.text.utf16.count
        let checkRange = CFRange(location: r.location, length: n)
        if enabled, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
           let now = AccessibilityBridge.focusedElement(for: pid), CFEqual(el, now),
           let actual = AccessibilityBridge.textInRange(now, checkRange, maxLen: 4096),
           AccessibilityBridge.normalizeSpaces(actual) == AccessibilityBridge.normalizeSpaces(result.text) {
            restore()
            pendingClipboardRestore = nil
            busy = false
            converted(result)
            return
        }
        if attempts > 0, enabled, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.035) { [weak self] in
                self?.finishManualVerification(pid, el, r, result, restore: restore, attempts: attempts - 1)
            }
            return
        }
        restore()
        pendingClipboardRestore = nil
        busy = false
        if NSWorkspace.shared.frontmostApplication?.processIdentifier == pid && enabled {
            converted(result, pasted: true)
        } else {
            report("Paste sent · تحقق من النص")
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = KeySwitchApp()
app.delegate = delegate
app.run()
