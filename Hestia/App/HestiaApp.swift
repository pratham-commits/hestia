// App entry. `@main` is where macOS starts Hestia.
// Swift note: `App` is the SwiftUI application type. `WindowGroup` opens the window.

internal import SwiftUI

/// Hestia application.
@main
struct HestiaApp: App {
    /// Runs the headless self-test when launched with `--self-test`.
    init() {
        LayoutSelfTest.runIfNeeded()
    }

    /// Window state. `@State` owns an `@Observable` model.
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(state)
                .frame(minWidth: 880, minHeight: 560)
        }
        .windowStyle(.automatic)
        .defaultSize(width: 1100, height: 740)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
