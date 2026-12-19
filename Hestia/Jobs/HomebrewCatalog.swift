// Installed Homebrew formulae and casks. Uninstall is a command, not Trash.
// Swift note: this type only *lists*. `DeletionService.runExternal` is the
// only code that may run `brew uninstall`.

internal import Foundation

/// Formula or cask.
enum HomebrewKind: String, Sendable, Hashable {
    case formula
    case cask

    /// List heading.
    var title: String {
        switch self {
        case .formula: return "Formulae"
        case .cask: return "Casks"
        }
    }
}

/// One installed Homebrew package.
struct HomebrewPackage: Identifiable, Hashable, Sendable {
    /// Token identity.
    var id: String { "\(kind.rawValue):\(name)" }
    /// `brew` token.
    var name: String
    /// Formula or cask.
    var kind: HomebrewKind
    /// Cellar or Caskroom size when the scan tree knows it.
    var size: Int64

    /// `brew uninstall --zap` for this token.
    var uninstallCommand: ExternalCommand {
        .brewUninstall(name: name, zap: true)
    }
}

/// Parses `brew list` output. Does not run uninstall.
enum HomebrewCatalog {
    /// Default prefix on Apple Silicon.
    static let defaultPrefix = URL(fileURLWithPath: "/opt/homebrew", isDirectory: true)

    /// Packages from `brew list` text, largest first when sizes are known.
    static func packages(
        formulae: [String],
        casks: [String],
        sizeOf: (HomebrewKind, String) -> Int64 = { _, _ in 0 }
    ) -> [HomebrewPackage] {
        let formulaRows = formulae.compactMap { token -> HomebrewPackage? in
            let name = token.trimmingCharacters(in: .whitespacesAndNewlines)
            guard ExternalCommand.isSafePackageName(name) else { return nil }
            return HomebrewPackage(name: name, kind: .formula, size: sizeOf(.formula, name))
        }
        let caskRows = casks.compactMap { token -> HomebrewPackage? in
            let name = token.trimmingCharacters(in: .whitespacesAndNewlines)
            guard ExternalCommand.isSafePackageName(name) else { return nil }
            return HomebrewPackage(name: name, kind: .cask, size: sizeOf(.cask, name))
        }
        return ranked(formulaRows + caskRows)
    }

    /// Tokens in one `brew list` blob, one name per line.
    static func tokens(from output: String) -> [String] {
        output
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// Packages whose token fuzzy-matches `query`.
    static func matching(_ packages: [HomebrewPackage], query: String) -> [HomebrewPackage] {
        let needle = QueryMatch.needle(from: query)
        if needle.isEmpty { return ranked(packages) }
        return ranked(packages.filter { QueryMatch.fuzzy($0.name, needle: needle) })
    }

    /// Formulae then casks, each size descending.
    static func grouped(
        _ packages: [HomebrewPackage]
    ) -> [(kind: HomebrewKind, packages: [HomebrewPackage])] {
        HomebrewKind.allCases.compactMap { kind in
            let rows = ranked(packages.filter { $0.kind == kind })
            if rows.isEmpty { return nil }
            return (kind, rows)
        }
    }

    /// Cellar or Caskroom folder for `name`.
    static func installURL(
        kind: HomebrewKind,
        name: String,
        prefix: URL = defaultPrefix
    ) -> URL {
        switch kind {
        case .formula:
            return prefix.appendingPathComponent("Cellar/\(name)", isDirectory: true)
        case .cask:
            return prefix.appendingPathComponent("Caskroom/\(name)", isDirectory: true)
        }
    }

    /// Reads formulae, casks, and prefix from `brew`. Listing only.
    static func loadFromBrew(
        run: (URL, [String]) throws -> String = { program, arguments in
            try ExternalCommand.launch(program: program, arguments: arguments)
        },
        executableAt: (String) -> URL? = { ExternalCommand.executable(named: $0) },
        sizeOf: (HomebrewKind, String) -> Int64 = { _, _ in 0 }
    ) -> (packages: [HomebrewPackage], prefix: URL, error: String?) {
        guard let brew = executableAt("brew") else {
            return ([], defaultPrefix, "Homebrew is not installed.")
        }
        do {
            let prefixText = try run(brew, ["--prefix"])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let prefix = prefixText.isEmpty
                ? defaultPrefix
                : URL(fileURLWithPath: prefixText, isDirectory: true)
            let formulae = tokens(from: try run(brew, ["list", "--formula"]))
            let casks = tokens(from: try run(brew, ["list", "--cask"]))
            return (packages(formulae: formulae, casks: casks, sizeOf: sizeOf), prefix, nil)
        } catch {
            return ([], defaultPrefix, error.localizedDescription)
        }
    }

    /// Formulae then casks, and within a kind the largest package first.
    static func ranked(_ packages: [HomebrewPackage]) -> [HomebrewPackage] {
        packages.sorted { lhs, rhs in
            if lhs.kind != rhs.kind {
                return lhs.kind == .formula
            }
            if lhs.size != rhs.size { return lhs.size > rhs.size }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }
}

extension HomebrewKind: CaseIterable {}
