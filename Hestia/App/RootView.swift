// Window root: FDA gate, or sidebar + the selected job.
// Swift note: `NavigationSplitView` is the native sidebar-plus-detail layout.

internal import AppKit
internal import SwiftUI

/// Root of the main window.
struct RootView: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if state.isShowingFullDiskAccessGate {
                FullDiskAccessGate()
            } else if state.isAwaitingInitialScan {
                ScanWaitView()
            } else {
                NavigationSplitView {
                    SidebarView()
                        .navigationSplitViewColumnWidth(min: 200, ideal: 228, max: 280)
                } detail: {
                    NavigationStack {
                        switch state.job {
                        case .storage:
                            StorageMapPane()
                        default:
                            JobPlaceholderView(job: state.job)
                        }
                    }
                }
                .navigationSplitViewStyle(.balanced)
            }
        }
        .background(Hearth.windowBackground(dark: scheme == .dark))
        .task {
            state.refreshFullDiskAccess()
            if !state.isShowingFullDiskAccessGate, state.scanPhase == .idle {
                state.startScan()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.refreshFullDiskAccess()
        }
    }
}
