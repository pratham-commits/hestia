// Command-line checks for leftover, large-file, developer-junk, Homebrew,
// and plugin catalogs. Run with scripts/test-jobs.sh.

internal import Foundation

@main
enum JobCatalogTests {
    static let home = URL(fileURLWithPath: "/Users/test-home", isDirectory: true)

    static func main() {
        var failed = 0
        failed += check("bundle ID folder is a leftover", leftoverBundleIDFolder())
        failed += check("plist suffix is a leftover", leftoverPlist())
        failed += check("display-name folder is not a leftover", leftoverSkipsDisplayName())
        failed += check("installed bundle ID is not a leftover", leftoverSkipsInstalled())
        failed += check("Apple bundle ID is not a leftover", leftoverSkipsApple())
        failed += check("Apple group container is not a leftover", leftoverSkipsAppleGroup())
        failed += check("Apple team-prefixed container is not a leftover", leftoverSkipsAppleTeam())
        failed += check("groups.com.apple is not a leftover", leftoverSkipsGroupsApple())
        failed += check("group prefix of an installed app is not a leftover", leftoverSkipsInstalledGroup())
        failed += check("group prefix of a gone app is a leftover", leftoverGoneGroup())
        failed += check("Preferences.app is not a bundle ID", leftoverSkipsPreferencesApp())
        failed += check("notion.id looks like a bundle ID", leftoverAllowsNotionID())
        failed += check("com.foo.app looks like a bundle ID", leftoverAllowsThreePartApp())
        failed += check("ByHost UUID is a known path", leftoverByHost())
        failed += check("team-prefixed container is a known path", leftoverTeamPrefix())
        failed += check("LaunchAgent Label is a leftover", leftoverLaunchAgent())
        failed += check("leftover why-line names the bundle ID", leftoverWhy())
        failed += check("lab leftover folder is a search root", leftoverLabRoot())
        failed += check("leftover skips /Library/LaunchDaemons", leftoverSkipsSystemLaunchDaemons())
        failed += check("leftover skips /Library/PrivilegedHelperTools", leftoverSkipsSystemPrivilegedHelpers())
        failed += check("leftover still has lab LaunchDaemons", leftoverLabHasLaunchDaemons())
        failed += check("large files keep 100 MB and drop smaller", largeFilesFloor())
        failed += check("large files skip Documents", largeFilesSkipDocuments())
        failed += check("developer junk matches node_modules", developerJunkNamed())
        failed += check("developer junk skips a source folder", developerJunkSkipsSource())
        failed += check("brew list parses tokens", brewTokens())
        failed += check("brew rejects a shell-y name", brewRejectsUnsafe())
        failed += check("plugin LaunchAgent uses Label", pluginLaunchAgent())
        failed += check("plugin skips Apple IDs", pluginSkipsApple())
        failed += check("leftover matching filters by id and path", leftoverMatching())
        failed += check("leftover filter matches skipped letters and typos", leftoverMatchingFuzzy())
        failed += check("leftover filter does not rank-spam", leftoverMatchingSpam())
        failed += check("leftover discovery stays exact under a fuzzy query", leftoverDiscoveryStaysExact())
        failed += check("leftover empty query returns all", leftoverEmptyQuery())
        failed += check("leftover skips a rollup", leftoverSkipsRollup())
        failed += check("leftover skips a protected path", leftoverSkipsProtected())
        failed += check("leftover skips Mail", leftoverSkipsMail())
        failed += check("leftover savedState suffix", leftoverSavedState())
        failed += check("leftover log suffix", leftoverLog())
        failed += check("leftover groups largest first", leftoverGroupsBySize())
        failed += check("leftover groups many unique IDs", leftoverScaleManyIDs())
        failed += check("leftover one ID many hits", leftoverManyHitsOneID())
        failed += check("leftover lists every child of a search root", leftoverUncapsRoots())
        failed += check("leftover rejects empty bundle parts", leftoverRejectsEmptyParts())
        failed += check("leftover rejects numeric IDs", leftoverRejectsNumericID())
        failed += check("leftover rejects file.png", leftoverRejectsPNG())
        failed += check("leftover ByHost without UUID is not a hit", leftoverByHostNeedsUUID())
        failed += check("leftover installed suffix is not a leftover", leftoverInstalledSuffix())
        failed += check("leftover ByHost why-line names the ID", leftoverWhyByHost())
        failed += check("leftover team-prefix why-line names the ID", leftoverWhyTeam())
        failed += check("leftover LaunchAgent Label why-line names the ID", leftoverWhyLaunchAgent())
        failed += check("com.foo.json is not a bundle ID", leftoverRejectsJSON())
        failed += check("foo.helper is not a two-part bundle ID", leftoverRejectsTwoPartHelper())
        failed += check("hidden leftover names are skipped", leftoverSkipsHidden())
        failed += check("homebrew service labels are not leftovers", leftoverSkipsHomebrew())
        failed += check("installed vendor helper is not a leftover", leftoverSkipsInstalledCompanion())
        failed += check("gone helper is still a leftover", leftoverAllowsGoneHelper())
        failed += check("leftover matching finds a ByHost why-line", leftoverMatchingWhy())
        failed += check("filter matches skipped letters", querySkippedLetters())
        failed += check("filter matches a transposition", queryTypo())
        failed += check("filter rejects loose subsequences", queryRejectsSpam())
        failed += check("two-letter filter stays contains-only", queryShortNeedleContainsOnly())
        failed += check("hyphen-edged bundle parts are rejected", leftoverRejectsHyphenEdge())
        failed += check("large files include the 100 MB floor", largeFilesExactFloor())
        failed += check("large files drop just under the floor", largeFilesJustUnderFloor())
        failed += check("large files skip Library", largeFilesSkipLibrary())
        failed += check("large files skip Desktop Movies Music", largeFilesSkipProtectedFolders())
        failed += check("large files skip node_modules", largeFilesSkipJunkFolder())
        failed += check("large files skip a .app bundle", largeFilesSkipAppBundle())
        failed += check("large files matching filters by name", largeFilesMatching())
        failed += check("large files filter matches skipped letters", largeFilesMatchingFuzzy())
        failed += check("large files cap at 200", largeFilesScaleCap())
        failed += check("large files merge duplicate paths", largeFilesMergeDuplicates())
        failed += check("large files skip a rollup", largeFilesSkipRollup())
        failed += check("large files uncap lab children", largeFilesUncapLab())
        failed += check("developer junk matches every curated name", developerJunkAllNames())
        failed += check("developer junk known pip path", developerJunkKnownPath())
        failed += check("developer junk grouping order", developerJunkGrouped())
        failed += check("developer junk matching", developerJunkMatching())
        failed += check("developer junk filter matches skipped letters", developerJunkMatchingFuzzy())
        failed += check("developer junk skips protected", developerJunkSkipsProtected())
        failed += check("developer junk skips rollup", developerJunkSkipsRollup())
        failed += check("developer junk title includes parent", developerJunkTitle())
        failed += check("developer junk scale many folders", developerJunkScale())
        failed += check("developer junk lists hidden lab children", developerJunkListsHidden())
        failed += check("developer junk folder size walks contents", developerJunkFolderSizeWalksContents())
        failed += check("developer junk merge keeps the larger size", developerJunkKeepsLargerSize())
        failed += check("developer junk group is size descending", developerJunkGroupSortedBySize())
        failed += check("leftover matching keeps size order", leftoverMatchingKeepsSizeOrder())
        failed += check("brew empty list", brewEmpty())
        failed += check("brew matching is case insensitive", brewMatching())
        failed += check("brew filter matches skipped letters", brewMatchingFuzzy())
        failed += check("brew grouped formulae then casks", brewGrouped())
        failed += check("brew ranks by size within a kind", brewSizeRank())
        failed += check("brew drops empty and flag tokens", brewDropsBadTokens())
        failed += check("brew allows scoped package names", brewAllowsScopedName())
        failed += check("brew tokens skip blank lines", brewTokensSkipBlanks())
        failed += check("brew install URL cellar vs caskroom", brewInstallURL())
        failed += check("brew load reports missing tool", brewMissingTool())
        failed += check("brew load uses injected run", brewLoadInjected())
        failed += check("plugin Quick Look uses bundle ID", pluginQuickLook())
        failed += check("plugin filename fallback", pluginFilenameFallback())
        failed += check("plugin skips a nameless file", pluginSkipsNameless())
        failed += check("plugin matching", pluginMatching())
        failed += check("plugin filter matches a typo", pluginMatchingFuzzy())
        failed += check("plugin grouped kinds", pluginGrouped())
        failed += check("plugin marks installed apps", pluginInstalledFlag())
        failed += check("plugin lab LaunchAgents is a search root", pluginLabRoot())
        failed += check("plugin scale many agents", pluginScale())
        failed += check("plugin skips a rollup", pluginSkipsRollup())
        failed += check("plugin login item uses bundle ID", pluginLoginItem())
        failed += check("plugin system extension uses bundle ID", pluginSystemExtension())
        failed += check("plugin login item why-line", pluginLoginItemWhy())
        failed += check("plugin skips a nameless login item", pluginSkipsNamelessLoginItem())
        failed += check("plugin lab LoginItems is a search root", pluginLabLoginRoot())
        failed += check("plugin lab SystemExtensions is a search root", pluginLabSystemExtensionRoot())
        failed += check("plugin grouped includes login items last", pluginGroupedIncludesLoginItems())
        failed += check("skipped checklist collapses children", skippedChecklistCollapsesChildren())
        failed += check("skipped checklist drops duplicate URLs", skippedChecklistDropsDuplicates())
        failed += check("skipped checklist sorts by path", skippedChecklistSortsByPath())
        failed += check("skipped checklist hides whole-disk skips when nested", skippedChecklistHidesWholeDiskWhenNested())
        failed += check("skipped checklist hides var/folders", skippedChecklistHidesVarFolders())
        failed += check("FDA skip is permission once FDA is on", skippedFDAReasonAfterGrant())
        failed += check("skipped summary names the count", skippedSummaryCount())
        failed += check("skipped other-volume reason is plain English", skippedOtherVolumeReason())
        failed += check("ownership labels a Support folder by bundle ID", ownershipBundleIDFolder())
        failed += check("ownership labels a Support folder by app name", ownershipDisplayNameFolder())
        failed += check("ownership does not guess a substring name", ownershipSkipsSubstringName())
        failed += check("ownership longest prefix wins", ownershipLongestPrefixWins())
        failed += check("ownership team-prefixed container matches", ownershipTeamPrefix())
        failed += check("ownership skips a gone app", ownershipSkipsGoneApp())
        failed += check("ownership is empty when no apps are installed", ownershipEmptyWithoutApps())
        failed += check("ownership pigment is stable", ownershipPigmentStable())
        failed += check("ownership inspect line names the app", ownershipOwnedByLine())
        failed += check("leftover cookies file is a hit", leftoverCookies())
        failed += check("leftover Internet Plug-In is a hit", leftoverInternetPlugin())
        failed += check("leftover PreferencePane is a hit", leftoverPreferencePane())
        failed += check("leftover Service is a hit", leftoverService())
        failed += check("leftover color picker is a hit", leftoverColorPicker())
        failed += check("leftover screen saver is a hit", leftoverScreenSaver())
        failed += check("leftover display-name plugin is not a hit", leftoverSkipsDisplayNamePlugin())
        failed += check("leftover cookies why-line names the ID", leftoverCookiesWhy())
        failed += check("lab cookies folder is a search root", leftoverLabCookiesRoot())
        failed += check("lab Containers folder is a search root", leftoverLabContainersRoot())
        failed += check("leftover installer pkg is a hit", leftoverInstallerPkg())
        failed += check("leftover installer receipt is a hit", leftoverInstallerReceipt())
        failed += check("leftover display-name pkg is not a hit", leftoverSkipsDisplayNamePkg())
        failed += check("leftover installed pkg is not a hit", leftoverSkipsInstalledPkg())
        failed += check("leftover installer bom is a hit", leftoverInstallerBom())
        failed += check("leftover installer pkg why-line names the ID", leftoverInstallerPkgWhy())
        failed += check("leftover installer receipt why-line names the ID", leftoverInstallerReceiptWhy())
        failed += check("lab Receipts folder is a search root", leftoverLabReceiptsRoot())
        failed += check("lab package receipts folder is a search root", leftoverLabPackageReceiptsRoot())
        failed += check("uninstall hits include an installed app leftover", uninstallHitsInstalledApp())
        failed += check("uninstall hits skip a display-name folder", uninstallHitsSkipDisplayName())
        failed += check("uninstall hits skip another app leftover", uninstallHitsSkipOtherApp())
        failed += check("uninstall hits skip Apple bundle IDs", uninstallHitsSkipApple())
        failed += check("uninstall hits include a known ByHost path", uninstallHitsByHost())
        failed += check("uninstall why-line says leftover of this app", uninstallHitsWhy())
        failed += check("leftover job still hides installed app leftovers", leftoverJobStillHidesInstalled())
        failed += check("uninstall hits skip a name that is not a bundle ID", uninstallHitsSkipNonID())
        failed += check("enter does not remeasure before listing", enterDoesNotRemeasureBeforeListing())
        failed += check("prefetch stays small", prefetchLimitIsSmall())
        failed += check("a dirty child does not relist its parent", dirtyChildDoesNotRelistParent())
        failed += check("dirty current folder still relists", dirtyCurrentFolderRelists())
        failed += check("Mail skip is Full Disk Access", skippedMailIsFullDiskAccess())
        failed += check("System path skip is SIP", skippedSystemPathIsSIP())
        failed += check("permission skip copy is plain English", skippedPermissionCopy())
        failed += check("two LoginItems show different parent paths", skippedDuplicateLoginItemsShowPaths())
        failed += check("four skipped folders name the count", skippedFourFolderSummary())
        failed += check("ownership paint lookups stay cheap", ownershipPaintLookupsStayCheap())
        if failed == 0 {
            fputs("job catalog tests passed\n", stdout)
            exit(0)
        } else {
            fputs("job catalog tests failed: \(failed)\n", stderr)
            exit(1)
        }
    }

    static func check(_ name: String, _ ok: Bool) -> Int {
        fputs((ok ? "ok  " : "FAIL  ") + name + "\n", ok ? stdout : stderr)
        return ok ? 0 : 1
    }

    static func leftoverBundleIDFolder() -> Bool {
        let support = library("Application Support")
        let node = leaf("com.gone.app", support.appendingPathComponent("com.gone.app"), 9_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [node]),
            installedIDs: [],
            home: home
        )
        return groups.map(\.bundleID) == ["com.gone.app"]
            && groups.first?.hits.first?.rule == .bundleIDEqualsName
    }

    static func leftoverPlist() -> Bool {
        let prefs = library("Preferences")
        let node = leaf(
            "com.gone.app.plist",
            prefs.appendingPathComponent("com.gone.app.plist"),
            120,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(prefs, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.hits.first?.bundleID == "com.gone.app"
    }

    static func leftoverSkipsDisplayName() -> Bool {
        let support = library("Application Support")
        let node = leaf("discord", support.appendingPathComponent("discord"), 12_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [node]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsInstalled() -> Bool {
        let support = library("Application Support")
        let node = leaf("com.still.app", support.appendingPathComponent("com.still.app"), 4_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [node]),
            installedIDs: ["com.still.app"],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsApple() -> Bool {
        let prefs = library("Preferences")
        let node = leaf(
            "com.apple.Safari.plist",
            prefs.appendingPathComponent("com.apple.Safari.plist"),
            80,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(prefs, [node]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsAppleGroup() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "group.com.apple.screencapture",
            containers.appendingPathComponent("group.com.apple.screencapture"),
            2_000,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsAppleTeam() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "74J34U3R6X.com.apple.iWork",
            containers.appendingPathComponent("74J34U3R6X.com.apple.iWork"),
            9_000,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsGroupsApple() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "groups.com.apple.podcasts",
            containers.appendingPathComponent("groups.com.apple.podcasts"),
            800,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsInstalledGroup() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "group.net.whatsapp.WhatsApp.shared",
            containers.appendingPathComponent("group.net.whatsapp.WhatsApp.shared"),
            6_000,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: ["net.whatsapp.WhatsApp"],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverGoneGroup() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "group.com.gone.app",
            containers.appendingPathComponent("group.com.gone.app"),
            3_000,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.bundleID == "com.gone.app"
    }

    static func leftoverSkipsPreferencesApp() -> Bool {
        !LeftoverCatalog.looksLikeBundleID("Preferences.app")
    }

    static func leftoverAllowsNotionID() -> Bool {
        LeftoverCatalog.looksLikeBundleID("notion.id")
    }

    static func leftoverAllowsThreePartApp() -> Bool {
        LeftoverCatalog.looksLikeBundleID("com.foo.app")
    }

    static func leftoverByHost() -> Bool {
        let byHost = library("Preferences").appendingPathComponent("ByHost", isDirectory: true)
        let node = leaf(
            "com.gone.app.A1B2C3D4-E5F6-7890-ABCD-EF1234567890.plist",
            byHost.appendingPathComponent("com.gone.app.A1B2C3D4-E5F6-7890-ABCD-EF1234567890.plist"),
            40,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(byHost, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.hits.first?.bundleID == "com.gone.app"
            && groups.first?.hits.first?.rule == .byHostFile
    }

    static func leftoverTeamPrefix() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "ABCD1234XY.com.gone.app",
            containers.appendingPathComponent("ABCD1234XY.com.gone.app"),
            2_000,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.hits.first?.bundleID == "com.gone.app"
            && groups.first?.hits.first?.rule == .teamPrefixedContainer
    }

    static func leftoverLaunchAgent() -> Bool {
        let agents = library("LaunchAgents")
        let node = leaf(
            "helper.plist",
            agents.appendingPathComponent("helper.plist"),
            80,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(agents, [node]),
            installedIDs: [],
            launchLabel: { _ in "com.gone.app" },
            home: home
        )
        return groups.first?.hits.first?.bundleID == "com.gone.app"
            && groups.first?.hits.first?.rule == .launchAgentLabel
    }

    static func leftoverCookies() -> Bool {
        leftoverNamed(
            "com.gone.app.binarycookies",
            folder: "Cookies",
            kind: .cookies,
            size: 40
        )?.bundleID == "com.gone.app"
    }

    static func leftoverInternetPlugin() -> Bool {
        leftoverNamed(
            "com.gone.app.plugin",
            folder: "Internet Plug-Ins",
            kind: .internetPlugins,
            size: 900
        )?.bundleID == "com.gone.app"
    }

    static func leftoverPreferencePane() -> Bool {
        leftoverNamed(
            "com.gone.app.prefPane",
            folder: "PreferencePanes",
            kind: .preferencePanes,
            size: 1_200
        )?.bundleID == "com.gone.app"
    }

    static func leftoverService() -> Bool {
        leftoverNamed(
            "com.gone.app.service",
            folder: "Services",
            kind: .services,
            size: 80
        )?.bundleID == "com.gone.app"
    }

    static func leftoverColorPicker() -> Bool {
        leftoverNamed(
            "com.gone.app.colorPicker",
            folder: "ColorPickers",
            kind: .colorPickers,
            size: 60
        )?.bundleID == "com.gone.app"
    }

    static func leftoverScreenSaver() -> Bool {
        leftoverNamed(
            "com.gone.app.saver",
            folder: "Screen Savers",
            kind: .screenSavers,
            size: 400
        )?.bundleID == "com.gone.app"
    }

    static func leftoverSkipsDisplayNamePlugin() -> Bool {
        leftoverNamed(
            "Flash Player.plugin",
            folder: "Internet Plug-Ins",
            kind: .internetPlugins,
            size: 900
        ) == nil
    }

    static func leftoverCookiesWhy() -> Bool {
        leftoverNamed(
            "com.gone.app.binarycookies",
            folder: "Cookies",
            kind: .cookies,
            size: 40
        )?.whyLine == "Name equals bundle ID com.gone.app · app not installed"
    }

    static func leftoverLabCookiesRoot() -> Bool {
        leftoverLabHas("Library/Cookies")
    }

    static func leftoverLabContainersRoot() -> Bool {
        leftoverLabHas("Library/Containers")
    }

    static func leftoverInstallerPkg() -> Bool {
        leftoverNamed(
            "com.gone.app.pkg",
            folder: "Receipts",
            kind: .receipts,
            size: 4_000
        )?.bundleID == "com.gone.app"
    }

    static func leftoverInstallerReceipt() -> Bool {
        let parent = URL(fileURLWithPath: "/var/db/receipts", isDirectory: true)
        let node = leaf(
            "com.gone.app.plist",
            parent.appendingPathComponent("com.gone.app.plist"),
            200,
            .file
        )
        return LeftoverCatalog.match(
            node: node,
            kind: .packageReceipts,
            installedIDs: [],
            size: 200,
            launchLabel: { _ in nil },
            home: home
        )?.bundleID == "com.gone.app"
    }

    static func leftoverSkipsDisplayNamePkg() -> Bool {
        leftoverNamed(
            "Slack.pkg",
            folder: "Receipts",
            kind: .receipts,
            size: 4_000
        ) == nil
    }

    static func leftoverSkipsInstalledPkg() -> Bool {
        let parent = library("Receipts")
        let node = leaf(
            "com.gone.app.pkg",
            parent.appendingPathComponent("com.gone.app.pkg"),
            4_000,
            .file
        )
        return LeftoverCatalog.match(
            node: node,
            kind: .receipts,
            installedIDs: ["com.gone.app"],
            size: 4_000,
            launchLabel: { _ in nil },
            home: home
        ) == nil
    }

    static func leftoverInstallerBom() -> Bool {
        let parent = URL(fileURLWithPath: "/var/db/receipts", isDirectory: true)
        let node = leaf(
            "com.gone.app.bom",
            parent.appendingPathComponent("com.gone.app.bom"),
            80,
            .file
        )
        return LeftoverCatalog.match(
            node: node,
            kind: .packageReceipts,
            installedIDs: [],
            size: 80,
            launchLabel: { _ in nil },
            home: home
        )?.bundleID == "com.gone.app"
    }

    static func leftoverInstallerPkgWhy() -> Bool {
        leftoverNamed(
            "com.gone.app.pkg",
            folder: "Receipts",
            kind: .receipts,
            size: 4_000
        )?.whyLine == "Installer package for com.gone.app · app not installed"
    }

    static func leftoverInstallerReceiptWhy() -> Bool {
        let parent = URL(fileURLWithPath: "/var/db/receipts", isDirectory: true)
        let node = leaf(
            "com.gone.app.plist",
            parent.appendingPathComponent("com.gone.app.plist"),
            200,
            .file
        )
        return LeftoverCatalog.match(
            node: node,
            kind: .packageReceipts,
            installedIDs: [],
            size: 200,
            launchLabel: { _ in nil },
            home: home
        )?.whyLine == "Installer receipt for com.gone.app · app not installed"
    }

    static func leftoverLabReceiptsRoot() -> Bool {
        leftoverLabHas("Library/Receipts")
    }

    static func leftoverLabPackageReceiptsRoot() -> Bool {
        leftoverLabHas("var/db/receipts")
    }

    /// Uninstall preview must offer leftovers of an app that is still installed.
    static func uninstallHitsInstalledApp() -> Bool {
        let support = library("Application Support")
        let node = leaf(
            "com.still.app",
            support.appendingPathComponent("com.still.app"),
            4_000,
            .folder
        )
        let hits = LeftoverCatalog.hits(
            matchingBundleID: "com.still.app",
            childrenOf: kids(support, [node]),
            home: home
        )
        return hits.map(\.bundleID) == ["com.still.app"]
            && hits.first?.url.lastPathComponent == "com.still.app"
    }

    static func uninstallHitsSkipDisplayName() -> Bool {
        let support = library("Application Support")
        let named = leaf("Sketch", support.appendingPathComponent("Sketch"), 12_000, .folder)
        let hits = LeftoverCatalog.hits(
            matchingBundleID: "com.bohemiancoding.sketch3",
            childrenOf: kids(support, [named]),
            home: home
        )
        return hits.isEmpty
    }

    static func uninstallHitsSkipOtherApp() -> Bool {
        let support = library("Application Support")
        let other = leaf(
            "com.other.app",
            support.appendingPathComponent("com.other.app"),
            3_000,
            .folder
        )
        let hits = LeftoverCatalog.hits(
            matchingBundleID: "com.still.app",
            childrenOf: kids(support, [other]),
            home: home
        )
        return hits.isEmpty
    }

    static func uninstallHitsSkipApple() -> Bool {
        let support = library("Application Support")
        let node = leaf(
            "com.apple.iWork.Pages",
            support.appendingPathComponent("com.apple.iWork.Pages"),
            8_000,
            .folder
        )
        let hits = LeftoverCatalog.hits(
            matchingBundleID: "com.apple.iWork.Pages",
            childrenOf: kids(support, [node]),
            home: home
        )
        return hits.isEmpty
    }

    static func uninstallHitsByHost() -> Bool {
        let byHost = library("Preferences").appendingPathComponent("ByHost", isDirectory: true)
        let node = leaf(
            "com.still.app.A1B2C3D4-E5F6-7890-ABCD-EF1234567890.plist",
            byHost.appendingPathComponent(
                "com.still.app.A1B2C3D4-E5F6-7890-ABCD-EF1234567890.plist"
            ),
            40,
            .file
        )
        let hits = LeftoverCatalog.hits(
            matchingBundleID: "com.still.app",
            childrenOf: kids(byHost, [node]),
            home: home
        )
        return hits.first?.rule == .byHostFile && hits.first?.bundleID == "com.still.app"
    }

    static func uninstallHitsWhy() -> Bool {
        let support = library("Application Support")
        let node = leaf(
            "com.still.app",
            support.appendingPathComponent("com.still.app"),
            4_000,
            .folder
        )
        let hits = LeftoverCatalog.hits(
            matchingBundleID: "com.still.app",
            childrenOf: kids(support, [node]),
            home: home
        )
        return hits.first?.uninstallWhyLine
            == "Name equals bundle ID com.still.app · leftover of this app"
            && hits.first?.whyLine
            == "Name equals bundle ID com.still.app · app not installed"
    }

    /// The Leftovers job is only for apps that are already gone.
    static func leftoverJobStillHidesInstalled() -> Bool {
        leftoverSkipsInstalled()
    }

    static func uninstallHitsSkipNonID() -> Bool {
        let support = library("Application Support")
        let node = leaf("discord", support.appendingPathComponent("discord"), 1_000, .folder)
        let hits = LeftoverCatalog.hits(
            matchingBundleID: "discord",
            childrenOf: kids(support, [node]),
            home: home
        )
        return hits.isEmpty
    }

    static func leftoverLabHas(_ relative: String) -> Bool {
        let lab = URL(fileURLWithPath: "/tmp/hestia-trash-lab", isDirectory: true)
        let url = lab.appendingPathComponent(relative, isDirectory: true)
        return LeftoverCatalog.searchRoots(home: home, lab: lab).contains {
            ApplicationCatalog.normalizedPath($0.url) == ApplicationCatalog.normalizedPath(url)
        }
    }

    static func leftoverNamed(
        _ name: String,
        folder: String,
        kind: LeftoverFolderKind,
        size: Int64
    ) -> LeftoverHit? {
        let parent = library(folder)
        let node = leaf(name, parent.appendingPathComponent(name), size, .file)
        return LeftoverCatalog.match(
            node: node,
            kind: kind,
            installedIDs: [],
            size: size,
            launchLabel: { _ in nil },
            home: home
        )
    }

    static func leftoverLabRoot() -> Bool {
        let lab = URL(fileURLWithPath: "/tmp/hestia-trash-lab", isDirectory: true)
        let support = lab.appendingPathComponent("Library/Application Support", isDirectory: true)
        return LeftoverCatalog.searchRoots(home: home, lab: lab).contains {
            ApplicationCatalog.normalizedPath($0.url) == ApplicationCatalog.normalizedPath(support)
        }
    }

    static func leftoverSkipsSystemLaunchDaemons() -> Bool {
        leftoverSkipsAbsolute("/Library/LaunchDaemons")
    }

    static func leftoverSkipsSystemPrivilegedHelpers() -> Bool {
        leftoverSkipsAbsolute("/Library/PrivilegedHelperTools")
    }

    static func leftoverLabHasLaunchDaemons() -> Bool {
        leftoverLabHas("Library/LaunchDaemons")
    }

    static func leftoverSkipsAbsolute(_ path: String) -> Bool {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        return !LeftoverCatalog.searchRoots(home: home).contains {
            ApplicationCatalog.normalizedPath($0.url) == ApplicationCatalog.normalizedPath(url)
        }
    }

    static func leftoverWhy() -> Bool {
        let support = library("Application Support")
        let node = leaf("com.gone.app", support.appendingPathComponent("com.gone.app"), 9_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.hits.first?.whyLine
            == "Name equals bundle ID com.gone.app · app not installed"
    }

    static func largeFilesFloor() -> Bool {
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let big = leaf("clip.mov", downloads.appendingPathComponent("clip.mov"), 150_000_000, .file)
        let small = leaf("note.txt", downloads.appendingPathComponent("note.txt"), 12_000, .file)
        let files = LargeFileCatalog.files(
            roots: [downloads],
            childrenOf: { _ in [big, small] },
            home: home
        )
        return files.map(\.url.lastPathComponent) == ["clip.mov"]
            && LargeFileCatalog.sizeFloor == 100_000_000
    }

    static func largeFilesSkipDocuments() -> Bool {
        let documents = home.appendingPathComponent("Documents", isDirectory: true)
        let big = leaf("film.mov", documents.appendingPathComponent("film.mov"), 400_000_000, .file)
        let files = LargeFileCatalog.files(
            roots: [documents],
            childrenOf: { _ in [big] },
            home: home
        )
        return files.isEmpty
    }

    static func developerJunkNamed() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let junk = leaf("node_modules", lab.appendingPathComponent("node_modules"), 80_000_000, .folder)
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: kids(lab, [junk]),
            sizeOf: { _ in 80_000_000 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        return hits.count == 1 && hits[0].rule == .namedFolder
    }

    static func developerJunkSkipsSource() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let src = leaf("Sources", lab.appendingPathComponent("Sources"), 40_000, .folder)
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: kids(lab, [src]),
            sizeOf: { _ in 40_000 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        return hits.isEmpty
    }

    static func brewTokens() -> Bool {
        let packages = HomebrewCatalog.packages(
            formulae: HomebrewCatalog.tokens(from: "node\nwget\n"),
            casks: ["ngrok"]
        )
        return packages.map(\.name) == ["node", "wget", "ngrok"]
    }

    static func brewRejectsUnsafe() -> Bool {
        HomebrewCatalog.packages(formulae: ["node; rm -rf /"], casks: []).isEmpty
            && !ExternalCommand.isSafePackageName("--zap")
    }

    static func pluginLaunchAgent() -> Bool {
        let agents = library("LaunchAgents")
        let node = leaf(
            "com.gone.app.plist",
            agents.appendingPathComponent("com.gone.app.plist"),
            80,
            .file
        )
        let items = PluginCatalog.items(
            childrenOf: kids(agents, [node]),
            installedIDs: [],
            launchLabel: { _ in "com.gone.app" },
            home: home
        )
        return items.first?.identifier == "com.gone.app"
            && items.first?.whyLine.contains("Label equals bundle ID") == true
    }

    static func pluginSkipsApple() -> Bool {
        let agents = library("LaunchAgents")
        let node = leaf(
            "com.apple.example.plist",
            agents.appendingPathComponent("com.apple.example.plist"),
            80,
            .file
        )
        let items = PluginCatalog.items(
            childrenOf: kids(agents, [node]),
            installedIDs: [],
            launchLabel: { _ in "com.apple.example" },
            home: home
        )
        return items.isEmpty
    }

    static func leftoverMatching() -> Bool {
        let support = library("Application Support")
        let gone = leaf("com.gone.app", support.appendingPathComponent("com.gone.app"), 9_000, .folder)
        let other = leaf("org.other.app", support.appendingPathComponent("org.other.app"), 3_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [gone, other]),
            installedIDs: [],
            home: home
        )
        let byID = LeftoverCatalog.matching(groups, query: "gone")
        let byPath = LeftoverCatalog.matching(groups, query: "org.other")
        return byID.map(\.bundleID) == ["com.gone.app"]
            && byPath.map(\.bundleID) == ["org.other.app"]
    }

    static func leftoverMatchingFuzzy() -> Bool {
        let support = library("Application Support")
        let gone = leaf("com.gone.app", support.appendingPathComponent("com.gone.app"), 9_000, .folder)
        let other = leaf("org.other.app", support.appendingPathComponent("org.other.app"), 3_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [gone, other]),
            installedIDs: [],
            home: home
        )
        return LeftoverCatalog.matching(groups, query: "gnoe").map(\.bundleID) == ["com.gone.app"]
            && LeftoverCatalog.matching(groups, query: "othr").map(\.bundleID) == ["org.other.app"]
    }

    static func leftoverMatchingSpam() -> Bool {
        let support = library("Application Support")
        let gone = leaf("com.gone.app", support.appendingPathComponent("com.gone.app"), 9_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [gone]),
            installedIDs: [],
            home: home
        )
        return LeftoverCatalog.matching(groups, query: "chrme").isEmpty
            && LeftoverCatalog.matching(groups, query: "cae").isEmpty
    }

    static func leftoverDiscoveryStaysExact() -> Bool {
        let support = library("Application Support")
        let chrome = leaf("Chrome", support.appendingPathComponent("Chrome"), 12_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [chrome]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
            && LeftoverCatalog.matching(groups, query: "chrme").isEmpty
    }

    static func leftoverEmptyQuery() -> Bool {
        let support = library("Application Support")
        let gone = leaf("com.gone.app", support.appendingPathComponent("com.gone.app"), 9_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [gone]),
            installedIDs: [],
            home: home
        )
        return LeftoverCatalog.matching(groups, query: "   ").count == 1
    }

    static func leftoverSkipsRollup() -> Bool {
        let support = library("Application Support")
        let real = leaf("com.gone.app", support.appendingPathComponent("com.gone.app"), 9_000, .folder)
        let rollup = FileNode.makeRollup(named: "other", parent: support, nodes: [real])
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [rollup]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsProtected() -> Bool {
        let documents = home.appendingPathComponent("Documents", isDirectory: true)
        let node = leaf("com.gone.app", documents.appendingPathComponent("com.gone.app"), 9_000, .folder)
        let hit = LeftoverCatalog.match(
            node: node,
            kind: .applicationSupport,
            installedIDs: [],
            size: 9_000,
            launchLabel: { _ in nil },
            home: home
        )
        return hit == nil
    }

    static func leftoverSkipsMail() -> Bool {
        let mail = home.appendingPathComponent("Library/Mail", isDirectory: true)
        let node = leaf("com.gone.app", mail.appendingPathComponent("com.gone.app"), 9_000, .folder)
        let hit = LeftoverCatalog.match(
            node: node,
            kind: .applicationSupport,
            installedIDs: [],
            size: 9_000,
            launchLabel: { _ in nil },
            home: home
        )
        return hit == nil
    }

    static func leftoverSavedState() -> Bool {
        let states = library("Saved Application State")
        let node = leaf(
            "com.gone.app.savedState",
            states.appendingPathComponent("com.gone.app.savedState"),
            400,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(states, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.hits.first?.bundleID == "com.gone.app"
    }

    static func leftoverLog() -> Bool {
        let logs = library("Logs")
        let node = leaf(
            "com.gone.app.log",
            logs.appendingPathComponent("com.gone.app.log"),
            20,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(logs, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.hits.first?.bundleID == "com.gone.app"
    }

    static func leftoverGroupsBySize() -> Bool {
        let support = library("Application Support")
        let small = leaf("com.small.app", support.appendingPathComponent("com.small.app"), 1_000, .folder)
        let large = leaf("com.large.app", support.appendingPathComponent("com.large.app"), 50_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [small, large]),
            installedIDs: [],
            home: home
        )
        return groups.map(\.bundleID) == ["com.large.app", "com.small.app"]
    }

    static func leftoverScaleManyIDs() -> Bool {
        let support = library("Application Support")
        let nodes = (0..<120).map { i in
            let name = String(format: "com.scale.app%03d", i)
            return leaf(name, support.appendingPathComponent(name), Int64(1_000 + i), .folder)
        }
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, nodes),
            installedIDs: [],
            home: home
        )
        return groups.count == 120
            && groups.first?.bundleID == "com.scale.app119"
            && groups.last?.bundleID == "com.scale.app000"
    }

    static func leftoverManyHitsOneID() -> Bool {
        let support = library("Application Support")
        let caches = library("Caches")
        let folder = leaf("com.gone.app", support.appendingPathComponent("com.gone.app"), 9_000, .folder)
        let cache = leaf("com.gone.app", caches.appendingPathComponent("com.gone.app"), 2_000, .folder)
        let map: [String: [FileNode]] = [
            ApplicationCatalog.normalizedPath(support): [folder],
            ApplicationCatalog.normalizedPath(caches): [cache],
        ]
        let groups = LeftoverCatalog.groups(
            childrenOf: { url in map[ApplicationCatalog.normalizedPath(url)] ?? [] },
            installedIDs: [],
            home: home
        )
        return groups.count == 1
            && groups.first?.hits.count == 2
            && groups.first?.hits.map(\.size) == [9_000, 2_000]
    }

    static func leftoverUncapsRoots() -> Bool {
        let support = library("Application Support")
        let nested = support.appendingPathComponent("com.gone.app", isDirectory: true)
        return LeftoverCatalog.shouldListEveryChild(of: support, home: home)
            && !LeftoverCatalog.shouldListEveryChild(of: nested, home: home)
    }

    static func leftoverRejectsEmptyParts() -> Bool {
        !LeftoverCatalog.looksLikeBundleID("com..app")
            && !LeftoverCatalog.looksLikeBundleID("com.")
            && !LeftoverCatalog.looksLikeBundleID("app")
    }

    static func leftoverRejectsNumericID() -> Bool {
        !LeftoverCatalog.looksLikeBundleID("1.2.3")
    }

    static func leftoverRejectsPNG() -> Bool {
        !LeftoverCatalog.looksLikeBundleID("shot.png")
    }

    static func leftoverByHostNeedsUUID() -> Bool {
        let byHost = library("Preferences").appendingPathComponent("ByHost", isDirectory: true)
        let node = leaf(
            "com.gone.app.not-a-uuid.plist",
            byHost.appendingPathComponent("com.gone.app.not-a-uuid.plist"),
            40,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(byHost, [node]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverInstalledSuffix() -> Bool {
        let support = library("Application Support")
        let node = leaf(
            "com.still.app.helper",
            support.appendingPathComponent("com.still.app.helper"),
            4_000,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [node]),
            installedIDs: ["com.still.app"],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverWhyByHost() -> Bool {
        let byHost = library("Preferences").appendingPathComponent("ByHost", isDirectory: true)
        let node = leaf(
            "com.gone.app.A1B2C3D4-E5F6-7890-ABCD-EF1234567890.plist",
            byHost.appendingPathComponent("com.gone.app.A1B2C3D4-E5F6-7890-ABCD-EF1234567890.plist"),
            40,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(byHost, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.hits.first?.whyLine
            == "ByHost file for com.gone.app · app not installed"
    }

    static func leftoverWhyTeam() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "ABCD1234XY.com.gone.app",
            containers.appendingPathComponent("ABCD1234XY.com.gone.app"),
            2_000,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.hits.first?.whyLine
            == "Team-prefixed container for com.gone.app · app not installed"
    }

    static func leftoverWhyLaunchAgent() -> Bool {
        let agents = library("LaunchAgents")
        let node = leaf(
            "helper.plist",
            agents.appendingPathComponent("helper.plist"),
            80,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(agents, [node]),
            installedIDs: [],
            launchLabel: { _ in "com.gone.app" },
            home: home
        )
        return groups.first?.hits.first?.whyLine
            == "LaunchAgent Label is com.gone.app · app not installed"
    }

    static func leftoverRejectsJSON() -> Bool {
        !LeftoverCatalog.looksLikeBundleID("com.foo.json")
            && leftoverSupportHit("com.foo.json") == nil
    }

    static func leftoverRejectsTwoPartHelper() -> Bool {
        !LeftoverCatalog.looksLikeBundleID("foo.helper")
    }

    static func leftoverSkipsHidden() -> Bool {
        leftoverSupportHit(".com.gone.app") == nil
    }

    static func leftoverSkipsHomebrew() -> Bool {
        let agents = library("LaunchAgents")
        let node = leaf(
            "homebrew.mxcl.nginx.plist",
            agents.appendingPathComponent("homebrew.mxcl.nginx.plist"),
            80,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(agents, [node]),
            installedIDs: [],
            launchLabel: { _ in "homebrew.mxcl.nginx" },
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsInstalledCompanion() -> Bool {
        leftoverSupportHit("com.docker.helper", installed: ["com.docker.docker"]) == nil
    }

    static func leftoverAllowsGoneHelper() -> Bool {
        leftoverSupportHit("com.gone.helper")?.bundleID == "com.gone.helper"
    }

    static func leftoverMatchingWhy() -> Bool {
        let byHost = library("Preferences").appendingPathComponent("ByHost", isDirectory: true)
        let node = leaf(
            "com.gone.app.A1B2C3D4-E5F6-7890-ABCD-EF1234567890.plist",
            byHost.appendingPathComponent("com.gone.app.A1B2C3D4-E5F6-7890-ABCD-EF1234567890.plist"),
            40,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(byHost, [node]),
            installedIDs: [],
            home: home
        )
        return LeftoverCatalog.matching(groups, query: "ByHost").map(\.bundleID) == ["com.gone.app"]
    }

    static func querySkippedLetters() -> Bool {
        QueryMatch.fuzzy("Chrome", needle: "chrme")
            && QueryMatch.fuzzy("Google Chrome.app", needle: "chrme")
    }

    static func queryTypo() -> Bool {
        QueryMatch.fuzzy("Chrome", needle: "chorme")
            && QueryMatch.fuzzy("com.gone.app", needle: "gnoe")
    }

    static func queryRejectsSpam() -> Bool {
        !QueryMatch.fuzzy("Chrome", needle: "cae")
            && !QueryMatch.fuzzy("Safari", needle: "chrme")
            && !QueryMatch.fuzzy("Applications", needle: "xyz")
    }

    static func queryShortNeedleContainsOnly() -> Bool {
        QueryMatch.fuzzy("Chrome", needle: "ch")
            && !QueryMatch.fuzzy("Chrome", needle: "ce")
    }

    static func leftoverRejectsHyphenEdge() -> Bool {
        !LeftoverCatalog.looksLikeBundleID("-com.foo.bar")
            && !LeftoverCatalog.looksLikeBundleID("com.foo-.bar")
    }

    static func leftoverSupportHit(
        _ name: String,
        installed: Set<String> = []
    ) -> LeftoverHit? {
        let support = library("Application Support")
        let node = leaf(name, support.appendingPathComponent(name), 1_000, .folder)
        return LeftoverCatalog.match(
            node: node,
            kind: .applicationSupport,
            installedIDs: installed,
            size: 1_000,
            launchLabel: { _ in nil },
            home: home
        )
    }

    static func largeFilesExactFloor() -> Bool {
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let exact = leaf("edge.bin", downloads.appendingPathComponent("edge.bin"), 100_000_000, .file)
        let files = LargeFileCatalog.files(
            roots: [downloads],
            childrenOf: { _ in [exact] },
            home: home
        )
        return files.map(\.url.lastPathComponent) == ["edge.bin"]
    }

    static func largeFilesJustUnderFloor() -> Bool {
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let under = leaf("almost.bin", downloads.appendingPathComponent("almost.bin"), 99_999_999, .file)
        let files = LargeFileCatalog.files(
            roots: [downloads],
            childrenOf: { _ in [under] },
            home: home
        )
        return files.isEmpty
    }

    static func largeFilesSkipLibrary() -> Bool {
        let library = home.appendingPathComponent("Library", isDirectory: true)
        return !LargeFileCatalog.shouldDescend(library, home: home)
            && !LargeFileCatalog.shouldDescend(
                library.appendingPathComponent("Caches", isDirectory: true),
                home: home
            )
    }

    static func largeFilesSkipProtectedFolders() -> Bool {
        let desktop = home.appendingPathComponent("Desktop", isDirectory: true)
        let movies = home.appendingPathComponent("Movies", isDirectory: true)
        let music = home.appendingPathComponent("Music", isDirectory: true)
        return !LargeFileCatalog.shouldDescend(desktop, home: home)
            && !LargeFileCatalog.shouldDescend(movies, home: home)
            && !LargeFileCatalog.shouldDescend(music, home: home)
    }

    static func largeFilesSkipJunkFolder() -> Bool {
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let modules = downloads.appendingPathComponent("node_modules", isDirectory: true)
        return !LargeFileCatalog.shouldDescend(modules, home: home)
    }

    static func largeFilesSkipAppBundle() -> Bool {
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let app = downloads.appendingPathComponent("Sketch.app", isDirectory: true)
        return !LargeFileCatalog.shouldDescend(app, home: home)
    }

    static func largeFilesMatching() -> Bool {
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let clip = leaf("clip.mov", downloads.appendingPathComponent("clip.mov"), 150_000_000, .file)
        let disk = leaf("disk.dmg", downloads.appendingPathComponent("disk.dmg"), 200_000_000, .file)
        let files = LargeFileCatalog.files(
            roots: [downloads],
            childrenOf: { _ in [clip, disk] },
            home: home
        )
        return LargeFileCatalog.matching(files, query: "CLIP").map(\.url.lastPathComponent) == ["clip.mov"]
            && LargeFileCatalog.matching(files, query: "  ").count == 2
    }

    static func largeFilesMatchingFuzzy() -> Bool {
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let clip = leaf("clip.mov", downloads.appendingPathComponent("clip.mov"), 150_000_000, .file)
        let disk = leaf("disk.dmg", downloads.appendingPathComponent("disk.dmg"), 200_000_000, .file)
        let files = LargeFileCatalog.files(
            roots: [downloads],
            childrenOf: { _ in [clip, disk] },
            home: home
        )
        return LargeFileCatalog.matching(files, query: "clp").map(\.url.lastPathComponent) == ["clip.mov"]
            && LargeFileCatalog.matching(files, query: "chrme").isEmpty
    }

    static func largeFilesScaleCap() -> Bool {
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let nodes = (0..<250).map { i in
            leaf(
                String(format: "big-%03d.bin", i),
                downloads.appendingPathComponent(String(format: "big-%03d.bin", i)),
                100_000_000 + Int64(i),
                .file
            )
        }
        let files = LargeFileCatalog.files(
            roots: [downloads],
            childrenOf: { _ in nodes },
            home: home
        )
        return files.count == LargeFileCatalog.maxCount
            && files.first?.url.lastPathComponent == "big-249.bin"
    }

    static func largeFilesMergeDuplicates() -> Bool {
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let url = downloads.appendingPathComponent("clip.mov")
        let first = LargeFile(url: url, size: 150_000_000)
        let second = LargeFile(url: url, size: 180_000_000)
        let ranked = LargeFileCatalog.ranked([first, second])
        return ranked.count == 1 && ranked[0].size == 180_000_000
    }

    static func largeFilesSkipRollup() -> Bool {
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let big = leaf("clip.mov", downloads.appendingPathComponent("clip.mov"), 150_000_000, .file)
        let rollup = FileNode.makeRollup(named: "other", parent: downloads, nodes: [big])
        let files = LargeFileCatalog.files(
            roots: [downloads],
            childrenOf: { _ in [rollup] },
            home: home
        )
        return files.isEmpty
    }

    static func largeFilesUncapLab() -> Bool {
        let lab = URL(fileURLWithPath: "/tmp/hestia-trash-lab", isDirectory: true)
        let nested = lab.appendingPathComponent("nested/folder", isDirectory: true)
        return LargeFileCatalog.shouldListEveryChild(of: lab, home: home, lab: lab)
            && LargeFileCatalog.shouldListEveryChild(of: nested, home: home, lab: lab)
    }

    static func developerJunkAllNames() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let names = DeveloperJunkCatalog.junkFolderNames.sorted()
        let nodes = names.map { name in
            leaf(name, lab.appendingPathComponent(name), 4_000, .folder)
        }
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: kids(lab, nodes),
            sizeOf: { _ in 4_000 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        return Set(hits.map(\.url.lastPathComponent)) == DeveloperJunkCatalog.junkFolderNames
            && hits.allSatisfy { $0.rule == .namedFolder }
    }

    static func developerJunkKnownPath() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let pip = home.appendingPathComponent("Library/Caches/pip", isDirectory: true)
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: { _ in [] },
            sizeOf: { url in
                ApplicationCatalog.normalizedPath(url) == ApplicationCatalog.normalizedPath(pip)
                    ? 920_000_000
                    : 0
            },
            exists: { url in
                ApplicationCatalog.normalizedPath(url) == ApplicationCatalog.normalizedPath(pip)
            },
            home: home,
            lab: lab
        )
        return hits.count == 1
            && hits[0].rule == .knownPath
            && hits[0].group == .javascriptPython
            && hits[0].title == "pip cache"
    }

    static func developerJunkGrouped() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let derived = leaf("DerivedData", lab.appendingPathComponent("DerivedData"), 8_000, .folder)
        let modules = leaf("node_modules", lab.appendingPathComponent("node_modules"), 4_000, .folder)
        let build = leaf(".build", lab.appendingPathComponent(".build"), 2_000, .folder)
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: kids(lab, [derived, modules, build]),
            sizeOf: { _ in 0 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        let groups = DeveloperJunkCatalog.grouped(hits)
        return groups.map(\.group) == [.xcode, .javascriptPython, .other]
    }

    static func developerJunkMatching() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let modules = leaf("node_modules", lab.appendingPathComponent("node_modules"), 4_000, .folder)
        let venv = leaf(".venv", lab.appendingPathComponent(".venv"), 1_000, .folder)
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: kids(lab, [modules, venv]),
            sizeOf: { _ in 0 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        return DeveloperJunkCatalog.matching(hits, query: "NODE").count == 1
            && DeveloperJunkCatalog.matching(hits, query: "hestia-trash-lab").count == 2
    }

    static func developerJunkMatchingFuzzy() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let modules = leaf("node_modules", lab.appendingPathComponent("node_modules"), 4_000, .folder)
        let venv = leaf(".venv", lab.appendingPathComponent(".venv"), 1_000, .folder)
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: kids(lab, [modules, venv]),
            sizeOf: { _ in 0 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        return DeveloperJunkCatalog.matching(hits, query: "nde").map(\.title)
            .contains(where: { $0.contains("node_modules") })
            && DeveloperJunkCatalog.matching(hits, query: "chrme").isEmpty
    }

    static func developerJunkSkipsProtected() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let documents = home.appendingPathComponent("Documents", isDirectory: true)
        let modules = leaf("node_modules", documents.appendingPathComponent("node_modules"), 4_000, .folder)
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: kids(lab, [modules]),
            sizeOf: { _ in 0 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        return hits.isEmpty
    }

    static func developerJunkSkipsRollup() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let modules = leaf("node_modules", lab.appendingPathComponent("node_modules"), 4_000, .folder)
        let rollup = FileNode.makeRollup(named: "other", parent: lab, nodes: [modules])
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: kids(lab, [rollup]),
            sizeOf: { _ in 0 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        return hits.isEmpty
    }

    static func developerJunkTitle() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let modules = leaf("node_modules", lab.appendingPathComponent("node_modules"), 4_000, .folder)
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: kids(lab, [modules]),
            sizeOf: { _ in 0 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        return hits.first?.title == "node_modules · hestia-trash-lab"
            && hits.first?.whyLine == "named developer folder"
    }

    static func developerJunkScale() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let nodes = (0..<80).map { i in
            let project = lab.appendingPathComponent("proj-\(i)", isDirectory: true)
            return leaf("node_modules", project.appendingPathComponent("node_modules"), Int64(1_000 + i), .folder)
        }
        let map: [String: [FileNode]] = [
            ApplicationCatalog.normalizedPath(lab): nodes.enumerated().map { i, _ in
                leaf("proj-\(i)", lab.appendingPathComponent("proj-\(i)"), Int64(1_000 + i), .folder)
            },
        ].merging(
            Dictionary(uniqueKeysWithValues: nodes.enumerated().map { i, node in
                (ApplicationCatalog.normalizedPath(lab.appendingPathComponent("proj-\(i)")), [node])
            })
        ) { _, new in new }
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: { url in map[ApplicationCatalog.normalizedPath(url)] ?? [] },
            sizeOf: { _ in 0 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        return hits.count == 80 && hits.first?.size == 1_079
    }

    static func developerJunkListsHidden() -> Bool {
        let lab = URL(fileURLWithPath: "/tmp/hestia-trash-lab", isDirectory: true)
        return DeveloperJunkCatalog.shouldListHidden(of: lab, home: home, lab: lab)
            && DeveloperJunkCatalog.shouldListHidden(
                of: lab.appendingPathComponent("nested", isDirectory: true),
                home: home,
                lab: lab
            )
    }

    static func developerJunkFolderSizeWalksContents() -> Bool {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(
            "hestia-junk-size-\(UUID().uuidString)",
            isDirectory: true
        )
        defer { try? fm.removeItem(at: root) }
        let nested = root.appendingPathComponent("node_modules", isDirectory: true)
        do {
            try fm.createDirectory(at: nested, withIntermediateDirectories: true)
            try Data(repeating: 7, count: 50_000).write(to: nested.appendingPathComponent("x.js"))
        } catch {
            return false
        }
        return DeveloperJunkCatalog.folderSize(at: nested) >= 50_000
    }

    static func developerJunkKeepsLargerSize() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let url = lab.appendingPathComponent("node_modules")
        let zero = DeveloperJunkHit(
            url: url,
            size: 0,
            group: .javascriptPython,
            rule: .namedFolder
        )
        let measured = DeveloperJunkHit(
            url: url,
            size: 80_000_000,
            group: .javascriptPython,
            rule: .namedFolder
        )
        let ranked = DeveloperJunkCatalog.ranked([zero, measured])
        return ranked.count == 1 && ranked[0].size == 80_000_000
    }

    static func developerJunkGroupSortedBySize() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let next = leaf(".next", lab.appendingPathComponent(".next"), 1_000, .folder)
        let modules = leaf("node_modules", lab.appendingPathComponent("node_modules"), 9_000, .folder)
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: kids(lab, [next, modules]),
            sizeOf: { _ in 0 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        let groups = DeveloperJunkCatalog.grouped(hits)
        return groups.count == 1
            && groups[0].hits.map(\.url.lastPathComponent) == ["node_modules", ".next"]
    }

    static func leftoverMatchingKeepsSizeOrder() -> Bool {
        let support = library("Application Support")
        let small = leaf("com.small.app", support.appendingPathComponent("com.small.app"), 1_000, .folder)
        let large = leaf("com.large.app", support.appendingPathComponent("com.large.app"), 50_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [small, large]),
            installedIDs: [],
            home: home
        )
        return LeftoverCatalog.matching(groups, query: "app").map(\.bundleID)
            == ["com.large.app", "com.small.app"]
    }

    static func brewEmpty() -> Bool {
        HomebrewCatalog.packages(formulae: [], casks: []).isEmpty
            && HomebrewCatalog.grouped([]).isEmpty
    }

    static func brewMatching() -> Bool {
        let packages = HomebrewCatalog.packages(formulae: ["node", "wget"], casks: ["ngrok"])
        return HomebrewCatalog.matching(packages, query: "NODE").map(\.name) == ["node"]
            && HomebrewCatalog.matching(packages, query: "  ").count == 3
    }

    static func brewMatchingFuzzy() -> Bool {
        let packages = HomebrewCatalog.packages(formulae: ["node", "wget"], casks: ["ngrok"])
        return HomebrewCatalog.matching(packages, query: "nde").map(\.name) == ["node"]
            && HomebrewCatalog.matching(packages, query: "chrme").isEmpty
    }

    static func brewGrouped() -> Bool {
        let packages = HomebrewCatalog.packages(formulae: ["wget"], casks: ["ngrok"])
        let groups = HomebrewCatalog.grouped(packages)
        return groups.map(\.kind) == [.formula, .cask]
            && groups[0].packages.map(\.name) == ["wget"]
            && groups[1].packages.map(\.name) == ["ngrok"]
    }

    static func brewSizeRank() -> Bool {
        let packages = HomebrewCatalog.packages(
            formulae: ["tiny", "huge"],
            casks: [],
            sizeOf: { _, name in name == "huge" ? 9_000 : 10 }
        )
        return packages.map(\.name) == ["huge", "tiny"]
    }

    static func brewDropsBadTokens() -> Bool {
        HomebrewCatalog.packages(
            formulae: ["", "--zap", "node;rm", "../wget", "-flag"],
            casks: []
        ).isEmpty
    }

    static func brewAllowsScopedName() -> Bool {
        let packages = HomebrewCatalog.packages(formulae: ["python@3.12", "foo.bar"], casks: [])
        return Set(packages.map(\.name)) == ["python@3.12", "foo.bar"]
    }

    static func brewTokensSkipBlanks() -> Bool {
        HomebrewCatalog.tokens(from: "node\n\n  wget  \n") == ["node", "wget"]
    }

    static func brewInstallURL() -> Bool {
        let prefix = URL(fileURLWithPath: "/opt/homebrew", isDirectory: true)
        return HomebrewCatalog.installURL(kind: .formula, name: "node", prefix: prefix).path
            == "/opt/homebrew/Cellar/node"
            && HomebrewCatalog.installURL(kind: .cask, name: "ngrok", prefix: prefix).path
            == "/opt/homebrew/Caskroom/ngrok"
    }

    static func brewMissingTool() -> Bool {
        let loaded = HomebrewCatalog.loadFromBrew(
            run: { _, _ in "" },
            executableAt: { _ in nil }
        )
        return loaded.packages.isEmpty && loaded.error == "Homebrew is not installed."
    }

    static func brewLoadInjected() -> Bool {
        let brew = URL(fileURLWithPath: "/opt/homebrew/bin/brew")
        let loaded = HomebrewCatalog.loadFromBrew(
            run: { _, arguments in
                if arguments == ["--prefix"] { return "/opt/homebrew\n" }
                if arguments == ["list", "--formula"] { return "node\nwget\n" }
                if arguments == ["list", "--cask"] { return "ngrok\n" }
                return ""
            },
            executableAt: { name in name == "brew" ? brew : nil }
        )
        return loaded.packages.map(\.name) == ["node", "wget", "ngrok"]
            && loaded.prefix.path == "/opt/homebrew"
            && loaded.error == nil
    }

    static func pluginQuickLook() -> Bool {
        let quickLook = library("QuickLook")
        let node = leaf(
            "Preview.qlgenerator",
            quickLook.appendingPathComponent("Preview.qlgenerator"),
            800,
            .folder
        )
        let items = PluginCatalog.items(
            childrenOf: kids(quickLook, [node]),
            installedIDs: [],
            launchLabel: { _ in nil },
            bundleIDAt: { _ in "com.gone.preview" },
            home: home
        )
        return items.first?.identifier == "com.gone.preview"
            && items.first?.kind == .quickLook
    }

    static func pluginFilenameFallback() -> Bool {
        let agents = library("LaunchAgents")
        let node = leaf(
            "com.gone.app.plist",
            agents.appendingPathComponent("com.gone.app.plist"),
            80,
            .file
        )
        let items = PluginCatalog.items(
            childrenOf: kids(agents, [node]),
            installedIDs: [],
            launchLabel: { _ in nil },
            home: home
        )
        return items.first?.identifier == "com.gone.app"
    }

    static func pluginSkipsNameless() -> Bool {
        let agents = library("LaunchAgents")
        let node = leaf("readme.txt", agents.appendingPathComponent("readme.txt"), 20, .file)
        let items = PluginCatalog.items(
            childrenOf: kids(agents, [node]),
            installedIDs: [],
            launchLabel: { _ in nil },
            home: home
        )
        return items.isEmpty
    }

    static func pluginMatching() -> Bool {
        let agents = library("LaunchAgents")
        let gone = leaf(
            "com.gone.app.plist",
            agents.appendingPathComponent("com.gone.app.plist"),
            80,
            .file
        )
        let keep = leaf(
            "org.keep.app.plist",
            agents.appendingPathComponent("org.keep.app.plist"),
            40,
            .file
        )
        let items = PluginCatalog.items(
            childrenOf: kids(agents, [gone, keep]),
            installedIDs: [],
            launchLabel: { _ in nil },
            home: home
        )
        return PluginCatalog.matching(items, query: "GONE").map(\.identifier) == ["com.gone.app"]
    }

    static func pluginMatchingFuzzy() -> Bool {
        let agents = library("LaunchAgents")
        let gone = leaf(
            "com.gone.app.plist",
            agents.appendingPathComponent("com.gone.app.plist"),
            80,
            .file
        )
        let keep = leaf(
            "org.keep.app.plist",
            agents.appendingPathComponent("org.keep.app.plist"),
            40,
            .file
        )
        let items = PluginCatalog.items(
            childrenOf: kids(agents, [gone, keep]),
            installedIDs: [],
            launchLabel: { _ in nil },
            home: home
        )
        return PluginCatalog.matching(items, query: "gnoe").map(\.identifier) == ["com.gone.app"]
            && PluginCatalog.matching(items, query: "chrme").isEmpty
    }

    static func pluginGrouped() -> Bool {
        let agents = library("LaunchAgents")
        let panes = library("PreferencePanes")
        let agent = leaf(
            "com.gone.app.plist",
            agents.appendingPathComponent("com.gone.app.plist"),
            80,
            .file
        )
        let pane = leaf(
            "com.gone.prefs.prefPane",
            panes.appendingPathComponent("com.gone.prefs.prefPane"),
            200,
            .folder
        )
        let map: [String: [FileNode]] = [
            ApplicationCatalog.normalizedPath(agents): [agent],
            ApplicationCatalog.normalizedPath(panes): [pane],
        ]
        let items = PluginCatalog.items(
            childrenOf: { url in map[ApplicationCatalog.normalizedPath(url)] ?? [] },
            installedIDs: [],
            launchLabel: { _ in nil },
            bundleIDAt: { _ in "com.gone.prefs" },
            home: home
        )
        let groups = PluginCatalog.grouped(items)
        return groups.map(\.kind) == [.launchAgent, .preferencePane]
    }

    static func pluginInstalledFlag() -> Bool {
        let agents = library("LaunchAgents")
        let node = leaf(
            "com.still.app.plist",
            agents.appendingPathComponent("com.still.app.plist"),
            80,
            .file
        )
        let items = PluginCatalog.items(
            childrenOf: kids(agents, [node]),
            installedIDs: ["com.still.app"],
            launchLabel: { _ in "com.still.app" },
            home: home
        )
        return items.first?.appIsInstalled == true
            && items.first?.whyLine.contains("app is still installed") == true
    }

    static func pluginLabRoot() -> Bool {
        let lab = URL(fileURLWithPath: "/tmp/hestia-trash-lab", isDirectory: true)
        let agents = lab.appendingPathComponent("Library/LaunchAgents", isDirectory: true)
        return PluginCatalog.searchRoots(home: home, lab: lab).contains {
            $0.kind == .launchAgent
                && ApplicationCatalog.normalizedPath($0.url) == ApplicationCatalog.normalizedPath(agents)
        }
    }

    static func pluginScale() -> Bool {
        let agents = library("LaunchAgents")
        let nodes = (0..<90).map { i in
            let name = String(format: "com.scale.agent%03d.plist", i)
            return leaf(name, agents.appendingPathComponent(name), Int64(10 + i), .file)
        }
        let items = PluginCatalog.items(
            childrenOf: kids(agents, nodes),
            installedIDs: [],
            launchLabel: { _ in nil },
            home: home
        )
        return items.count == 90 && items.first?.identifier == "com.scale.agent089"
    }

    static func pluginSkipsRollup() -> Bool {
        let agents = library("LaunchAgents")
        let real = leaf(
            "com.gone.app.plist",
            agents.appendingPathComponent("com.gone.app.plist"),
            80,
            .file
        )
        let rollup = FileNode.makeRollup(named: "other", parent: agents, nodes: [real])
        let items = PluginCatalog.items(
            childrenOf: kids(agents, [rollup]),
            installedIDs: [],
            launchLabel: { _ in "com.gone.app" },
            home: home
        )
        return items.isEmpty
    }

    static func pluginLoginItem() -> Bool {
        let folder = library("LoginItems")
        let node = leaf(
            "app.hestia.lablogin.app",
            folder.appendingPathComponent("app.hestia.lablogin.app"),
            400,
            .folder
        )
        let items = PluginCatalog.items(
            childrenOf: kids(folder, [node]),
            installedIDs: [],
            bundleIDAt: { _ in "app.hestia.lablogin" },
            home: home
        )
        return items.first?.kind == .loginItem
            && items.first?.identifier == "app.hestia.lablogin"
    }

    static func pluginSystemExtension() -> Bool {
        let folder = library("SystemExtensions")
        let node = leaf(
            "app.hestia.labext.systemextension",
            folder.appendingPathComponent("app.hestia.labext.systemextension"),
            800,
            .folder
        )
        let items = PluginCatalog.items(
            childrenOf: kids(folder, [node]),
            installedIDs: [],
            bundleIDAt: { _ in "app.hestia.labext" },
            home: home
        )
        return items.first?.kind == .systemExtension
            && items.first?.identifier == "app.hestia.labext"
    }

    static func pluginLoginItemWhy() -> Bool {
        let folder = library("LoginItems")
        let node = leaf(
            "app.hestia.lablogin.app",
            folder.appendingPathComponent("app.hestia.lablogin.app"),
            400,
            .folder
        )
        let items = PluginCatalog.items(
            childrenOf: kids(folder, [node]),
            installedIDs: [],
            bundleIDAt: { _ in "app.hestia.lablogin" },
            home: home
        )
        return items.first?.whyLine == "Login item · app is not installed"
    }

    static func pluginSkipsNamelessLoginItem() -> Bool {
        let folder = library("LoginItems")
        let node = leaf("Helper.app", folder.appendingPathComponent("Helper.app"), 400, .folder)
        let items = PluginCatalog.items(
            childrenOf: kids(folder, [node]),
            installedIDs: [],
            bundleIDAt: { _ in nil },
            home: home
        )
        return items.isEmpty
    }

    static func pluginLabLoginRoot() -> Bool {
        pluginLabHas("Library/LoginItems", kind: .loginItem)
    }

    static func pluginLabSystemExtensionRoot() -> Bool {
        pluginLabHas("Library/SystemExtensions", kind: .systemExtension)
    }

    static func pluginLabHas(_ relative: String, kind: PluginKind) -> Bool {
        let lab = URL(fileURLWithPath: "/tmp/hestia-trash-lab", isDirectory: true)
        let url = lab.appendingPathComponent(relative, isDirectory: true)
        return PluginCatalog.searchRoots(home: home, lab: lab).contains {
            $0.kind == kind
                && ApplicationCatalog.normalizedPath($0.url) == ApplicationCatalog.normalizedPath(url)
        }
    }

    static func pluginGroupedIncludesLoginItems() -> Bool {
        let logins = library("LoginItems")
        let node = leaf(
            "app.hestia.lablogin.app",
            logins.appendingPathComponent("app.hestia.lablogin.app"),
            400,
            .folder
        )
        let items = PluginCatalog.items(
            childrenOf: kids(logins, [node]),
            installedIDs: [],
            bundleIDAt: { _ in "app.hestia.lablogin" },
            home: home
        )
        return PluginCatalog.grouped(items).map(\.kind) == [.loginItem]
    }

    static func kids(_ folder: URL, _ nodes: [FileNode]) -> (URL) -> [FileNode] {
        { url in
            ApplicationCatalog.normalizedPath(url) == ApplicationCatalog.normalizedPath(folder)
                ? nodes
                : []
        }
    }

    static func skippedChecklistCollapsesChildren() -> Bool {
        let mail = URL(fileURLWithPath: "/Users/test-home/Library/Mail", isDirectory: true)
        let nested = URL(fileURLWithPath: "/Users/test-home/Library/Mail/V10", isDirectory: true)
        let messages = URL(fileURLWithPath: "/Users/test-home/Library/Messages", isDirectory: true)
        let rows = SkippedPath.checklist([
            SkippedPath(url: nested, reason: "unreadable"),
            SkippedPath(url: messages, reason: "unreadable"),
            SkippedPath(url: mail, reason: "unreadable"),
        ])
        return rows.map(\.title) == ["Mail", "Messages"]
    }

    static func skippedChecklistDropsDuplicates() -> Bool {
        let mail = URL(fileURLWithPath: "/Users/test-home/Library/Mail", isDirectory: true)
        let rows = SkippedPath.checklist([
            SkippedPath(url: mail, reason: "unreadable"),
            SkippedPath(url: mail, reason: "unreadable"),
        ])
        return rows.count == 1 && rows[0].title == "Mail"
    }

    static func skippedChecklistSortsByPath() -> Bool {
        let zebra = URL(fileURLWithPath: "/Users/test-home/Library/Zebra", isDirectory: true)
        let apple = URL(fileURLWithPath: "/Users/test-home/Library/Apple", isDirectory: true)
        let rows = SkippedPath.checklist([
            SkippedPath(url: zebra, reason: "unreadable"),
            SkippedPath(url: apple, reason: "unreadable"),
        ])
        return rows.map(\.title) == ["Apple", "Zebra"]
    }

    static func skippedChecklistHidesWholeDiskWhenNested() -> Bool {
        let support = URL(fileURLWithPath: "/Users/test-home/Library/Application Support", isDirectory: true)
        let sudo = URL(fileURLWithPath: "/private/var/db/sudo", isDirectory: true)
        let login = support.appendingPathComponent("LoginItems", isDirectory: true)
        let rows = SkippedPath.checklist(
            [
                SkippedPath(url: sudo, reason: "permission"),
                SkippedPath(url: login, reason: "permission"),
            ],
            under: support
        )
        return rows.count == 1 && rows[0].title == "LoginItems"
    }

    static func skippedChecklistHidesVarFolders() -> Bool {
        let noise = URL(fileURLWithPath: "/private/var/folders/zz/abc/T", isDirectory: true)
        let sudo = URL(fileURLWithPath: "/private/var/db/sudo", isDirectory: true)
        let rows = SkippedPath.checklist(
            [
                SkippedPath(url: noise, reason: "permission"),
                SkippedPath(url: sudo, reason: "permission"),
            ],
            under: URL(fileURLWithPath: "/")
        )
        return rows.map(\.title) == ["sudo"]
    }

    static func skippedFDAReasonAfterGrant() -> Bool {
        let mail = SkippedPath(
            url: URL(fileURLWithPath: "/Users/test-home/Library/Mail"),
            reason: "full disk access"
        )
        return mail.displayReason == "Needs Full Disk Access"
            && mail.displayReason(hasFullDiskAccess: true) == "Permission denied"
    }

    static func skippedSummaryCount() -> Bool {
        SkippedPath.summaryLine([]) == nil
            && SkippedPath.summaryLine([
                SkippedPath(
                    url: URL(fileURLWithPath: "/Users/test-home/Library/Mail"),
                    reason: "unreadable"
                )
            ]) == "1 folder could not be read."
            && SkippedPath.summaryLine([
                SkippedPath(
                    url: URL(fileURLWithPath: "/Users/test-home/Library/Mail"),
                    reason: "unreadable"
                ),
                SkippedPath(
                    url: URL(fileURLWithPath: "/Users/test-home/Library/Messages"),
                    reason: "unreadable"
                ),
            ]) == "2 folders could not be read."
    }

    static func skippedOtherVolumeReason() -> Bool {
        SkippedPath(
            url: URL(fileURLWithPath: "/Volumes/Other/Cache"),
            reason: "other volume"
        ).displayReason == "On another volume"
            && SkippedPath(
                url: URL(fileURLWithPath: "/Users/test-home/Library/Mail"),
                reason: "unreadable"
            ).displayReason == "Could not read this folder"
    }

    static func enterDoesNotRemeasureBeforeListing() -> Bool {
        FolderReveal.remeasureBeforeShowingListing == false
    }

    static func prefetchLimitIsSmall() -> Bool {
        FolderReveal.prefetchLimit == 4 && FolderReveal.prefetchLimit < 32
    }

    static func dirtyChildDoesNotRelistParent() -> Bool {
        FolderReveal.relistParentWhenChildChanges == false
    }

    static func dirtyCurrentFolderRelists() -> Bool {
        let support = home.appendingPathComponent("Library/Application Support", isDirectory: true)
        let slack = support.appendingPathComponent("Slack", isDirectory: true)
        return FolderReveal.shouldRelistDirty(
            support,
            current: support,
            nested: [],
            listed: [support]
        )
            && !FolderReveal.shouldRelistDirty(
                slack,
                current: support,
                nested: [],
                listed: [support]
            )
    }

    static func skippedMailIsFullDiskAccess() -> Bool {
        let mail = home.appendingPathComponent("Library/Mail", isDirectory: true)
        return SkippedPath.classify(url: mail, home: home) == "full disk access"
            && SkippedPath(url: mail, reason: "full disk access").displayReason
            == "Needs Full Disk Access"
    }

    static func skippedSystemPathIsSIP() -> Bool {
        let quickLook = URL(fileURLWithPath: "/System/Library/QuickLook", isDirectory: true)
        return SkippedPath.classify(url: quickLook, home: home) == "sip"
            && SkippedPath(url: quickLook, reason: "sip").displayReason == "Protected by SIP"
    }

    static func skippedPermissionCopy() -> Bool {
        return SkippedPath(
            url: URL(fileURLWithPath: "/Users/test-home/secret", isDirectory: true),
            reason: "permission"
        ).displayReason == "Permission denied"
    }

    static func skippedDuplicateLoginItemsShowPaths() -> Bool {
        let user = home.appendingPathComponent("Library/LoginItems", isDirectory: true)
        let support = home.appendingPathComponent(
            "Library/Application Support/LoginItems",
            isDirectory: true
        )
        let a = SkippedPath(url: user, reason: "permission")
        let b = SkippedPath(url: support, reason: "permission")
        return a.title == "LoginItems"
            && b.title == "LoginItems"
            && a.displayLocation(home: home) == "~/Library"
            && b.displayLocation(home: home) == "~/Library/Application Support"
    }

    static func skippedFourFolderSummary() -> Bool {
        let support = home.appendingPathComponent("Library/Application Support", isDirectory: true)
        let rows = [
            SkippedPath(url: support.appendingPathComponent("LoginItems"), reason: "permission"),
            SkippedPath(url: home.appendingPathComponent("Library/LoginItems"), reason: "permission"),
            SkippedPath(url: support.appendingPathComponent("QuickLook"), reason: "permission"),
            SkippedPath(
                url: support.appendingPathComponent("SystemExtensions"),
                reason: "sip"
            ),
        ]
        return SkippedPath.summaryLine(rows) == "4 folders could not be read."
            && SkippedPath.checklist(rows).count == 4
    }

    static func ownershipBundleIDFolder() -> Bool {
        let index = ownershipIndex()
        let folder = home.appendingPathComponent(
            "Library/Application Support/com.slack.Slack",
            isDirectory: true
        )
        return index.owner(of: folder)?.appName == "Slack"
    }

    static func ownershipDisplayNameFolder() -> Bool {
        let index = ownershipIndex()
        let folder = home.appendingPathComponent(
            "Library/Application Support/Slack",
            isDirectory: true
        )
        return index.owner(of: folder)?.appName == "Slack"
            && index.owner(of: folder)?.bundleID == "com.slack.Slack"
    }

    static func ownershipSkipsSubstringName() -> Bool {
        let index = ownershipIndex()
        let folder = home.appendingPathComponent(
            "Library/Application Support/Slack Helper",
            isDirectory: true
        )
        return index.owner(of: folder) == nil
    }

    static func ownershipLongestPrefixWins() -> Bool {
        let index = ownershipIndex()
        let nested = home.appendingPathComponent(
            "Library/Application Support/com.slack.Slack/Cache",
            isDirectory: true
        )
        return index.owner(of: nested)?.appName == "Slack"
    }

    static func ownershipTeamPrefix() -> Bool {
        let index = ownershipIndex()
        let folder = home.appendingPathComponent(
            "Library/Containers/ABCDEFGHIJ.com.slack.Slack",
            isDirectory: true
        )
        return index.owner(of: folder)?.appName == "Slack"
    }

    static func ownershipSkipsGoneApp() -> Bool {
        let index = ownershipIndex()
        let folder = home.appendingPathComponent(
            "Library/Application Support/com.gone.app",
            isDirectory: true
        )
        return index.owner(of: folder) == nil
    }

    static func ownershipEmptyWithoutApps() -> Bool {
        let index = OwnershipIndex.make(apps: [], home: home)
        let folder = home.appendingPathComponent(
            "Library/Application Support/Slack",
            isDirectory: true
        )
        return index.owner(of: folder) == nil
    }

    static func ownershipPigmentStable() -> Bool {
        FolderOwner.pigment(for: "com.slack.Slack")
            == FolderOwner.pigment(for: "com.slack.Slack")
            && FolderOwner.pigment(for: "com.slack.Slack")
            != FolderOwner.pigment(for: "com.apple.Safari")
    }

    static func ownershipOwnedByLine() -> Bool {
        FolderOwner(
            bundleID: "com.slack.Slack",
            appName: "Slack",
            pigment: 0
        ).ownedByLine == "Owned by Slack"
    }

    static func ownershipPaintLookupsStayCheap() -> Bool {
        let apps = (0..<180).map { i in
            InstalledApp(
                url: URL(fileURLWithPath: "/Applications/LabApp\(i).app"),
                name: "LabApp\(i)",
                version: "1.0",
                bundleIdentifier: "com.hestia.labapp\(i)",
                size: 10_000_000,
                location: .computer
            )
        }
        let index = OwnershipIndex.make(apps: apps, home: home, lab: lab)
        let support = home.appendingPathComponent(
            "Library/Application Support",
            isDirectory: true
        )
        let tiles = (0..<80).map { i in
            support.appendingPathComponent("com.hestia.labapp\(i)", isDirectory: true)
        }
        let start = Date()
        for url in tiles {
            _ = index.owner(of: url)
            _ = index.owner(of: url)
            _ = index.owner(of: url)
        }
        return Date().timeIntervalSince(start) * 1000 < 15
            && index.owner(of: tiles[0])?.appName == "LabApp0"
    }

    static func ownershipIndex() -> OwnershipIndex {
        let slack = InstalledApp(
            url: URL(fileURLWithPath: "/Applications/Slack.app"),
            name: "Slack",
            version: "1.0",
            bundleIdentifier: "com.slack.Slack",
            size: 80_000_000,
            location: .computer
        )
        let safari = InstalledApp(
            url: URL(fileURLWithPath: "/System/Applications/Safari.app"),
            name: "Safari",
            version: "18",
            bundleIdentifier: "com.apple.Safari",
            size: 40_000_000,
            location: .system
        )
        return OwnershipIndex.make(apps: [slack, safari], home: home, lab: lab)
    }

    static var lab: URL {
        URL(fileURLWithPath: "/tmp/hestia-trash-lab", isDirectory: true)
    }

    static func library(_ name: String) -> URL {
        home.appendingPathComponent("Library/\(name)", isDirectory: true)
    }

    static func leaf(_ name: String, _ url: URL, _ size: Int64, _ kind: NodeKind) -> FileNode {
        FileNode(
            url: url,
            name: name,
            size: size,
            logicalSize: size,
            usesPhysicalSize: true,
            kind: kind,
            capacity: nil,
            available: nil,
            isInternal: false,
            isReadable: true,
            isRollup: false,
            children: []
        )
    }
}
