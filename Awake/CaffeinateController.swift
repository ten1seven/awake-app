import Foundation

/// Owns the single `caffeinate` child process Awake manages.
///
/// The process's termination handler is the source of truth for `isActive`:
/// whether the user turned it off or something else killed the process,
/// the state flips back to Off.
@MainActor
final class CaffeinateController: ObservableObject {
    @Published private(set) var isActive = false

    private static let executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")

    private var process: Process?

    func toggle() {
        isActive ? stop() : start()
    }

    func start() {
        stop()

        let p = Process()
        p.executableURL = Self.executableURL
        // -d: keep the display awake. -i: keep the system awake.
        // -w <our pid>: caffeinate exits on its own if Awake crashes or is force-quit.
        p.arguments = ["-di", "-w", String(ProcessInfo.processInfo.processIdentifier)]
        p.terminationHandler = { [weak self] ended in
            Task { @MainActor in self?.handleExit(of: ended) }
        }

        do {
            try p.run()
            process = p
            isActive = true
        } catch {
            NSLog("Awake: failed to start caffeinate: \(error)")
            isActive = false
        }
    }

    func stop() {
        guard let p = process else {
            isActive = false
            return
        }
        process = nil
        isActive = false
        if p.isRunning {
            p.terminate()
            // Reap synchronously so a quick on→off→on, or app quit, never leaves a straggler.
            p.waitUntilExit()
        }
    }

    private func handleExit(of ended: Process) {
        guard ended === process else { return } // a process we already replaced or stopped
        process = nil
        isActive = false
    }
}
