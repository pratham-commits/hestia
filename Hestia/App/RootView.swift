// Window root: FDA gate, or sidebar + the selected job.
// Swift note: `NavigationSplitView` is the native sidebar-plus-detail layout.

import AppKit
import SwiftUI

struct RootView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if state.showFDAGate {
                FullDiskAccessGate()
            } else {
                NavigationSplitView {
                    SidebarView()
                        .navigationSplitViewColumnWidth(min: 200, ideal: 228, max: 280)
                } detail: {
                    switch state.job {
                    case .storage:
                        StorageMapPane()
                    default:
                        JobPlaceholderView(job: state.job)
                    }
                }
            }
        }
        .background(Hearth.windowBackground(dark: scheme == .dark))
        .onAppear {
            state.refreshFDA()
            if !state.showFDAGate, state.scanPhase == .idle {
                state.startScan()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.refreshFDA()
        }
    }
}
