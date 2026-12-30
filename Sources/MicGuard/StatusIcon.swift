import AppKit
import MicGuardCore

private final class ActionItem: NSMenuItem {
    var handler: (() -> Void)?
    @objc func run() { handler?() }
}

@MainActor final class StatusIcon: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    /// Actions run on the daemon's queue, so they cannot overlap a protection check.
    private let queue: DispatchQueue
    private let recheck: () -> Void
    private var state = IconState.off

    init(queue: DispatchQueue, recheck: @escaping () -> Void) {
        self.queue = queue; self.recheck = recheck
        super.init()
        let menu = NSMenu(); menu.autoenablesItems = false; menu.delegate = self
        item.menu = menu
        update(state, visible: true)
    }

    func update(_ state: IconState, visible: Bool) {
        self.state = state
        let image = NSImage(systemSymbolName: state.symbol, accessibilityDescription: "MicGuard: \(state.summary)")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.appearsDisabled = state == .off
        item.button?.toolTip = "MicGuard: \(state.summary)"
        if item.isVisible != visible { item.isVisible = visible }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let entries = menuEntries((try? devices()) ?? [], config: (try? MicGuard.load()) ?? Config(), active: (try? current()) ?? 0, state: state, now: Date(), timeText: timeText)
        fill(menu, entries)
    }

    private func fill(_ menu: NSMenu, _ entries: [MenuEntry]) {
        menu.removeAllItems()
        for entry in entries {
            if entry.isSeparator { menu.addItem(.separator()); continue }
            let item = ActionItem(title: entry.title, action: nil, keyEquivalent: "")
            item.state = entry.checked ? .on : .off
            item.isEnabled = entry.action != nil || !entry.children.isEmpty
            if let action = entry.action {
                item.target = item; item.action = #selector(ActionItem.run)
                item.handler = { [weak self] in self?.perform(action) }
            }
            if !entry.children.isEmpty {
                let submenu = NSMenu(); submenu.autoenablesItems = false
                fill(submenu, entry.children); item.submenu = submenu
            }
            menu.addItem(item)
        }
    }

    private func perform(_ action: MenuAction) {
        if action == .openLog { NSWorkspace.shared.open(logURL); return }
        if action == .quit, !confirmQuit() { return }
        queue.async { [recheck] in
            do { try performMenuAction(action); recheck() }
            catch {
                log("\(error)")
                DispatchQueue.main.async { Self.alert("MicGuard could not do that", "\(error)", buttons: ["OK"]) }
            }
        }
    }

    private func confirmQuit() -> Bool {
        Self.alert("Quit MicGuard?", "Protection and startup at login will be turned off. Your microphone choices are kept. To start again, open MicGuard.command or run micguard lock.", buttons: ["Quit", "Cancel"]) == .alertFirstButtonReturn
    }

    @discardableResult private static func alert(_ title: String, _ text: String, buttons: [String]) -> NSApplication.ModalResponse {
        let alert = NSAlert(); alert.messageText = title; alert.informativeText = text
        buttons.forEach { alert.addButton(withTitle: $0) }
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal()
    }
}

func performMenuAction(_ action: MenuAction) throws {
    switch action {
    case .choosePrimary(let uid):
        var c = try load(); c.primary = uid; c.fallbacks.removeAll { $0 == uid }; try save(c)
        try turnProtectionOn()
    case .borrow(let uid):
        guard let device = try devices().first(where: { $0.uid == uid }) else { throw Failure("This microphone is no longer connected") }
        let c = try load()
        if c.locked, c.activePause(at: Date()) == nil { _ = try pauseProtection("1h") }
        try select(device)
    case .turnOn: try turnProtectionOn()
    case .turnOff: var c = try load(); c.locked = false; try save(c)
    case .pause(let minutes): _ = try pauseProtection("\(minutes)m")
    case .resume: _ = try resumeProtection()
    case .setNotifications(let enabled): _ = try setNotifications(enabled)
    case .openLog: break
    case .quit:
        var c = try load(); c.locked = false; try save(c)
        try removeIfPresent(plistURL)
        // Unloading the agent ends this process, so it comes last.
        if running() { try launchctl(["bootout", "\(domain)/\(label)"], allowFailure: true) }
        exit(0)
    }
}
