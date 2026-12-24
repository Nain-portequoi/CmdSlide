import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let engine = SliderEngine()
    private let input = KeyAndCursor()
    private let hud = HUD()
    private let defaults = UserDefaults.standard

    private var statusItem: NSStatusItem?
    private var permissionTimer: Timer?
    private var watchdog: Timer?
    private var lastFrame = Date()
    private var level: Float?
    private var ready = false

    private var swapped: Bool {
        get { defaults.bool(forKey: "swapped") }
        set { defaults.set(newValue, forKey: "swapped") }
    }

    /// 1.0 = toute la hauteur du trackpad fait passer de 0 à 100 %.
    private var sensitivity: Float {
        get {
            let saved = defaults.float(forKey: "sensitivity")
            return saved > 0 ? saved : 1.3
        }
        set { defaults.set(newValue, forKey: "sensitivity") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(
            systemSymbolName: "slider.vertical.3", accessibilityDescription: "CmdSlide")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item

        engine.onStart = { [weak self] side in self?.slideStarted(side) }
        engine.onMove = { [weak self] side, delta in self?.slideMoved(side, delta) }
        engine.onEnd = { [weak self] in self?.slideEnded() }
        input.onKeyChange = { [weak self] held in self?.engine.setKeyHeld(held) }
        Trackpad.shared.onFrame = { [weak self] touches in
            self?.lastFrame = Date()
            self?.engine.process(touches)
            self?.input.holdCursor()
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)

        let option = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([option: true] as CFDictionary)
        activate()
    }

    func applicationWillTerminate(_ notification: Notification) {
        input.releaseCursor()
        Trackpad.shared.stop()
    }

    /// Réessaie toutes les 2 s tant que l'autorisation n'est pas accordée.
    private func activate() {
        guard input.start() else {
            if permissionTimer == nil {
                permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                    self?.activate()
                }
            }
            return
        }
        permissionTimer?.invalidate()
        permissionTimer = nil
        ready = true
        Trackpad.shared.start()
    }

    @objc private func didWake() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.restart() }
    }

    @objc private func restart() {
        guard ready else { return }
        engine.reset()
        Trackpad.shared.start()
    }

    // MARK: - Glissement

    private func isVolume(_ side: Side) -> Bool { (side == .right) != swapped }

    private func slideStarted(_ side: Side) {
        level = isVolume(side) ? Volume.get() : Brightness.get()
        input.freezeCursor()
        showLevel(side)

        // Sécurité : si le trackpad ne répond plus, on libère le pointeur.
        watchdog?.invalidate()
        watchdog = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self = self, Date().timeIntervalSince(self.lastFrame) > 0.5 else { return }
            self.engine.reset()
        }
    }

    private func slideMoved(_ side: Side, _ delta: Float) {
        guard let current = level else { return }
        let next = min(1, max(0, current + delta * sensitivity))
        level = next
        if isVolume(side) { Volume.set(next) } else { Brightness.set(next) }
        showLevel(side)
    }

    private func slideEnded() {
        watchdog?.invalidate()
        watchdog = nil
        input.releaseCursor()
        hud.hideSoon()
    }

    private func showLevel(_ side: Side) {
        let icon: String
        if isVolume(side) {
            icon = (level ?? 1) <= 0.001 ? "speaker.slash.fill" : "speaker.wave.2.fill"
        } else {
            icon = "sun.max.fill"
        }
        hud.show(icon: icon, value: level)
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        if ready {
            let status = NSMenuItem(title: "Maintiens ⌘ droite et glisse sur un bord", action: nil, keyEquivalent: "")
            status.isEnabled = false
            menu.addItem(status)
        } else {
            add(to: menu, "Autoriser dans Accessibility…", #selector(openPermission))
        }
        menu.addItem(.separator())

        add(to: menu, "Volume à gauche, luminosité à droite", #selector(toggleSwap), on: swapped)

        let speedMenu = NSMenu()
        let speeds: [(String, Float)] = [("Lente", 0.8), ("Normale", 1.3), ("Rapide", 2.0)]
        for (title, value) in speeds {
            let item = add(to: speedMenu, title, #selector(pickSensitivity(_:)), on: abs(sensitivity - value) < 0.01)
            item.representedObject = value
        }
        let speed = NSMenuItem(title: "Sensibilité", action: nil, keyEquivalent: "")
        speed.submenu = speedMenu
        menu.addItem(speed)

        add(to: menu, "Ouvrir au démarrage", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add(to: menu, "Redétecter le trackpad", #selector(restart))
        menu.addItem(.separator())
        add(to: menu, "Quitter CmdSlide", #selector(quit))
    }

    @discardableResult
    private func add(to menu: NSMenu, _ title: String, _ action: Selector, on: Bool = false) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.state = on ? .on : .off
        menu.addItem(item)
        return item
    }

    @objc private func toggleSwap() { swapped.toggle() }

    @objc private func pickSensitivity(_ sender: NSMenuItem) {
        if let value = sender.representedObject as? Float { sensitivity = value }
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSSound.beep()
        }
    }

    @objc private func openPermission() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
