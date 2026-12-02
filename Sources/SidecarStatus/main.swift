import AppKit
import SidecarCore

// `sidecar-status --print` prints the current state and exits (handy for scripts).
if CommandLine.arguments.contains("--print") {
    let state = MainActor.assumeIsolated { SidecarProbe.current() }
    print(state.summary)
    exit(state == .inactive ? 1 : 0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}
