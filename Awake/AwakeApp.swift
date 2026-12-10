import AppKit
import Combine
import ServiceManagement

@main
enum AwakeApp {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

/// Owns the status item. Left-click toggles; right-click (or Control-click) shows
/// Launch at Login, Check for Updates and Quit.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The system default renders symbols at about 13 pt in the menu bar, which looks small next to
    /// other items. 16 pt fills the bar without touching its edges.
    private static let iconConfiguration = NSImage.SymbolConfiguration(pointSize: 16, weight: .regular)

    private let controller = CaffeinateController()
    private var statusItem: NSStatusItem!
    private let notifier = Notifier()
    private var cancellables: Set<AnyCancellable> = []

    private let updater = Updater()

    /// Rebuilt for each right-click so the update items and checkmark are current.
    private func makeContextMenu() -> NSMenu {
        let menu = NSMenu()
        if let version = updater.availableVersion {
            menu.addItem(withTitle: "Install Awake \(version)…", action: #selector(checkForUpdates), keyEquivalent: "").target = self
            menu.addItem(.separator())
        }
        // Read the checkmark fresh: it can also be changed in System Settings › Login Items.
        let login = menu.addItem(withTitle: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        if updater.isAvailable {
            let check = menu.addItem(withTitle: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "")
            check.target = self
            check.isEnabled = updater.canCheckForUpdates
        }
        menu.addItem(.separator())
        let version = menu.addItem(withTitle: "Awake \(Updater.currentVersion)", action: nil, keyEquivalent: "")
        version.isEnabled = false
        menu.addItem(withTitle: "Quit Awake", action: #selector(quit), keyEquivalent: "q").target = self
        menu.autoenablesItems = false
        return menu
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        controller.$isActive
            .sink { [weak self] isActive in self?.updateIcon(isActive: isActive) }
            .store(in: &cancellables)
        // Every real On/Off change notifies, however it happened: a click, launch, quit,
        // or caffeinate being killed from outside. removeDuplicates comes first so repeated
        // Off values (start() calls stop() first) collapse into the initial one, which dropFirst skips.
        controller.$isActive
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] isActive in self?.notifier.post(isActive: isActive) }
            .store(in: &cancellables)

        // Launching Awake means you want the Mac kept awake, so start On.
        controller.start()
    }

    /// Turns off first and gives the "Off" notification up to two seconds to reach the system,
    /// since a request still in flight is lost when the app exits.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard controller.isActive else { return .terminateNow }
        controller.stop()

        var replied = false
        let reply = {
            guard !replied else { return }
            replied = true
            sender.reply(toApplicationShouldTerminate: true)
        }
        Task { await notifier.flush(); reply() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { reply() }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        // `-w <pid>` is the backup if this never runs (crash, force-quit).
        controller.stop()
        NotchbarBridge.remove()
    }

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            // Attach the menu only for this click so a plain left-click stays a toggle.
            statusItem.menu = makeContextMenu()
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            controller.toggle()
        }
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            NSLog("Awake: launch at login change failed: \(error)")
        }
        // macOS can hold a new login item for the user's approval; send them where they can give it.
        if service.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    @objc private func checkForUpdates() {
        updater.checkForUpdates()
    }

    @objc private func quit() {
        NSApp.terminate(nil) // applicationShouldTerminate turns it off and notifies
    }

    private func updateIcon(isActive: Bool) {
        guard let button = statusItem.button else { return }
        let state = isActive ? "On" : "Off"
        button.image = NSImage(systemSymbolName: isActive ? "eye.fill" : "eye.slash",
                               accessibilityDescription: "Awake: \(state)")?
            .withSymbolConfiguration(Self.iconConfiguration)
        button.toolTip = "Awake is \(state). Click to turn \(isActive ? "off" : "on")."
        button.setAccessibilityLabel("Awake: \(state)")
        NotchbarBridge.publish(isActive: isActive)
    }
}
