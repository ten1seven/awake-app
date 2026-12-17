import AppKit

/// Publishes Awake's On/Off state to Notchbar, a separate app that shows menu bar items hidden
/// behind the notch. Notchbar reads one small JSON file per app from a folder it creates itself.
@MainActor
enum NotchbarBridge {
    private static let fileName = "awake.json"

    private static var lastWritten: Data?

    /// No `ttl`: Awake only changes on a toggle and has no periodic tick to refresh the file with,
    /// so the file stays current until it's rewritten, and `remove()` clears it on quit.
    private struct Payload: Encodable {
        var bundleId: String?
        var title = "Awake"
        var text: String
        var detail: String
        /// Opened when the Notchbar chip or card is clicked; handled by `AppDelegate.application(_:open:)`.
        var action: String
        /// An SF Symbol Notchbar draws in place of the app icon.
        var symbol: String?
        /// Buttons on the Notchbar card.
        var actions: [Button] = []
        /// For Ohm, Notchbar's desktop pet, which has a coffee while the Mac is kept awake. Not shown in the notch.
        var activity: [Activity]?

        struct Button: Encodable {
            var title: String
            var url: String
        }

        struct Activity: Encodable {
            var id = "awake"
            var state = "ambient"
            var kind = "coffee"
            var title = "Awake"
            var url = "awake://open"
        }
    }

    /// Whether Notchbar is still installed. Its folder outlives it, so the folder alone would keep
    /// this app writing files for nobody after Notchbar has been removed.
    private static var notchbarInstalled: Bool {
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.jeremyfields.Notchbar") else { return false }
        return !app.path.contains("/.Trash/")
    }

    /// Notchbar's folder, or nil when Notchbar isn't installed. We never create it: without Notchbar this
    /// app should leave nothing behind. Checked on every publish, so installing Notchbar later just works.
    private static var folder: URL? {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appending(path: "Notchbar/items", directoryHint: .isDirectory)
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue && notchbarInstalled ? url : nil
    }

    /// Called whenever the status item's icon is updated. Writes when the state changed, or when the
    /// file is missing (Notchbar installed, or its folder emptied, since the last write).
    static func publish(isActive: Bool) {
        guard let folder else { return }
        // The same wording as the notifications.
        let payload = Payload(bundleId: Bundle.main.bundleIdentifier, text: isActive ? "On" : "Off",
                              detail: isActive ? "Your Mac won't doze off until you say so."
                                               : "Your Mac can sleep whenever it's ready.",
                              // A click toggles, as a click on the menu bar icon does. It says which
                              // state to end in, not "toggle", so a click on a chip that's a moment
                              // out of date can't flip it the wrong way.
                              action: isActive ? "awake://off" : "awake://on",
                              symbol: isActive ? "eye.fill" : "eye.slash",
                              // The rest of the menu, which a click used to open.
                              actions: [.init(title: "More…", url: "awake://open")],
                              activity: isActive ? [.init()] : nil)
        let file = folder.appending(path: fileName)
        guard let data = try? JSONEncoder().encode(payload) else { return }
        guard data != lastWritten || !FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            try data.write(to: file, options: .atomic)
            lastWritten = data
        } catch {
            NSLog("Awake: couldn't publish to Notchbar: \(error.localizedDescription)")
        }
    }

    /// On quit, so Notchbar doesn't go on showing a state for an app that's no longer running.
    static func remove() {
        guard let folder else { return }
        try? FileManager.default.removeItem(at: folder.appending(path: fileName))
    }
}
