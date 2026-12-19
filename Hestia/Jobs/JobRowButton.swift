// Single-click versus double-click for job list rows.
// Swift note: the same delay the map uses, so a double-click does not
// also fire the single-click action.

internal import AppKit
internal import SwiftUI

/// Button that waits before a single click so a double-click can cancel it.
struct JobRowButton<Content: View>: View {
    var onSingle: () -> Void
    var onDouble: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content

    @State private var clickWork: DispatchWorkItem?

    var body: some View {
        Button(action: handleClick) {
            content()
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func handleClick() {
        let count = NSApp.currentEvent?.clickCount ?? 1
        if onDouble == nil {
            onSingle()
            return
        }
        if count >= 2 || clickWork != nil {
            clickWork?.cancel()
            clickWork = nil
            onDouble?()
            return
        }
        let work = DispatchWorkItem {
            self.clickWork = nil
            onSingle()
        }
        clickWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + FolderClickTiming.singleClickDelay, execute: work)
    }
}
