// Window root: FDA gate, or sidebar + the selected job.
// Swift note: a plain `HStack` keeps both panes inside the window.
// `NavigationSplitView` plus a spacer in either column can grow taller
// than the window, which is how Applications went blank.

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
                mainSplit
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

    /// Sidebar and job, both clipped to the window.
    private var mainSplit: some View {
        let dark = scheme == .dark
        return HStack(spacing: 0) {
            SidebarView()
                .frame(width: 228)
                .frame(maxHeight: .infinity)
            Rectangle()
                .fill(Hearth.hair(dark: dark))
                .frame(width: 1)
                .frame(maxHeight: .infinity)
            jobPane
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .navigationTitle(windowTitle)
        .sheet(isPresented: trashSheetPresented) {
            TrashPreviewSheet()
                .environment(state)
        }
        .sheet(isPresented: commandSheetPresented) {
            CommandPreviewSheet()
                .environment(state)
        }
    }

    private var trashSheetPresented: Binding<Bool> {
        Binding(
            get: { !state.trashPreview.isEmpty },
            set: { open in
                if !open { state.cancelTrash() }
            }
        )
    }

    /// Title bar label: folder name on the map, job name otherwise.
    private var windowTitle: String {
        if state.job != .storage {
            return state.job.title
        }
        return state.currentNode?.name ?? "Storage"
    }

    private var commandSheetPresented: Binding<Bool> {
        Binding(
            get: { state.commandPreview != nil },
            set: { open in
                if !open { state.cancelCommand() }
            }
        )
    }

    /// Storage map or a job pane. Every sidebar job is live.
    @ViewBuilder
    private var jobPane: some View {
        switch state.job {
        case .storage:
            StorageMapPane()
        case .applications:
            ApplicationsPane()
        case .leftovers:
            LeftoversPane()
        case .largeFiles:
            LargeFilesPane()
        case .developer:
            DeveloperJunkPane()
        case .homebrew:
            HomebrewPane()
        case .plugins:
            PluginsPane()
        }
    }
}
