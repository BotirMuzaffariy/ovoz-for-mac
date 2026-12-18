import AppKit
import AVFoundation
import OvozCore
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let rightOption: UInt16 = 61
    private static let escape: UInt16 = 53
    /// NX_DEVICERALTKEYMASK: the right Option key itself, whatever the left one does.
    private static let rightOptionMask: UInt = 0x40
    private static let copiedMessage = "📋 Nusxalandi, ⌘V bosing"
    private static let previewLength = 70
    private static let maxSeconds = 300.0
    /// Audio still in the microphone buffers when the key is released.
    private static let tailSeconds = 0.15

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let hud = HUD()
    private let recorder = Recorder()
    private let recognition = DispatchQueue(label: "ovoz.recognition", qos: .userInitiated)
    private var loaded: (model: String, recognizer: Recognizer)? // only on `recognition`
    private var hotkey = HotkeyLogic()
    private var monitors: [Any] = []
    private var recording = 0 // number of the current recording, for its time limit
    private var stopping = false
    private var live: (typing: LiveTyping, session: LiveSessionBox)? // the live dictation being recorded
    private var finishing: [LiveTyping] = [] // recorded, their last words still to come

    private var isLiveMode: Bool {
        get { !UserDefaults.standard.bool(forKey: "typeAfterSpeaking") }
        set { UserDefaults.standard.set(!newValue, forKey: "typeAfterSpeaking") }
    }

    private var language: Language {
        get {
            let id = UserDefaults.standard.string(forKey: "language")
            return Language.all.first { $0.id == id } ?? Language.all[0]
        }
        set { UserDefaults.standard.set(newValue.id, forKey: "language") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setIcon(.idle)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        if !UserDefaults.standard.bool(forKey: "launchedBefore") {
            UserDefaults.standard.set(true, forKey: "launchedBefore")
            try? SMAppService.mainApp.register()
        }
        AVCaptureDevice.requestAccess(for: .audio) { _ in }
        let prompt = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(prompt)
        installMonitorsWhenTrusted()
        preload(language)
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.detachLive() }
    }

    // MARK: - Hotkey

    /// Global key events arrive only after the user allows Accessibility.
    private func installMonitorsWhenTrusted() {
        guard AXIsProcessTrusted() else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.installMonitorsWhenTrusted() }
            return
        }
        let events: NSEvent.EventTypeMask = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown]
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: events, handler: { [weak self] in self?.handle($0) }) {
            monitors.append(monitor)
        }
        hud.show("Ovoz tayyor: o'ng ⌥ ni bosib turib gapiring", for: 3)
    }

    private func handle(_ event: NSEvent) {
        guard !Keyboard.isOurs(event) else { return }
        if event.type == .flagsChanged, event.keyCode == Self.rightOption {
            let down = event.modifierFlags.rawValue & Self.rightOptionMask != 0
            if down, !event.modifierFlags.isDisjoint(with: [.command, .control, .shift]) { return }
            perform(down ? hotkey.press(at: event.timestamp) : hotkey.release(at: event.timestamp))
        } else {
            let isEscape = event.type == .keyDown && event.keyCode == Self.escape
            perform(hotkey.otherInput(isEscape: isEscape))
            if event.type != .flagsChanged { interruptLive() }
        }
    }

    /// Another app came to the front: keep listening, but type nothing there.
    private func detachLive() {
        finishing.forEach { $0.detach() }
        live?.typing.detach()
    }

    private func perform(_ action: HotkeyLogic.Action) {
        switch action {
        case .none: break
        case .start: startRecording()
        case .stop: finishRecording()
        case .cancel:
            abandonRecording()
        }
    }

    private func abandonRecording() {
        recorder.stop()
        live?.typing.stop()
        live = nil
        setIcon(.idle)
        hud.hide()
    }

    /// The cursor may have moved: live corrections would now delete the user's own text.
    private func interruptLive() {
        for typing in finishing where typing.isTyping { typing.stop() }
        guard let live, live.typing.isTyping else { return }
        hotkey.reset()
        abandonRecording()
    }

    // MARK: - Dictation

    private func startRecording() {
        guard !stopping else { return hotkey.reset() }
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            hotkey.reset()
            return hud.show("Mikrofonga ruxsat bering: System Settings → Privacy & Security → Microphone", for: 5)
        }
        do {
            if isLiveMode {
                try startLive()
            } else {
                try recorder.start()
            }
        } catch {
            live = nil
            hotkey.reset()
            return hud.show("Xato: \(error.localizedDescription)", for: 4)
        }
        recording += 1
        let current = recording
        // Nothing is shown for a single tap: only once the press is too long to be one, or is a double tap.
        DispatchQueue.main.asyncAfter(deadline: .now() + HotkeyLogic.tapSeconds) { [weak self] in
            guard let self, self.recording == current, self.recorder.isRunning, !self.stopping else { return }
            self.setIcon(.recording)
            self.hud.show("🔴 Gapiring… (\(self.language.title))")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.maxSeconds) { [weak self] in
            guard let self, self.recording == current, self.recorder.isRunning else { return }
            self.hotkey.reset()
            self.finishRecording()
        }
    }

    private func finishRecording() {
        guard !stopping else { return }
        stopping = true
        setIcon(.working)
        hud.show("Yozilmoqda…")
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.tailSeconds) { [self] in
            stopping = false
            // Interrupted during the delay: already stopped.
            guard recorder.isRunning else { return }
            let samples = recorder.stop()
            if let live {
                self.live = nil
                return finishLive(live.typing, live.session)
            }
            let language = language
            recognition.async { [self] in
                let result = Result { try recognizer(for: language).transcribe(samples, language: language) }
                DispatchQueue.main.async { self.finished(result) }
            }
        }
    }

    private func finished(_ result: Result<String, Error>) {
        let busy = recorder.isRunning // the next dictation has already started
        if !busy { setIcon(.idle) }
        switch result {
        case .success(let text) where text.isEmpty:
            if !busy { hud.show("Nutq eshitilmadi", for: 1.5) }
        case .success(let text):
            if FocusReader.current() == .notText {
                TextInserter.copy(text)
                hud.show(Self.copiedMessage, for: 4)
            } else {
                if !busy { hud.hide() }
                TextInserter.insert(text + " ")
            }
        case .failure(let error):
            hud.show("Xato: \(error.localizedDescription)", for: 4)
        }
    }

    // MARK: - Live dictation

    /// A live session, created and used only on `recognition`.
    private final class LiveSessionBox {
        var result: Result<LiveSession, Error>?
    }

    private func startLive() throws {
        let typing = LiveTyping()
        let box = LiveSessionBox()
        let language = language
        recognition.async { [self] in
            box.result = Result { LiveSession(recognizer: try recognizer(for: language), language: language) }
        }
        live = (typing, box)
        try recorder.start { [recognition, weak self] samples in
            recognition.async {
                guard let text = try? box.result?.get().push(samples) else { return }
                DispatchQueue.main.async {
                    guard typing.update(to: text), let self, self.live?.typing === typing, !text.isEmpty else { return }
                    self.hud.show("🔴 " + (text.count > Self.previewLength ? "…" : "") + text.suffix(Self.previewLength))
                }
            }
        }
    }

    private func finishLive(_ typing: LiveTyping, _ box: LiveSessionBox) {
        finishing.append(typing)
        recognition.async { [self] in
            let result = Result { try box.result?.get().finish() ?? "" }
            DispatchQueue.main.async { [self] in
                finishing.removeAll { $0 === typing }
                let busy = recorder.isRunning
                if !busy { setIcon(.idle) }
                switch result {
                case .success(let text):
                    if typing.finish(with: text) {
                        hud.show(Self.copiedMessage, for: 4)
                    } else if !busy { text.isEmpty ? hud.show("Nutq eshitilmadi", for: 1.5) : hud.hide() }
                case .failure(let error):
                    hud.show("Xato: \(error.localizedDescription)", for: 4)
                }
            }
        }
    }

    /// Call on `recognition`. Keeps one model in memory.
    private func recognizer(for language: Language) throws -> Recognizer {
        if let loaded, loaded.model == language.model { return loaded.recognizer }
        loaded = nil
        let models = Bundle.main.resourceURL!.appendingPathComponent("Models")
        let recognizer = try Recognizer(modelsDirectory: models, model: language.model)
        loaded = (language.model, recognizer)
        return recognizer
    }

    private func preload(_ language: Language) {
        recognition.async { [self] in
            do {
                _ = try recognizer(for: language)
            } catch {
                DispatchQueue.main.async { self.hud.show("Model yuklanmadi: \(error.localizedDescription)", for: 6) }
            }
        }
    }

    // MARK: - Menu

    private func setIcon(_ icon: StatusIcon) {
        statusItem.button?.image = icon.image
    }

    func menuWillOpen(_ menu: NSMenu) { interruptLive() }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if AXIsProcessTrusted() {
            menu.addItem(withTitle: "O'ng ⌥: bosib turing yoki 2 marta bosing", action: nil, keyEquivalent: "")
        } else {
            let item = menu.addItem(withTitle: "⚠️ Accessibility ruxsatini bering…", action: #selector(openAccessibility), keyEquivalent: "")
            item.target = self
        }
        menu.addItem(.separator())
        for (title, live) in [("Jonli yozish", true), ("Gapirib bo'lgach yozish", false)] {
            let item = menu.addItem(withTitle: title, action: #selector(pickMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = live
            item.state = live == isLiveMode ? .on : .off
        }
        menu.addItem(.separator())
        for (i, language) in Language.all.enumerated() {
            let item = menu.addItem(withTitle: language.title, action: #selector(pickLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.tag = i
            item.state = language == self.language ? .on : .off
        }
        menu.addItem(.separator())
        let login = menu.addItem(withTitle: "Mac yonganda ishga tushsin", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(withTitle: "Chiqish", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc private func pickLanguage(_ item: NSMenuItem) {
        language = Language.all[item.tag]
        preload(language)
    }

    @objc private func pickMode(_ item: NSMenuItem) {
        isLiveMode = item.representedObject as? Bool ?? true
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            hud.show("Xato: \(error.localizedDescription)", for: 4)
        }
    }

    @objc private func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}
