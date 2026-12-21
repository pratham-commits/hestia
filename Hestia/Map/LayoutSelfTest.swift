// Headless click-through of map packing and nest/enter/back.
// Run: build/Hestia.app/Contents/MacOS/Hestia --self-test
// Swift note: this talks to the same NSView the window uses, without needing
// macOS Accessibility permission to drive the GUI.

internal import AppKit
internal import Foundation
internal import SwiftUI

/// Headless map packing and click-through checks.
enum LayoutSelfTest {
    /// PNG dump folder for visual packing checks.
    static let dumpDirectory = "/tmp/hestia-self-test"

    @MainActor
    static func runIfNeeded() {
        guard CommandLine.arguments.contains("--self-test") else { return }
        let ok = run()
        fputs(ok ? "self-test passed\n" : "self-test failed\n", ok ? stdout : stderr)
        exit(ok ? 0 : 1)
    }

    @MainActor
    static func run() -> Bool {
        _ = NSApplication.shared
        try? FileManager.default.createDirectory(
            atPath: dumpDirectory,
            withIntermediateDirectories: true
        )
        var failed = 0
        failed += check("huge Users plus tiny Shared", usersShared())
        failed += check("nested children stay inside parent tile", nestInside())
        failed += check("outer tiles still fit after nest", nestKeepsViewport())
        failed += check("single click nests, does not enter", clickNests())
        failed += check("double click enters without nesting", doubleClickEntersWithoutNesting())
        failed += check("second click cancels pending nest", doubleClickCancelsPendingNest())
        failed += check("command click selects, does not nest", commandClickSelects())
        failed += check("select mode click does not nest", selectModeDoesNotNest())
        failed += check("second select click drops that item", selectClickDeselects())
        failed += check("deselect all leaves select mode", deselectAllLeavesSelectMode())
        failed += check("confirmed trash leaves select mode", trashConfirmLeavesSelectMode())
        failed += check("double click header enters", clickEnters())
        failed += check("header click collapses nest", headerClickCollapses())
        failed += check("header double click enters without collapse", headerDoubleClickEntersWithoutCollapse())
        failed += check("enter then back via AppState", enterAndBack())
        failed += check("breadcrumb copies a POSIX path", breadcrumbCopiesPOSIXPath())
        failed += check("breadcrumb write lands on the pasteboard", breadcrumbPasteboardWrite())
        failed += check("copied path notice shows on the crumbs", copiedPathNoticeRenders())
        failed += check("list expand does not enter", listExpandStays())
        failed += check("list children are size descending", listIsSizeDescending())
        failed += check("eight tiny siblings stay labeled", manyTinySiblings())
        failed += check("Applications job is built", JobSection.applications.isBuilt)
        failed += check("Leftovers job is built", JobSection.leftovers.isBuilt)
        failed += check("Large files job is built", JobSection.largeFiles.isBuilt)
        failed += check("Developer junk job is built", JobSection.developer.isBuilt)
        failed += check("Homebrew job is built", JobSection.homebrew.isBuilt)
        failed += check("Plugins job is built", JobSection.plugins.isBuilt)
        failed += check("Applications catalog uses the scan tree", applicationsCatalogUsesTree())
        failed += check("opening Applications clears select mode", openApplicationsLeavesSelectMode())
        failed += check("Applications trash copy names the job", applicationsTrashWhy())
        failed += check("Leftovers catalog skips display names", leftoversSkipDisplayName())
        failed += check("Leftovers catalog matches installer packages", leftoversInstallerPkg())
        failed += check("Large files honors the 100 MB floor", largeFilesFloor())
        failed += check("Homebrew command is not Trash", homebrewCommandIsNotTrash())
        failed += check("click in empty space does not nest", clickMissDoesNothing())
        failed += check("file tile click does not nest", fileClickDoesNotNest())
        failed += check("many siblings still fit", scaleManySiblings())
        failed += check("list expand twice collapses", listExpandToggles())
        failed += check("select two items then drop one", selectTwoThenDropOne())
        failed += check("empty selection cannot open Trash", emptySelectionNoTrash())
        failed += check("volume and rollup cannot go to Trash", canTrashRejectsVolumeAndRollup())
        failed += check("protected path stays out of the Trash sheet", beginTrashSkipsProtected())
        failed += check("lab file Trash preview then cancel", labTrashPreviewCancels())
        failed += check("opening a job cancels Trash and command", openJobCancelsSheets())
        failed += check("every job can open", everyJobOpens())
        failed += check("leftover why-line on the Trash sheet", leftoversTrashWhy())
        failed += check("large files why-line on the Trash sheet", largeFilesTrashWhy())
        failed += check("developer junk why-line on the Trash sheet", developerJunkTrashWhy())
        failed += check("plugin why-line on the Trash sheet", pluginsTrashWhy())
        failed += check("command sheet is not Trash", commandSheetIsNotTrash())
        failed += check("second command confirm does not run yet", commandSecondConfirmDoesNotRun())
        failed += check("docker volumes extra confirm blocks the first step", commandExtraBlocksFirstConfirm())
        failed += check("zap extra confirm then second confirm still does not run", commandExtraThenSecondConfirm())
        failed += check("Run is a no-op before the second confirm", commandRunRequiresSecondConfirm())
        failed += check("empty docker prune selection cannot confirm", dockerEmptySelectionBlocksConfirm())
        failed += check("unchecking a docker prune row drops it from the command", dockerUncheckDropsRemoval())
        failed += check("Full Disk Access gate helper", fdaGateDecision())
        failed += check("opening System Settings keeps the Full Disk Access gate", fdaOpenSettingsKeepsGate())
        failed += check("leftover lab file Move to Trash via the sheet", leftoverLabLiveTrash())
        failed += check("loading banner is not shown on an empty list", loadingBannerNotWhenEmpty())
        failed += check("loading banner sits above existing rows", loadingBannerWhenRowsExist())
        failed += check("empty list uses one loading sentence", emptyListLoadingCopyOnce())
        failed += check("skipped checklist collapses Mail children", skippedChecklistCollapsesMail())
        failed += check("skipped checklist shows on the storage map", skippedChecklistRenders())
        failed += check("skipped banner starts collapsed", skippedBannerStartsCollapsed())
        failed += check("skipped banner minus expands the list", skippedBannerExpands())
        failed += check("unreadable lab folder is recorded as skipped", skippedUnreadableLabWalk())
        failed += check("refreshing an unreadable folder fills the checklist", refreshUnreadableFillsChecklist())
        failed += check("listing a readable folder drops it from skipped", listingDropsStaleSkip())
        failed += check("enter does not remeasure before listing", enterDoesNotRemeasure())
        failed += check("ownership paints a Library folder as its app", ownershipMapPaintsOwner())
        failed += check("ownership legend names the app", ownershipLegendRenders())
        failed += check("ownership index is reused across lookups", ownershipIndexIsReused())
        failed += check("opening Storage still has app owners", storageJobKeepsOwners())
        failed += check("system app stays off the Trash sheet", systemAppStaysUndeletable())
        failed += check("app Trash preview lists leftovers", appTrashPreviewListsLeftovers())
        failed += check("app Trash preview cancel leaves files", appTrashPreviewCancelLeavesFiles())
        failed += check("unchecked leftover stays after confirm", appTrashUncheckedLeftoverStays())
        return failed == 0
    }

    private static func check(_ name: String, _ ok: Bool) -> Int {
        fputs((ok ? "ok  " : "FAIL  ") + name + "\n", ok ? stdout : stderr)
        return ok ? 0 : 1
    }

    // MARK: Fixture — same shape as the mockup that exposed 2px slivers.

    static func fixture() -> FileNode {
        let shared = file("Shared", "/Users/Shared", 600_000_000, .folder)
        let pratham = file("pratham", "/Users/pratham", 247_400_000_000, .folder, [
            file("Library", "/Users/pratham/Library", 86_000_000_000, .folder, [
                file("Caches", "/Users/pratham/Library/Caches", 28_000_000_000, .folder),
                file("Application Support", "/Users/pratham/Library/Application Support", 22_000_000_000, .folder),
            ]),
            file("Downloads", "/Users/pratham/Downloads", 28_000_000_000, .folder, [
                file("Xcode_16.2.xip", "/Users/pratham/Downloads/Xcode_16.2.xip", 7_210_000_000, .file),
            ]),
        ])
        let users = file("Users", "/Users", 248_000_000_000, .folder, [pratham, shared])
        let apps = file("Applications", "/Applications", 92_000_000_000, .folder)
        let system = file("System", "/System", 22_000_000_000, .folder)
        return file("Macintosh HD", "/", 412_000_000_000, .volume, [users, apps, system])
    }

    private static func file(
        _ name: String,
        _ path: String,
        _ size: Int64,
        _ kind: NodeKind,
        _ children: [FileNode] = []
    ) -> FileNode {
        FileNode(
            url: URL(fileURLWithPath: path),
            name: name,
            size: size,
            logicalSize: size,
            usesPhysicalSize: true,
            kind: kind,
            capacity: kind == .volume ? 512_000_000_000 : nil,
            available: nil,
            isInternal: true,
            isReadable: true,
            isRollup: false,
            children: children
        )
    }

    private static func lookup(_ url: URL, in node: FileNode) -> FileNode? {
        if node.url == url { return node }
        for child in node.children {
            if let hit = lookup(url, in: child) { return hit }
        }
        return nil
    }

    private static func childrenOf(_ root: FileNode) -> (URL) -> [FileNode] {
        { url in lookup(url, in: root)?.children ?? [] }
    }

    private static func makeView(
        root: FileNode,
        nested: Set<URL> = [],
        size: CGSize = CGSize(width: 800, height: 500)
    ) -> TreemapNSView {
        let view = TreemapNSView(frame: NSRect(origin: .zero, size: size))
        view.sourceNodes = root.children
        view.parentURL = root.url
        view.nested = nested
        view.childrenOf = childrenOf(root)
        view.relayout()
        return view
    }

    private static func fits(_ tiles: [TreemapNSView.Tile], in bounds: CGRect, nestedMin: Bool) -> Bool {
        for tile in tiles {
            if tile.frame.maxX > bounds.maxX + 0.6 || tile.frame.maxY > bounds.maxY + 0.6 { return false }
            if tile.frame.minX < bounds.minX - 0.6 || tile.frame.minY < bounds.minY - 0.6 { return false }
            let minW = nestedMin ? 8 : TreemapPacker.floorWidth - 4
            let minH = nestedMin ? 8 : TreemapPacker.floorHeight - 4
            if tile.frame.width < minW || tile.frame.height < minH { return false }
            let childBounds = tile.nest == .zero ? tile.frame : tile.nest
            if !fits(tile.children, in: childBounds, nestedMin: true) { return false }
        }
        return true
    }

    private static func dump(_ view: TreemapNSView, name: String) {
        view.layoutSubtreeIfNeeded()
        view.display()
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        let url = URL(fileURLWithPath: dumpDirectory).appendingPathComponent(name)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }

    private static func usersShared() -> Bool {
        let root = fixture()
        let outer = makeView(root: root)
        dump(outer, name: "map-macintosh-hd.png")
        guard let users = lookup(URL(fileURLWithPath: "/Users"), in: root) else { return false }
        let view = makeView(root: users)
        dump(view, name: "map-users-shared.png")
        guard let shared = view.tiles.first(where: { $0.node.name == "Shared" }) else { return false }
        guard let pratham = view.tiles.first(where: { $0.node.name == "pratham" }) else { return false }
        return shared.frame.width >= TreemapPacker.floorWidth - 4
            && shared.frame.height >= TreemapPacker.floorHeight - 4
            && pratham.frame.width * pratham.frame.height > shared.frame.width * shared.frame.height * 4
            && fits(view.tiles, in: view.bounds, nestedMin: false)
    }

    private static func nestInside() -> Bool {
        let root = fixture()
        let usersURL = URL(fileURLWithPath: "/Users")
        let view = makeView(root: root, nested: [usersURL])
        dump(view, name: "map-users-nested.png")
        guard let users = view.tiles.first(where: { $0.node.name == "Users" }) else { return false }
        guard users.expanded, !users.children.isEmpty else { return false }
        for child in users.children {
            let nest = users.nest.insetBy(dx: -1, dy: -1)
            if !nest.contains(child.frame) { return false }
            if child.frame.width < 8 || child.frame.height < 8 { return false }
        }
        return true
    }

    private static func nestKeepsViewport() -> Bool {
        let root = fixture()
        let view = makeView(root: root, nested: [URL(fileURLWithPath: "/Users")])
        return fits(view.tiles, in: view.bounds, nestedMin: false)
    }

    private static func clickNests() -> Bool {
        let root = fixture()
        let view = makeView(root: root)
        var nestedURL: URL?
        var enteredURL: URL?
        view.onNest = { nestedURL = $0.url }
        view.onEnter = { enteredURL = $0.url }
        guard let users = view.tiles.first(where: { $0.node.name == "Users" }) else { return false }
        let point = CGPoint(x: users.frame.midX, y: users.frame.midY)
        view.handleClick(at: point, clickCount: 1)
        waitForSingleClick()
        return nestedURL?.path == "/Users" && enteredURL == nil
    }

    private static func doubleClickEntersWithoutNesting() -> Bool {
        let root = fixture()
        let view = makeView(root: root)
        var nestedURL: URL?
        var enteredURL: URL?
        view.onNest = { nestedURL = $0.url }
        view.onEnter = { enteredURL = $0.url }
        guard let users = view.tiles.first(where: { $0.node.name == "Users" }) else { return false }
        let point = CGPoint(x: users.frame.midX, y: users.frame.midY)
        view.handleClick(at: point, clickCount: 2)
        return enteredURL?.path == "/Users" && nestedURL == nil
    }

    private static func doubleClickCancelsPendingNest() -> Bool {
        let root = fixture()
        let view = makeView(root: root)
        var nestedURL: URL?
        var enteredURL: URL?
        view.onNest = { nestedURL = $0.url }
        view.onEnter = { enteredURL = $0.url }
        guard let users = view.tiles.first(where: { $0.node.name == "Users" }) else { return false }
        let point = CGPoint(x: users.frame.midX, y: users.frame.midY)
        view.handleClick(at: point, clickCount: 1)
        view.handleClick(at: point, clickCount: 2)
        waitForSingleClick()
        return enteredURL?.path == "/Users" && nestedURL == nil
    }

    private static func waitForSingleClick() {
        RunLoop.main.run(until: Date().addingTimeInterval(FolderClickTiming.singleClickDelay + 0.08))
    }

    private static func commandClickSelects() -> Bool {
        let root = fixture()
        let view = makeView(root: root)
        var nestedURL: URL?
        var selected: FileNode?
        view.onNest = { nestedURL = $0.url }
        view.onToggleSelect = { selected = $0 }
        guard let users = view.tiles.first(where: { $0.node.name == "Users" }) else { return false }
        let point = CGPoint(x: users.frame.midX, y: users.frame.midY)
        view.handleClick(at: point, clickCount: 1, commandKey: true)
        waitForSingleClick()
        return selected?.name == "Users" && nestedURL == nil
    }

    private static func selectModeDoesNotNest() -> Bool {
        let root = fixture()
        let view = makeView(root: root)
        view.isSelecting = true
        var nestedURL: URL?
        var selected: FileNode?
        view.onNest = { nestedURL = $0.url }
        view.onToggleSelect = { selected = $0 }
        guard let users = view.tiles.first(where: { $0.node.name == "Users" }) else { return false }
        let point = CGPoint(x: users.frame.midX, y: users.frame.midY)
        view.handleClick(at: point, clickCount: 1)
        waitForSingleClick()
        return selected?.name == "Users" && nestedURL == nil
    }

    @MainActor
    private static func selectClickDeselects() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        guard let users = state.children(of: state.currentURL).first(where: { $0.name == "Users" }) else {
            return false
        }
        state.selectedURL = users.url
        state.beginSelecting()
        let startedSelected = state.selectedURLs.contains(users.url)
        state.toggleSelection(of: users)
        return startedSelected
            && !state.selectedURLs.contains(users.url)
            && state.selectedURL != users.url
    }

    @MainActor
    private static func deselectAllLeavesSelectMode() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        guard let users = state.children(of: state.currentURL).first(where: { $0.name == "Users" }) else {
            return false
        }
        state.beginSelecting()
        state.toggleSelection(of: users)
        state.deselectAll()
        return !state.isSelecting && state.selectedURLs.isEmpty && state.selectedURL == nil
    }

    @MainActor
    private static func trashConfirmLeavesSelectMode() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        guard let users = state.children(of: state.currentURL).first(where: { $0.name == "Users" }) else {
            return false
        }
        state.beginSelecting()
        state.toggleSelection(of: users)
        state.leaveSelecting()
        return !state.isSelecting && state.selectedURLs.isEmpty
    }

    private static func clickEnters() -> Bool {
        let root = fixture()
        let usersURL = URL(fileURLWithPath: "/Users")
        let view = makeView(root: root, nested: [usersURL])
        var enteredURL: URL?
        view.onEnter = { enteredURL = $0.url }
        guard let users = view.tiles.first(where: { $0.node.name == "Users" }) else { return false }
        let point = CGPoint(x: users.header.midX, y: users.header.midY)
        view.handleClick(at: point, clickCount: 2)
        return enteredURL?.path == "/Users"
    }

    private static func headerClickCollapses() -> Bool {
        let root = fixture()
        let usersURL = URL(fileURLWithPath: "/Users")
        let view = makeView(root: root, nested: [usersURL])
        var collapsed: URL?
        var enteredURL: URL?
        view.onCollapse = { collapsed = $0 }
        view.onEnter = { enteredURL = $0.url }
        guard let users = view.tiles.first(where: { $0.node.name == "Users" }) else { return false }
        view.handleClick(at: CGPoint(x: users.header.midX, y: users.header.midY), clickCount: 1)
        waitForSingleClick()
        return collapsed?.path == "/Users" && enteredURL == nil
    }

    private static func headerDoubleClickEntersWithoutCollapse() -> Bool {
        let root = fixture()
        let usersURL = URL(fileURLWithPath: "/Users")
        let view = makeView(root: root, nested: [usersURL])
        var collapsed: URL?
        var enteredURL: URL?
        view.onCollapse = { collapsed = $0 }
        view.onEnter = { enteredURL = $0.url }
        guard let users = view.tiles.first(where: { $0.node.name == "Users" }) else { return false }
        let point = CGPoint(x: users.header.midX, y: users.header.midY)
        view.handleClick(at: point, clickCount: 1)
        view.handleClick(at: point, clickCount: 2)
        waitForSingleClick()
        return enteredURL?.path == "/Users" && collapsed == nil
    }

    @MainActor
    private static func enterAndBack() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        guard let users = state.children(of: state.currentURL).first(where: { $0.name == "Users" }) else {
            return false
        }
        let start = state.currentURL
        state.nest(users)
        let stillThere = state.currentURL == start && state.nested.contains(users.url)
        state.enter(users)
        let wentIn = state.currentURL == users.url && state.nested.isEmpty
        state.goBack()
        return stillThere && wentIn && (state.currentURL == start)
    }

    private static func breadcrumbCopiesPOSIXPath() -> Bool {
        let support = URL(fileURLWithPath: "/Users/lab/Library/Application Support", isDirectory: true)
        return HestiaURLs.finderPastePath(for: support) == "/Users/lab/Library/Application Support"
            && HestiaURLs.finderPastePath(for: HestiaURLs.volumes) == nil
    }

    private static func breadcrumbPasteboardWrite() -> Bool {
        let marker = "/Users/lab/Library/Application Support"
        guard PasteboardPath.copyPath(marker) else { return false }
        return NSPasteboard.general.string(forType: .string) == marker
    }

    @MainActor
    private static func copiedPathNoticeRenders() -> Bool {
        let support = URL(fileURLWithPath: "/Users/lab/Library/Application Support", isDirectory: true)
        let state = AppState()
        state.installTestTree(fixture())
        state.copyFinderPath(support)
        let dumped = dumpRendered(
            StorageMapPane()
                .environment(state)
                .frame(width: 820, height: 560),
            name: "copied-path-notice.png",
            minBytes: 8_000
        )
        return dumped
            && state.copiedPathNotice == PasteboardPath.copiedNotice
            && NSPasteboard.general.string(forType: .string) == support.path
    }

    @MainActor
    private static func listExpandStays() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        state.setView(.list)
        let start = state.currentURL
        guard let users = state.children(of: start).first(where: { $0.name == "Users" }) else {
            return false
        }
        state.toggleListExpansion(of: users.url)
        var ok = state.currentURL == start && state.listOpen.contains(users.url)
        state.enter(users)
        ok = ok && state.currentURL == users.url
        state.goBack()
        return ok && state.currentURL == start
    }

    @MainActor
    private static func listIsSizeDescending() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        let kids = state.displayChildren(of: state.currentURL)
        let sizes = kids.map(\.size)
        return !sizes.isEmpty && sizes == sizes.sorted(by: >)
    }

    private static func manyTinySiblings() -> Bool {
        let tiny = (0..<8).map { i in
            file("tiny-\(i)", "/tiny-\(i)", Int64(100_000 + i), .folder)
        }
        let huge = file("huge", "/huge", 200_000_000_000, .folder)
        let root = file("disk", "/", 201_000_000_000, .volume, [huge] + tiny)
        let view = makeView(root: root)
        dump(view, name: "map-huge-plus-tinies.png")
        guard view.tiles.count == 9 else { return false }
        return fits(view.tiles, in: view.bounds, nestedMin: false)
    }

    @MainActor
    private static func applicationsCatalogUsesTree() -> Bool {
        let state = AppState()
        state.installTestTree(appsFixture())
        return state.installedApps.map(\.name) == ["Pages", "Safari", "Hestia"]
    }

    @MainActor
    private static func openApplicationsLeavesSelectMode() -> Bool {
        let state = AppState()
        state.installTestTree(appsFixture())
        let pagesURL = URL(fileURLWithPath: "/Applications/Pages.app")
        guard let pages = state.node(at: pagesURL) else { return false }
        state.beginSelecting()
        state.toggleSelection(of: pages)
        state.openJob(.applications)
        return state.job == .applications && !state.isSelecting && state.selectedURLs.isEmpty
    }

    @MainActor
    private static func applicationsTrashWhy() -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(
            "hestia-app-why-\(UUID().uuidString)",
            isDirectory: true
        )
        let app = dir.appendingPathComponent("Sketch.app")
        do {
            try fm.createDirectory(at: app, withIntermediateDirectories: true)
        } catch {
            return false
        }
        let node = file("Sketch.app", app.path, 12_000_000, .file)
        let state = AppState()
        state.installTestTree(file("Macintosh HD", "/", 12_000_000, .volume, [node]))
        state.openJob(.applications)
        guard let live = state.node(at: app) else { return false }
        state.beginTrash(of: live)
        let why = state.trashPreview.first?.why
        state.cancelTrash()
        return why == "Selected in Applications"
    }

    @MainActor
    private static func leftoversSkipDisplayName() -> Bool {
        let home = URL(fileURLWithPath: "/Users/test-home", isDirectory: true)
        let support = home.appendingPathComponent("Library/Application Support", isDirectory: true)
        let discord = file(
            "discord",
            support.appendingPathComponent("discord").path,
            12_000_000,
            .folder
        )
        let sketch = file(
            "com.bohemiancoding.sketch3",
            support.appendingPathComponent("com.bohemiancoding.sketch3").path,
            8_000_000,
            .folder
        )
        let kids: [URL: [FileNode]] = [support: [discord, sketch]]
        let groups = LeftoverCatalog.groups(
            childrenOf: { kids[$0] ?? [] },
            installedIDs: [],
            home: home
        )
        let ids = Set(groups.map(\.bundleID))
        return ids.contains("com.bohemiancoding.sketch3") && !ids.contains("discord")
    }

    @MainActor
    private static func leftoversInstallerPkg() -> Bool {
        let home = URL(fileURLWithPath: "/Users/test-home", isDirectory: true)
        let receipts = home.appendingPathComponent("Library/Receipts", isDirectory: true)
        let pkg = file(
            "com.gone.app.pkg",
            receipts.appendingPathComponent("com.gone.app.pkg").path,
            4_000,
            .file
        )
        let slack = file(
            "Slack.pkg",
            receipts.appendingPathComponent("Slack.pkg").path,
            4_000,
            .file
        )
        let kids: [URL: [FileNode]] = [receipts: [pkg, slack]]
        let groups = LeftoverCatalog.groups(
            childrenOf: { kids[$0] ?? [] },
            installedIDs: [],
            home: home
        )
        let hit = groups.first { $0.bundleID == "com.gone.app" }?.hits.first
        return hit?.rule == .installerPackage
            && hit?.whyLine == "Installer package for com.gone.app · app not installed"
            && !groups.contains { group in
                group.hits.contains { $0.url.lastPathComponent == "Slack.pkg" }
            }
    }

    @MainActor
    private static func largeFilesFloor() -> Bool {
        let home = URL(fileURLWithPath: "/Users/test-home", isDirectory: true)
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let big = file("clip.mov", downloads.appendingPathComponent("clip.mov").path, 150_000_000, .file)
        let small = file("note.txt", downloads.appendingPathComponent("note.txt").path, 12_000, .file)
        let files = LargeFileCatalog.files(
            roots: [downloads],
            childrenOf: { _ in [big, small] },
            home: home
        )
        return files.map(\.url.lastPathComponent) == ["clip.mov"]
    }

    @MainActor
    private static func homebrewCommandIsNotTrash() -> Bool {
        let command = ExternalCommand.brewUninstall(name: "node", zap: true)
        return command.display == "brew uninstall --zap node"
            && command.warning.contains("not Trash")
            && !command.warning.localizedCaseInsensitiveContains("Move to Trash")
    }

    private static func clickMissDoesNothing() -> Bool {
        let root = fixture()
        let view = makeView(root: root)
        var nested = false
        var entered = false
        view.onNest = { _ in nested = true }
        view.onEnter = { _ in entered = true }
        view.handleClick(at: CGPoint(x: -20, y: -20), clickCount: 1)
        waitForSingleClick()
        return !nested && !entered
    }

    private static func fileClickDoesNotNest() -> Bool {
        let clip = file("clip.mov", "/clip.mov", 150_000_000, .file)
        let folder = file("Downloads", "/Downloads", 150_000_000, .folder, [clip])
        let view = makeView(root: folder)
        var nested = false
        view.onNest = { _ in nested = true }
        guard let tile = view.tiles.first(where: { $0.node.name == "clip.mov" }) else { return false }
        view.handleClick(at: CGPoint(x: tile.frame.midX, y: tile.frame.midY), clickCount: 1)
        waitForSingleClick()
        return !nested
    }

    private static func scaleManySiblings() -> Bool {
        let tiny = (0..<24).map { i in
            file("tiny-\(i)", "/tiny-\(i)", Int64(100_000 + i), .folder)
        }
        let huge = file("huge", "/huge", 200_000_000_000, .folder)
        let root = file("disk", "/", 201_000_000_000, .volume, [huge] + tiny)
        let view = makeView(root: root, size: CGSize(width: 1200, height: 800))
        dump(view, name: "map-scale-siblings.png")
        return view.tiles.count == 25 && fits(view.tiles, in: view.bounds, nestedMin: false)
    }

    @MainActor
    private static func listExpandToggles() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        state.setView(.list)
        guard let users = state.children(of: state.currentURL).first(where: { $0.name == "Users" }) else {
            return false
        }
        state.toggleListExpansion(of: users.url)
        let opened = state.listOpen.contains(users.url)
        state.toggleListExpansion(of: users.url)
        return opened && !state.listOpen.contains(users.url)
    }

    @MainActor
    private static func selectTwoThenDropOne() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        let kids = state.children(of: state.currentURL)
        guard kids.count >= 2 else { return false }
        state.beginSelecting()
        state.toggleSelection(of: kids[0])
        state.toggleSelection(of: kids[1])
        let two = state.selectedURLs.count == 2
        state.toggleSelection(of: kids[0])
        return two && state.selectedURLs == Set([kids[1].url]) && state.isSelecting
    }

    @MainActor
    private static func emptySelectionNoTrash() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        state.beginTrash(of: [])
        return state.trashPreview.isEmpty
    }

    @MainActor
    private static func canTrashRejectsVolumeAndRollup() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        guard let root = state.currentNode else { return false }
        let other = FileNode.makeRollup(named: "other", parent: root.url, nodes: root.children)
        return !state.canTrash(root) && !state.canTrash(other)
    }

    @MainActor
    private static func beginTrashSkipsProtected() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        let system = file("System", "/System", 22_000_000_000, .folder)
        state.beginTrash(of: system)
        return state.trashPreview.isEmpty
    }

    @MainActor
    private static func labTrashPreviewCancels() -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(
            "hestia-ui-trash-\(UUID().uuidString)",
            isDirectory: true
        )
        let fileURL = dir.appendingPathComponent("keep-me.txt")
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try Data("keep".utf8).write(to: fileURL)
        } catch {
            return false
        }
        let node = file("keep-me.txt", fileURL.path, 4, .file)
        let state = AppState()
        state.installTestTree(file("disk", "/", 4, .volume, [node]))
        guard let live = state.node(at: fileURL) else { return false }
        state.beginTrash(of: live)
        let opened = state.trashPreview.map(\.url) == [fileURL]
        state.cancelTrash()
        let stillThere = fm.fileExists(atPath: fileURL.path)
        return opened && state.trashPreview.isEmpty && stillThere
    }

    @MainActor
    private static func openJobCancelsSheets() -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(
            "hestia-ui-job-\(UUID().uuidString)",
            isDirectory: true
        )
        let fileURL = dir.appendingPathComponent("keep-me.txt")
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try Data("keep".utf8).write(to: fileURL)
        } catch {
            return false
        }
        let node = file("keep-me.txt", fileURL.path, 4, .file)
        let state = AppState()
        state.installTestTree(file("disk", "/", 4, .volume, [node]))
        guard let live = state.node(at: fileURL) else { return false }
        state.beginSelecting()
        state.toggleSelection(of: live)
        state.beginTrash(of: live)
        state.beginCommand(.dockerPrune(volumes: false))
        state.openJob(.homebrew)
        return state.job == .homebrew
            && state.trashPreview.isEmpty
            && state.commandPreview == nil
            && !state.isSelecting
    }

    @MainActor
    private static func everyJobOpens() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        let jobs: [JobSection] = [
            .storage, .applications, .leftovers, .largeFiles, .developer, .homebrew, .plugins,
        ]
        for job in jobs {
            state.job = job
            if state.job != job { return false }
        }
        return jobs.allSatisfy(\.isBuilt)
    }

    @MainActor
    private static func leftoversTrashWhy() -> Bool {
        jobTrashWhy(
            .leftovers,
            urlName: "com.gone.app",
            expected: "Name equals bundle ID · app not installed"
        )
    }

    @MainActor
    private static func largeFilesTrashWhy() -> Bool {
        jobTrashWhy(.largeFiles, urlName: "clip.mov", expected: "100 MB or larger")
    }

    @MainActor
    private static func developerJunkTrashWhy() -> Bool {
        jobTrashWhy(.developer, urlName: "node_modules", expected: "named developer folder")
    }

    @MainActor
    private static func pluginsTrashWhy() -> Bool {
        jobTrashWhy(
            .plugins,
            urlName: "app.hestia.labagent.plist",
            expected: "Plugin, login item, or system extension"
        )
    }

    @MainActor
    private static func jobTrashWhy(_ job: JobSection, urlName: String, expected: String) -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(
            "hestia-ui-why-\(UUID().uuidString)",
            isDirectory: true
        )
        let fileURL = dir.appendingPathComponent(urlName)
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try Data("x".utf8).write(to: fileURL)
        } catch {
            return false
        }
        let node = file(urlName, fileURL.path, 4, .file)
        let state = AppState()
        state.installTestTree(file("disk", "/", 4, .volume, [node]))
        state.job = job
        guard let live = state.node(at: fileURL) else { return false }
        state.beginTrash(of: live)
        let why = state.trashPreview.first?.why
        state.cancelTrash()
        return why == expected
    }

    @MainActor
    private static func commandSheetIsNotTrash() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        state.job = .homebrew
        state.beginCommand(.brewUninstall(name: "node", zap: true))
        let preview = state.commandPreview
        state.cancelCommand()
        return preview?.display == "brew uninstall --zap node"
            && preview?.warning.contains("not Trash") == true
            && state.commandPreview == nil
            && state.trashPreview.isEmpty
    }

    @MainActor
    private static func commandSecondConfirmDoesNotRun() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        state.beginCommand(.dockerPrune(volumes: false))
        state.replaceCommandReclaimItems(DockerPruneCatalog.sampleItems(volumes: false))
        state.requestCommandRun()
        return state.commandAwaitingSecondConfirm
            && state.commandPreview != nil
            && !state.commandBusy
    }

    @MainActor
    private static func commandExtraBlocksFirstConfirm() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        state.beginCommand(.dockerPrune(volumes: true))
        state.requestCommandRun()
        return !state.commandAwaitingSecondConfirm
            && state.commandPreview != nil
            && !state.commandBusy
            && state.commandPreview?.needsExtraAcknowledgement == true
    }

    @MainActor
    private static func commandExtraThenSecondConfirm() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        state.beginCommand(.brewUninstall(name: "node", zap: true))
        state.commandAcknowledgedExtra = true
        state.requestCommandRun()
        return state.commandAwaitingSecondConfirm
            && state.commandPreview != nil
            && !state.commandBusy
            && state.commandPreview?.display == "brew uninstall --zap node"
    }

    @MainActor
    private static func commandRunRequiresSecondConfirm() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        state.beginCommand(.dockerPrune(volumes: false))
        state.replaceCommandReclaimItems(DockerPruneCatalog.sampleItems(volumes: false))
        state.confirmCommandRun()
        return state.commandPreview != nil
            && !state.commandBusy
            && !state.commandAwaitingSecondConfirm
    }

    @MainActor
    private static func dockerEmptySelectionBlocksConfirm() -> Bool {
        let state = AppState()
        state.installTestTree(fixture())
        state.beginCommand(.dockerPrune(volumes: false))
        state.replaceCommandReclaimItems(DockerPruneCatalog.sampleItems(volumes: false))
        state.commandIncludedIDs = []
        state.requestCommandRun()
        return !state.commandAwaitingSecondConfirm
            && state.commandPreview != nil
            && !state.commandBusy
    }

    @MainActor
    private static func dockerUncheckDropsRemoval() -> Bool {
        let keep = DockerPruneCatalog.sampleItems(volumes: false)[0]
        let drop = DockerReclaimItem(
            kind: .image,
            dockerID: "imgdeadbeef",
            title: "<none>:<none>",
            detail: "12 kB"
        )
        let state = AppState()
        state.installTestTree(fixture())
        state.beginCommand(.dockerPrune(volumes: false))
        state.replaceCommandReclaimItems([keep, drop])
        state.commandIncludedIDs.remove(drop.id)
        let commands = DockerPruneCatalog.removalCommands(for: state.includedReclaimItems)
        return state.includedReclaimItems == [keep]
            && commands == [.dockerReclaim(kind: .container, identifiers: [keep.dockerID])]
    }

    private static func fdaGateDecision() -> Bool {
        FullDiskAccess.shouldShowFirstRunGate(granted: true, setupFinished: false) == false
            && FullDiskAccess.shouldShowFirstRunGate(granted: false, setupFinished: true) == false
            && FullDiskAccess.shouldShowFirstRunGate(granted: false, setupFinished: false)
    }

    @MainActor
    private static func fdaOpenSettingsKeepsGate() -> Bool {
        let key = "hestia.finishedFullDiskAccessSetup"
        let previous = UserDefaults.standard.object(forKey: key)
        defer {
            if let previous {
                UserDefaults.standard.set(previous, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        let state = AppState()
        state.hasFullDiskAccess = false
        state.dismissedFDAGate = false
        state.openedFDASettings = false
        let finishedBefore = FullDiskAccess.didFinishSetup
        state.noteOpenedSystemSettings()
        return state.isShowingFullDiskAccessGate
            && state.openedFDASettings
            && state.scanPhase == .idle
            && FullDiskAccess.didFinishSetup == finishedBefore
    }

    @MainActor
    private static func leftoverLabLiveTrash() -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(
            "hestia-leftover-live-\(UUID().uuidString)",
            isDirectory: true
        )
        let fileURL = dir.appendingPathComponent("app.hestia.livetest")
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try Data("lab leftover".utf8).write(to: fileURL)
        } catch {
            return false
        }
        let node = file("app.hestia.livetest", fileURL.path, 12, .folder)
        let state = AppState()
        state.installTestTree(file("disk", "/", 12, .volume, [node]))
        guard let live = state.node(at: fileURL) else { return false }
        state.job = .leftovers
        state.beginTrash(of: live)
        let why = state.trashPreview.first?.why
        guard why == "Name equals bundle ID · app not installed" else { return false }
        state.confirmTrash(urls: [fileURL])
        let deadline = Date().addingTimeInterval(4)
        while state.trashBusy, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        return !state.trashBusy
            && state.trashPreview.isEmpty
            && state.trashError == nil
            && !fm.fileExists(atPath: fileURL.path)
    }

    private static func loadingBannerNotWhenEmpty() -> Bool {
        !JobListStatus.showsLoadingBanner(isListing: true, isEmpty: true)
            && !JobListStatus.showsLoadingBanner(isListing: false, isEmpty: true)
            && !JobListStatus.showsLoadingBanner(isListing: false, isEmpty: false)
    }

    private static func loadingBannerWhenRowsExist() -> Bool {
        JobListStatus.showsLoadingBanner(isListing: true, isEmpty: false)
    }

    private static func emptyListLoadingCopyOnce() -> Bool {
        JobListStatus.emptyText(
            query: "",
            isListing: true,
            loading: "Reading leftovers…",
            noMatch: "No leftovers match.",
            idle: "idle"
        ) == "Reading leftovers…"
            && JobListStatus.emptyText(
                query: "",
                isListing: false,
                loading: "Reading leftovers…",
                noMatch: "No leftovers match.",
                idle: "idle"
            ) == "idle"
            && JobListStatus.emptyText(
                query: "gone",
                isListing: true,
                loading: "Reading leftovers…",
                noMatch: "No leftovers match.",
                idle: "idle"
            ) == "No leftovers match."
    }

    @MainActor
    private static func skippedChecklistCollapsesMail() -> Bool {
        let mail = URL(fileURLWithPath: "/Users/pratham/Library/Mail")
        let nested = URL(fileURLWithPath: "/Users/pratham/Library/Mail/V10")
        let messages = URL(fileURLWithPath: "/Users/pratham/Library/Messages")
        let other = URL(fileURLWithPath: "/Volumes/Other/Cache")
        let state = AppState()
        state.installTestTree(fixture())
        state.hasFullDiskAccess = false
        state.skipped = [
            SkippedPath(url: nested, reason: "unreadable"),
            SkippedPath(url: messages, reason: "unreadable"),
            SkippedPath(url: mail, reason: "unreadable"),
            SkippedPath(url: other, reason: "other volume"),
        ]
        let rows = state.skippedChecklist
        return rows.map(\.title) == ["Mail", "Messages", "Cache"]
            && SkippedPath.summaryLine(state.skipped) == "3 folders could not be read."
            && state.isScanPartial
    }

    @MainActor
    private static func skippedChecklistRenders() -> Bool {
        let mail = URL(fileURLWithPath: "/Users/pratham/Library/Mail")
        let messages = URL(fileURLWithPath: "/Users/pratham/Library/Messages")
        let items = SkippedPath.checklist([
            SkippedPath(url: mail, reason: "full disk access"),
            SkippedPath(url: messages, reason: "full disk access"),
        ])
        let listOK = dumpRendered(
            SkippedFolderListView(items: items, dark: false)
                .frame(width: 480, height: 180)
                .padding(12)
                .background(Hearth.plaster),
            name: "skipped-folder-checklist.png",
            minBytes: 4_000
        )
        let state = AppState()
        state.installTestTree(fixture())
        state.hasFullDiskAccess = false
        state.skipped = [
            SkippedPath(url: mail, reason: "full disk access"),
            SkippedPath(url: messages, reason: "full disk access"),
        ]
        let mapOK = dumpRendered(
            StorageMapPane()
                .environment(state)
                .frame(width: 820, height: 560),
            name: "skipped-folder-storage-map.png",
            minBytes: 8_000
        )
        return listOK
            && mapOK
            && items.map(\.title) == ["Mail", "Messages"]
            && items.allSatisfy { $0.displayReason == "Needs Full Disk Access" }
            && state.skippedChecklist.count == 2
            && state.isScanPartial
            && state.skippedListExpanded == false
    }

    @MainActor
    private static func skippedBannerStartsCollapsed() -> Bool {
        let support = URL(fileURLWithPath: "/Users/pratham/Library/Application Support")
        let state = AppState()
        state.installTestTree(fixture())
        state.hasFullDiskAccess = true
        state.scanPhase = .complete
        state.skippedListExpanded = false
        state.skipped = [
            SkippedPath(url: support.appendingPathComponent("LoginItems"), reason: "permission"),
            SkippedPath(url: URL(fileURLWithPath: "/Users/pratham/Library/LoginItems"), reason: "permission"),
            SkippedPath(url: support.appendingPathComponent("QuickLook"), reason: "permission"),
            SkippedPath(url: support.appendingPathComponent("SystemExtensions"), reason: "sip"),
        ]
        let dumped = dumpRendered(
            StorageMapPane()
                .environment(state)
                .frame(width: 820, height: 560),
            name: "skipped-folder-collapsed.png",
            minBytes: 8_000
        )
        return dumped
            && state.skippedListExpanded == false
            && SkippedPath.summaryLine(state.skipped) == "4 folders could not be read."
    }

    @MainActor
    private static func skippedBannerExpands() -> Bool {
        let support = URL(fileURLWithPath: "/Users/pratham/Library/Application Support")
        let userLogin = URL(fileURLWithPath: "/Users/pratham/Library/LoginItems")
        let home = URL(fileURLWithPath: "/Users/pratham")
        let state = AppState()
        state.installTestTree(fixture())
        state.hasFullDiskAccess = true
        state.scanPhase = .complete
        state.skipped = [
            SkippedPath(url: support.appendingPathComponent("LoginItems"), reason: "permission"),
            SkippedPath(url: userLogin, reason: "permission"),
            SkippedPath(url: support.appendingPathComponent("QuickLook"), reason: "permission"),
            SkippedPath(url: support.appendingPathComponent("SystemExtensions"), reason: "sip"),
        ]
        state.skippedListExpanded = true
        let dumped = dumpRendered(
            StorageMapPane()
                .environment(state)
                .frame(width: 820, height: 560),
            name: "skipped-folder-expanded.png",
            minBytes: 8_000
        )
        let rows = state.skippedChecklist
        return dumped
            && state.skippedListExpanded
            && rows.count == 4
            && rows.contains {
                $0.title == "LoginItems"
                    && $0.displayLocation(home: home) == "~/Library/Application Support"
            }
            && rows.contains {
                $0.title == "LoginItems" && $0.displayLocation(home: home) == "~/Library"
            }
            && rows.contains { $0.title == "QuickLook" && $0.displayReason == "Permission denied" }
            && rows.contains {
                $0.title == "SystemExtensions" && $0.displayReason == "Protected by SIP"
            }
    }

    private static func skippedUnreadableLabWalk() -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(
            "hestia-skip-live-\(UUID().uuidString)",
            isDirectory: true
        )
        let locked = dir.appendingPathComponent("lab-unreadable", isDirectory: true)
        do {
            try fm.createDirectory(at: locked, withIntermediateDirectories: true)
            try Data("secret".utf8).write(to: locked.appendingPathComponent("note.txt"))
            try fm.setAttributes([.posixPermissions: 0o000], ofItemAtPath: locked.path)
        } catch {
            return false
        }
        defer {
            try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path)
        }
        let listing = DirectoryWalk.listImmediate(url: locked)
        let rows = SkippedPath.checklist(listing.skipped)
        return rows.count == 1
            && rows[0].title == "lab-unreadable"
            && rows[0].displayReason == "Permission denied"
    }

    @MainActor
    private static func refreshUnreadableFillsChecklist() -> Bool {
        let fm = FileManager.default
        let locked = fm.temporaryDirectory.appendingPathComponent(
            "hestia-skip-refresh-\(UUID().uuidString)",
            isDirectory: true
        )
        do {
            try fm.createDirectory(at: locked, withIntermediateDirectories: true)
            try Data("secret".utf8).write(to: locked.appendingPathComponent("note.txt"))
            try fm.setAttributes([.posixPermissions: 0o000], ofItemAtPath: locked.path)
        } catch {
            return false
        }
        defer {
            try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path)
        }
        let node = file("lab-unreadable", locked.path, 12, .folder)
        let state = AppState()
        state.installTestTree(file("disk", "/", 12, .volume, [node]))
        state.currentURL = locked
        state.refreshCurrentFolder()
        let deadline = Date().addingTimeInterval(4)
        while state.skippedChecklist.isEmpty, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        return state.skippedChecklist.contains { $0.title == locked.lastPathComponent }
            && state.skippedChecklist.contains {
                $0.displayReason == "Permission denied"
            }
    }

    @MainActor
    private static func listingDropsStaleSkip() -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(
            "hestia-skip-drop-\(UUID().uuidString)",
            isDirectory: true
        )
        let child = dir.appendingPathComponent("readable-child", isDirectory: true)
        do {
            try fm.createDirectory(at: child, withIntermediateDirectories: true)
            try Data("ok".utf8).write(to: child.appendingPathComponent("note.txt"))
        } catch {
            return false
        }
        let childNode = file("readable-child", child.path, 2, .folder)
        let parentNode = file(dir.lastPathComponent, dir.path, 2, .folder, [childNode])
        let state = AppState()
        state.installTestTree(file("disk", "/", 2, .volume, [parentNode]))
        state.currentURL = dir
        state.skipped = [SkippedPath(url: child, reason: "full disk access")]
        state.refreshCurrentFolder()
        let deadline = Date().addingTimeInterval(4)
        while state.skipped.contains(where: { $0.url == child }), Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        return !state.skipped.contains(where: { $0.url == child })
    }

    private static func enterDoesNotRemeasure() -> Bool {
        FolderReveal.remeasureBeforeShowingListing == false
            && FolderReveal.relistParentWhenChildChanges == false
            && FolderReveal.prefetchLimit == 4
    }

    @MainActor
    private static func ownershipMapPaintsOwner() -> Bool {
        let home = URL(fileURLWithPath: "/Users/pratham", isDirectory: true)
        let slackURL = home.appendingPathComponent("Library/Application Support/Slack", isDirectory: true)
        let cachesURL = home.appendingPathComponent("Library/Caches", isDirectory: true)
        let slackApp = InstalledApp(
            url: URL(fileURLWithPath: "/Applications/Slack.app"),
            name: "Slack",
            version: "1.0",
            bundleIdentifier: "com.slack.Slack",
            size: 80_000_000,
            location: .computer
        )
        let index = OwnershipIndex.make(apps: [slackApp], home: home)
        let root = file("Library", home.appendingPathComponent("Library").path, 10_000_000_000, .folder, [
            file("Slack", slackURL.path, 8_000_000_000, .folder),
            file("Caches", cachesURL.path, 2_000_000_000, .folder),
        ])
        let view = makeView(root: root)
        view.ownerOf = { index.owner(of: $0) }
        view.relayout()
        dump(view, name: "map-ownership-slack.png")
        return index.owner(of: slackURL)?.appName == "Slack"
            && index.owner(of: cachesURL) == nil
            && view.tiles.contains { $0.node.name == "Slack" }
    }

    @MainActor
    private static func ownershipIndexIsReused() -> Bool {
        let state = AppState()
        state.installTestTree(appsFixture())
        let pages = URL(fileURLWithPath: "/Applications/Pages.app")
        guard state.owner(of: pages) != nil else { return false }
        let start = Date()
        var hits = 0
        for _ in 0..<200 {
            if state.owner(of: pages) != nil { hits += 1 }
        }
        return hits == 200 && Date().timeIntervalSince(start) < 0.25
    }

    @MainActor
    private static func storageJobKeepsOwners() -> Bool {
        let state = AppState()
        state.installTestTree(appsFixture())
        state.openJob(.largeFiles)
        state.openJob(.storage)
        let pages = URL(fileURLWithPath: "/Applications/Pages.app")
        return state.job == .storage && state.owner(of: pages) != nil
    }

    @MainActor
    private static func ownershipLegendRenders() -> Bool {
        let owner = FolderOwner(bundleID: "com.slack.Slack", appName: "Slack", pigment: 0)
        return dumpRendered(
            MapLegendView(dark: false, owners: [owner])
                .frame(width: 640, height: 36)
                .padding(12)
                .background(Hearth.plaster),
            name: "map-ownership-legend.png",
            minBytes: 2_000
        )
    }

    private static func dumpView(_ view: NSView, name: String) {
        view.layoutSubtreeIfNeeded()
        view.display()
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        let url = URL(fileURLWithPath: dumpDirectory).appendingPathComponent(name)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }

    @MainActor
    private static func dumpRendered<V: View>(_ view: V, name: String, minBytes: Int) -> Bool {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:])
        else {
            return false
        }
        let url = URL(fileURLWithPath: dumpDirectory).appendingPathComponent(name)
        try? png.write(to: url)
        return png.count >= minBytes
    }

    private static func appsFixture() -> FileNode {
        let pages = file("Pages.app", "/Applications/Pages.app", 2_000_000_000, .file)
        let hestia = file("Hestia.app", "/Applications/Hestia.app", 40_000_000, .file)
        let applications = file(
            "Applications",
            "/Applications",
            2_040_000_000,
            .folder,
            [pages, hestia]
        )
        let safari = file("Safari.app", "/System/Applications/Safari.app", 180_000_000, .file)
        let systemApps = file("Applications", "/System/Applications", 180_000_000, .folder, [safari])
        let system = file("System", "/System", 22_000_000_000, .folder, [systemApps])
        return file("Macintosh HD", "/", 412_000_000_000, .volume, [applications, system])
    }

    /// Apps under /System/Applications stay undeletable. The Trash sheet stays closed.
    @MainActor
    private static func systemAppStaysUndeletable() -> Bool {
        let systemURL = URL(fileURLWithPath: "/System/Applications/Calculator.app")
        guard FileManager.default.fileExists(atPath: systemURL.path) else { return false }
        let calculator = file("Calculator.app", systemURL.path, 8_000_000, .file)
        let systemApps = file(
            "Applications",
            "/System/Applications",
            8_000_000,
            .folder,
            [calculator]
        )
        let system = file("System", "/System", 22_000_000_000, .folder, [systemApps])
        let state = AppState()
        state.installTestTree(file("Macintosh HD", "/", 22_000_000_000, .volume, [system]))
        state.openJob(.applications)
        guard let live = state.node(at: systemURL) else { return false }
        let allowed = state.canTrash(live)
        state.beginTrash(of: live)
        return !allowed && state.trashPreview.isEmpty
    }

    /// Preview lists the lab app and its strict leftovers. Display names stay out.
    @MainActor
    private static func appTrashPreviewListsLeftovers() -> Bool {
        guard let fixture = makeUninstallLab() else { return false }
        defer { fixture.remove() }
        let state = AppState()
        state.installTestTree(file("disk", "/", fixture.appSize, .volume, [fixture.appNode]))
        state.openJob(.applications)
        guard let live = state.node(at: fixture.app) else { return false }
        state.beginTrash(of: live)
        let urls = state.trashPreview.map(\.url)
        let names = Set(state.trashPreview.map(\.name))
        let leftoverWhy = state.trashPreview.contains {
            $0.why == "Name equals bundle ID \(fixture.bundleID) · leftover of this app"
        }
        let insideLab = urls.allSatisfy { fixture.isInsideLab($0) }
        state.cancelTrash()
        return names.contains(fixture.app.lastPathComponent)
            && names.contains(fixture.bundleID)
            && names.contains("\(fixture.bundleID).plist")
            && !names.contains(fixture.named.lastPathComponent)
            && !names.contains(fixture.keep.lastPathComponent)
            && leftoverWhy
            && insideLab
            && FileManager.default.fileExists(atPath: fixture.app.path)
    }

    @MainActor
    private static func appTrashPreviewCancelLeavesFiles() -> Bool {
        guard let fixture = makeUninstallLab() else { return false }
        defer { fixture.remove() }
        let state = AppState()
        state.installTestTree(file("disk", "/", fixture.appSize, .volume, [fixture.appNode]))
        guard let live = state.node(at: fixture.app) else { return false }
        state.beginTrash(of: live)
        let opened = !state.trashPreview.isEmpty
        state.cancelTrash()
        return opened
            && state.trashPreview.isEmpty
            && FileManager.default.fileExists(atPath: fixture.app.path)
            && FileManager.default.fileExists(atPath: fixture.support.path)
            && FileManager.default.fileExists(atPath: fixture.prefs.path)
            && FileManager.default.fileExists(atPath: fixture.keep.path)
    }

    /// Confirm moves only the checked rows. An unchecked leftover stays on disk.
    @MainActor
    private static func appTrashUncheckedLeftoverStays() -> Bool {
        guard let fixture = makeUninstallLab() else { return false }
        defer { fixture.remove() }
        let state = AppState()
        state.installTestTree(file("disk", "/", fixture.appSize, .volume, [fixture.appNode]))
        guard let live = state.node(at: fixture.app) else { return false }
        state.beginTrash(of: live)
        let preview = state.trashPreview
        guard preview.contains(where: {
            ApplicationCatalog.normalizedPath($0.url)
                == ApplicationCatalog.normalizedPath(fixture.app)
        }) else { return false }
        guard let supportItem = preview.first(where: {
            ApplicationCatalog.normalizedPath($0.url)
                == ApplicationCatalog.normalizedPath(fixture.support)
        }) else { return false }
        guard let appItem = preview.first(where: {
            ApplicationCatalog.normalizedPath($0.url)
                == ApplicationCatalog.normalizedPath(fixture.app)
        }) else { return false }
        guard preview.allSatisfy({ fixture.isInsideLab($0.url) }) else { return false }
        // Leave the Preferences leftover unchecked.
        state.confirmTrash(urls: [appItem.url, supportItem.url])
        let deadline = Date().addingTimeInterval(4)
        while state.trashBusy, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        return !state.trashBusy
            && state.trashPreview.isEmpty
            && state.trashError == nil
            && !FileManager.default.fileExists(atPath: fixture.app.path)
            && !FileManager.default.fileExists(atPath: fixture.support.path)
            && FileManager.default.fileExists(atPath: fixture.prefs.path)
            && FileManager.default.fileExists(atPath: fixture.keep.path)
            && FileManager.default.fileExists(atPath: fixture.named.path)
    }

    /// Throwaway app and leftovers under ~/prods/hestia-trash-lab. Never real Library.
    /// Leftover search roots are `lab/Library/...`, so files sit on those paths.
    private struct UninstallLab {
        var app: URL
        var support: URL
        var prefs: URL
        var named: URL
        var keep: URL
        var bundleID: String
        var appSize: Int64
        var appNode: FileNode

        func isInsideLab(_ url: URL) -> Bool {
            let path = ApplicationCatalog.normalizedPath(url)
            let lab = ApplicationCatalog.normalizedPath(HestiaURLs.trashLab)
            return path == lab || path.hasPrefix(lab + "/")
        }

        /// Moves leftover lab files to Trash through the one deletion path.
        func remove() {
            let urls = [app, support, prefs, named, keep].filter {
                FileManager.default.fileExists(atPath: $0.path)
            }
            guard !urls.isEmpty else { return }
            _ = try? DeletionService.trash(urls)
        }
    }

    private static func makeUninstallLab() -> UninstallLab? {
        let fm = FileManager.default
        let token = UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(8)
        let id = "app.hestia.uninstall\(token)"
        let lab = HestiaURLs.trashLab
        let app = lab.appendingPathComponent("LabStay-\(token).app", isDirectory: true)
        let contents = app.appendingPathComponent("Contents", isDirectory: true)
        let support = lab.appendingPathComponent(
            "Library/Application Support/\(id)",
            isDirectory: true
        )
        let prefs = lab.appendingPathComponent("Library/Preferences/\(id).plist")
        let named = lab.appendingPathComponent(
            "Library/Application Support/LabStay-\(token)",
            isDirectory: true
        )
        let keep = lab.appendingPathComponent("keep-uninstall-\(token).txt")
        do {
            try fm.createDirectory(at: contents, withIntermediateDirectories: true)
            try fm.createDirectory(at: support, withIntermediateDirectories: true)
            try fm.createDirectory(at: named, withIntermediateDirectories: true)
            try fm.createDirectory(
                at: prefs.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let plist = """
            <?xml version="1.0" encoding="UTF-8"?>
            <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
            <plist version="1.0">
            <dict>
              <key>CFBundleIdentifier</key>
              <string>\(id)</string>
              <key>CFBundleName</key>
              <string>LabStay</string>
            </dict>
            </plist>
            """
            try Data(plist.utf8).write(to: contents.appendingPathComponent("Info.plist"))
            try Data("notes".utf8).write(to: support.appendingPathComponent("notes.txt"))
            try Data("plist".utf8).write(to: prefs)
            try Data("keep".utf8).write(to: keep)
        } catch {
            let leftover = [app, support, prefs, named, keep].filter {
                fm.fileExists(atPath: $0.path)
            }
            _ = try? DeletionService.trash(leftover)
            fputs("makeUninstallLab error: \(error)\n", stderr)
            return nil
        }
        let node = file(app.lastPathComponent, app.path, 4_096, .file)
        return UninstallLab(
            app: app,
            support: support,
            prefs: prefs,
            named: named,
            keep: keep,
            bundleID: id,
            appSize: 4_096,
            appNode: node
        )
    }
}
