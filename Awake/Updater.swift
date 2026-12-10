import AppKit
import Sparkle

/// Sparkle auto-updates. Checks daily against the appcast on the project's GitHub Pages site
/// (SUFeedURL in Info.plist) and installs only updates signed with the project's EdDSA key.
@MainActor
final class Updater: NSObject, SPUStandardUserDriverDelegate {
    /// A version the daily check found that hasn't been looked at yet. Awake has no window, so Sparkle's
    /// could open unseen behind other apps; the right-click menu offers it instead.
    private(set) var availableVersion: String?
    private var controller: SPUStandardUpdaterController?

    override init() {
        super.init()
        // Builds run from DerivedData (Debug, Xcode) never update themselves.
        guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil,
              !Bundle.main.bundlePath.contains("/DerivedData/") else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
    }

    var isAvailable: Bool { controller != nil }
    var canCheckForUpdates: Bool { controller?.updater.canCheckForUpdates ?? false }

    func checkForUpdates() {
        NSApp.activate(ignoringOtherApps: true)
        controller?.checkForUpdates(nil)
    }

    static var currentVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    // MARK: Gentle reminders for a background app

    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    nonisolated func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem,
                                                                          andInImmediateFocus immediateFocus: Bool) -> Bool {
        immediateFocus
    }

    nonisolated func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool,
                                                               forUpdate update: SUAppcastItem,
                                                               state: SPUUserUpdateState) {
        guard !state.userInitiated else { return }
        let version = update.displayVersionString
        Task { @MainActor in self.availableVersion = version }
    }

    nonisolated func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        Task { @MainActor in self.availableVersion = nil }
    }

    nonisolated func standardUserDriverWillFinishUpdateSession() {
        Task { @MainActor in self.availableVersion = nil }
    }
}
