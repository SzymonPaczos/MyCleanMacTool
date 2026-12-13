import Foundation

struct RecoveryGroup: Identifiable, Codable {
  let title: String
  let detail: String
  var bytes: Int64 = 0
  var count = 0
  var largest = [Entry]()
  var id: String { title }

  fileprivate mutating func add(_ entry: Entry) {
    bytes += entry.bytes
    count += 1
    largest.append(entry)
    if largest.count >= 60 { trim() }
  }

  fileprivate mutating func trim() {
    largest = Array(
      largest.sorted {
        $0.bytes == $1.bytes ? $0.path < $1.path : $0.bytes > $1.bytes
      }.prefix(30))
  }
}

struct RecoveryEstimate {
  let bytes: Int64
  let groups: [RecoveryGroup]
  let partial: Bool
}

extension Snapshot {
  var recovery: RecoveryEstimate? {
    var roots = [String]()
    var totals = [String: RecoveryGroup]()
    var partial = false
    // Prefer a parent when both it and its descendant were scanned.
    for report in reports.sorted(by: { $0.path.count < $1.path.count }) {
      guard report.hasMeasurement, report.volume == sample.disk, let groups = report.recovery else {
        partial = true
        continue
      }
      let root = AccessScope.normalized(report.path)
      guard !roots.contains(where: { Scanner.overlaps($0, root) }) else {
        partial = true
        continue
      }
      roots.append(root)
      if report.skipped > 0 || !report.comparable || report.excluded?.isEmpty == false {
        partial = true
      }
      for group in groups {
        if var merged = totals[group.id] {
          merged.bytes += group.bytes
          merged.count += group.count
          merged.largest.append(contentsOf: group.largest)
          merged.trim()
          totals[group.id] = merged
        } else {
          totals[group.id] = group
        }
      }
    }
    guard !roots.isEmpty else { return nil }
    let groups = totals.values.sorted {
      $0.bytes == $1.bytes ? $0.title < $1.title : $0.bytes > $1.bytes
    }
    return RecoveryEstimate(
      bytes: groups.reduce(0) { $0 + $1.bytes }, groups: groups, partial: partial)
  }
}

// Only receives metadata already visited in the watch scan. No probes or second file walk.
struct RecoveryIndex {
  static let swiftTitle = Kind.swift.rawValue
  static let npmTitle = Kind.npm.rawValue
  private enum Kind: String {
    case npm = "Pamięć podręczna npm"
    case pip = "Pamięć podręczna pip"
    case yarn = "Pamięć podręczna Yarn"
    case homebrew = "Pobrane pakiety Homebrew"
    case pipTools = "Pamięć podręczna pip-tools"
    case playwright = "Pliki instalacyjne Playwright"
    case gradle = "Pamięć podręczna Gradle"
    case apps = "Pamięć podręczna aplikacji"
    case swift = "Pliki kompilacji Swift"
    case next = "Pamięć podręczna Next.js"
    case xcode = "Pliki kompilacji Xcode"

    var detail: String {
      switch self {
      case .yarn:
        return
          "Yarn Plug’n’Play może używać archiwów bezpośrednio. Bez nich część projektów przestanie działać do czasu przywrócenia lub ponownej instalacji."
      case .npm, .pip:
        return "Kolejna instalacja może wymagać pobrania pakietów z sieci."
      case .homebrew:
        return
          "Wliczamy wybrane archiwa w downloads. Homebrew może pobrać je ponownie przy instalacji."
      case .pipTools:
        return
          "Wliczamy pamięć zależności i pobrane pakiety. Kolejne uruchomienie pip-compile może wymagać dostępu do sieci."
      case .playwright:
        return
          "Wliczamy wybrane składniki instalacji przeglądarek testowych i FFmpeg. Przed kolejnym testem może być konieczna ponowna instalacja przez Playwright. Pomijamy profile i sesje."
      case .gradle:
        return "Gradle może ponownie pobierać zależności i dłużej budować projekty."
      case .apps:
        return "Aplikacje mogą uruchamiać się wolniej i ponownie pobierać zasoby."
      case .swift:
        return
          "Wliczamy tylko rozpoznane pliki kompilacji w debug i release wewnątrz .build. SwiftPM będzie musiał ponownie skompilować projekt."
      case .next:
        return "Next.js może ponownie przetwarzać obrazy, dane i kod aplikacji."
      case .xcode:
        return
          "Wliczamy tylko wybrane katalogi kompilacji i indeksów w DerivedData. Xcode może ponownie indeksować kod i kompilować projekty."
      }
    }
  }

  private enum Mode {
    case outside, blocked, counting, swiftBuild, swiftTarget, swiftOutputs, derived, xcodeProject
    case homebrew, pipTools, pipPackages, browserCache, browserRevision, browserFiles
  }

  private struct Frame {
    var mode: Mode = .outside
    var source: Kind?
    var startBytes: Int64 = 0
    var startFiles = 0
    var repository = false
    var installed = false
    var swiftManifest = false
    var nodeManifest = false
    var swiftBuild: Entry?
    var nextCache: Entry?
  }

  private let home: String
  private let caches: Bool
  private let developer: Bool
  private var frames = [Frame]()
  private var totals = [Kind: RecoveryGroup]()
  private var bytes: Int64 = 0
  private var files = 0

  init(_ scope: AccessScope) {
    home = scope.home
    caches = scope.enabled.contains(.caches)
    developer = scope.enabled.contains(.developer)
  }

  private static let forbidden: Set<String> = [
    ".git", "node_modules", ".venv", ".Trash", ".Trashes", "SourcePackages",
    "com.docker.docker", "CloudStorage", "Mobile Documents", "Backups.backupdb",
    "ms-playwright-mcp", "com.apple.Safari", "com.apple.Safari.WebApp", "com.google.Chrome",
    "org.mozilla.firefox",
  ]

  private static let apps: Set<String> = [
    "com.apple.dt.Xcode", "com.microsoft.VSCode",
  ]

  // Match download conventions, never arbitrary documents under a cache root.
  // Homebrew/brew docs/Tips-and-Tricks.md and pypa/pip-tools piptools/cache.py.
  private static let brewArchive = #/[0-9a-f]{64}--.+\.(?:tar\.(?:gz|bz2|xz|zst)|tgz|zip|dmg|pkg)/#
  private static let depCache = #/depcache-(?:cp|pp|ip|jy)[0-9]+\.[0-9]+\.json/#
  private static let pythonArchive = #/.+-[0-9][^/]*\.(?:whl|tar\.gz)/#

  // microsoft/playwright packages/playwright-core/src/server/registry/index.ts
  // Persistent MCP profiles can live beside installations. Never match mcp-*.
  private static let browserRevision =
    #/(?:chromium|chromium_headless_shell|firefox|ffmpeg)-[0-9]+/#
  private static let browserFiles: Set<String> = [
    "Google Chrome for Testing", "Google Chrome for Testing Framework", "Chromium",
    "Chromium Framework", "chrome-headless-shell", "headless_shell", "firefox", "XUL",
    "libmozglue.dylib", "omni.ja", "resources.pak", "icudtl.dat", "libEGL.dylib", "libGLESv2.dylib",
  ]

  private func browserRoot(_ name: String, path: UnsafePointer<CChar>) -> Mode? {
    let prefix = home + "/Library/Caches/ms-playwright"
    let full = String(cString: path)
    if full == prefix { return caches ? .browserCache : .blocked }
    guard full.hasPrefix(prefix + "/") else { return nil }
    return caches && full == prefix + "/" + name && name.wholeMatch(of: Self.browserRevision) != nil
      ? .browserRevision : .blocked
  }

  static let swiftSuffixes: Set<String> = [
    ".o", ".dia", ".swiftdeps", ".swiftmodule", ".swiftdoc", ".swiftsourceinfo",
    ".swiftconstvalues", ".pcm", ".pch", ".bc",
  ]

  private func source(_ depth: Int, name: String, path: UnsafePointer<CChar>) -> Kind? {
    switch name {
    case "downloads":
      return caches && String(cString: path) == home + "/Library/Caches/Homebrew/downloads"
        ? .homebrew : nil
    case "pip-tools":
      return caches && String(cString: path) == home + "/Library/Caches/pip-tools" ? .pipTools : nil
    case "_cacache":
      return String(cString: path) == home + "/.npm/_cacache" ? .npm : nil
    case "caches":
      return String(cString: path) == home + "/.gradle/caches" ? .gradle : nil
    case "pip", "yarn", "Yarn":
      let full = String(cString: path)
      if full == home + "/.cache/" + name || (caches && full == home + "/Library/Caches/" + name) {
        return name == "pip" ? .pip : .yarn
      }
    case "cache":
      let full = String(cString: path)
      if full == home + "/.yarn/berry/cache" { return .yarn }
      if depth >= 2 && full.hasSuffix("/.next/cache") { return .next }
    case "DerivedData":
      if developer && String(cString: path) == home + "/Library/Developer/Xcode/DerivedData" {
        return .xcode
      }
    case ".build":
      return depth >= 1 ? .swift : nil
    default:
      if caches, name.hasPrefix("com.") || name.hasPrefix("org."), Self.apps.contains(name),
        String(cString: path) == home + "/Library/Caches/" + name
      {
        return .apps
      }
    }
    return nil
  }

  mutating func enter(_ depth: Int, name: String, path: UnsafePointer<CChar>) {
    var frame = Frame(startBytes: bytes, startFiles: files)
    let parent = depth == 0 ? Mode.outside : frames[depth - 1].mode
    if parent == .blocked || Self.forbidden.contains(name)
      || (depth == 0
        && String(cString: path).split(separator: "/").contains {
          Self.forbidden.contains(String($0))
        })
    {
      frame.mode = .blocked
    } else {
      switch parent {
      case .outside:
        if depth == 0 || name == "ms-playwright",
          let mode = browserRoot(name, path: path)
        {
          frame.mode = mode
          if mode == .browserRevision { frame.source = .playwright }
          break
        }
        frame.source = source(depth, name: name, path: path)
        switch frame.source {
        case .homebrew: frame.mode = .homebrew
        case .pipTools: frame.mode = .pipTools
        case .swift: frame.mode = .swiftBuild
        case .xcode: frame.mode = .derived
        case .none: break
        default: frame.mode = .counting
        }
      case .homebrew: frame.mode = .blocked
      case .pipTools: frame.mode = name == "pkgs" ? .pipPackages : .blocked
      case .pipPackages:
        frame.mode =
          (name.count == 2 || name.count == 50) && name.allSatisfy(\.isHexDigit)
          ? .pipPackages : .blocked
      case .browserCache:
        if name.wholeMatch(of: Self.browserRevision) != nil {
          frame.mode = .browserRevision
          frame.source = .playwright
        } else {
          frame.mode = .blocked
        }
      case .browserRevision:
        switch name {
        case "chrome-mac", "chrome-mac-arm64", "chrome-mac-x64", "chrome-headless-shell-mac-arm64",
          "chrome-headless-shell-mac-x64", "chrome-mac-headless-shell", "firefox":
          frame.mode = .browserFiles
        default: frame.mode = .blocked
        }
      case .browserFiles:
        frame.mode =
          name == "Default" || name == "User Data" || name.hasPrefix("Profile ")
          ? .blocked : .browserFiles
      case .swiftBuild, .swiftTarget:
        // Exclude dependency checkouts, editable sources and repositories.
        if name == "debug" || name == "release" {
          frame.mode = .swiftOutputs
        } else if parent == .swiftBuild
          && (name.hasPrefix("arm64-apple-") || name.hasPrefix("x86_64-apple-"))
        {
          frame.mode = .swiftTarget
        } else {
          frame.mode = .blocked
        }
      case .derived:
        switch name {
        case "ModuleCache.noindex", "SDKStatCaches.noindex", "CompilationCache.noindex",
          "SymbolCache.noindex":
          frame.mode = .counting
        default: frame.mode = .xcodeProject
        }
      case .xcodeProject:
        frame.mode = name == "Build" || name == "Index.noindex" ? .counting : .blocked
      case .counting, .swiftOutputs: frame.mode = parent
      case .blocked: break
      }
    }
    if depth < frames.count { frames[depth] = frame } else { frames.append(frame) }
  }

  mutating func markRepository(_ depth: Int) {
    guard depth > 0 else { return }
    frames[depth - 1].repository = true
  }

  mutating func file(_ depth: Int, name: UnsafePointer<CChar>, bytes size: Int64) {
    guard depth > 0 else { return }
    let parent = depth - 1
    switch frames[parent].mode {
    case .homebrew:
      guard String(cString: name).wholeMatch(of: Self.brewArchive) != nil else { return }
    case .pipTools:
      guard String(cString: name).wholeMatch(of: Self.depCache) != nil else { return }
    case .pipPackages:
      guard String(cString: name).wholeMatch(of: Self.pythonArchive) != nil else { return }
    case .browserRevision:
      if strcmp(name, "INSTALLATION_COMPLETE") == 0 { frames[parent].installed = true }
      guard strcmp(name, "ffmpeg-mac") == 0 else { return }
    case .browserFiles:
      guard Self.browserFiles.contains(String(cString: name)) else { return }
    case .outside:
      if name.pointee == 80 && strcmp(name, "Package.swift") == 0 {
        frames[parent].swiftManifest = true
      }
      if name.pointee == 112 && strcmp(name, "package.json") == 0 {
        frames[parent].nodeManifest = true
      }
      return
    case .swiftOutputs:
      guard let suffix = strrchr(name, 46), Self.swiftSuffixes.contains(String(cString: suffix))
      else { return }
      fallthrough
    case .counting:
      break
    default: return
    }
    guard size > 0, strcasecmp(name, ".git") != 0,
      strcasecmp(name, "Docker.raw") != 0, strcasecmp(name, "Docker.qcow2") != 0
    else { return }
    bytes += size
    files += 1
  }

  mutating func leave(_ depth: Int, path: UnsafePointer<CChar>) {
    let frame = frames[depth]
    // A Git marker may appear last. Discard its entire subtree inside a candidate.
    // Outside candidates a project may itself be a worktree with its own build outputs.
    if frame.repository && frame.mode != .outside
      || (frame.mode == .browserRevision && !frame.installed)
    {
      bytes = frame.startBytes
      files = frame.startFiles
      return
    }
    // A manifest may be enumerated after the cache. Validate both at project exit.
    if frame.swiftManifest, let entry = frame.swiftBuild { add(entry, .swift) }
    if frame.nodeManifest, let entry = frame.nextCache { add(entry, .next) }
    guard let kind = frame.source, bytes > frame.startBytes else { return }
    let entry = Entry(
      path: String(cString: path), bytes: bytes - frame.startBytes, files: files - frame.startFiles)
    switch kind {
    case .swift: frames[depth - 1].swiftBuild = entry
    case .next: frames[depth - 2].nextCache = entry
    default: add(entry, kind)
    }
  }

  private mutating func add(_ entry: Entry, _ kind: Kind) {
    totals[kind, default: RecoveryGroup(title: kind.rawValue, detail: kind.detail)].add(entry)
  }

  func result() -> [RecoveryGroup] {
    totals.values.map {
      var group = $0
      group.trim()
      return group
    }.sorted { $0.title < $1.title }
  }
}
