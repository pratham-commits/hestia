// App entry. `@main` is where macOS starts Hestia.
// Swift note: `App` is the SwiftUI application type. `WindowGroup` opens the window.

import SwiftUI

@main
struct HestiaApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .frame(minWidth: 880, minHeight: 560)
        }
        .windowStyle(.automatic)
        .defaultSize(width: 1100, height: 740)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
