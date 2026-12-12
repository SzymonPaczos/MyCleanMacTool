import AppKit
import Foundation
import Photos

enum Area: String, CaseIterable, Identifiable {
  case downloads = "Downloads"
  case desktop = "Desktop"
  case documents = "Documents"
  case pictures = "Pictures"
  case movies = "Movies"
  case music = "Music"
  case trash = ".Trash"
  case docker = "Library/Containers/com.docker.docker"
  case developer = "Library/Developer"
  case caches = "Library/Caches"
  case logs = "Library/Logs"
  case cloud = "Library/CloudStorage"
  case icloud = "Library/Mobile Documents"
  case library = "Library"
  var id: String { rawValue }
  var title: String {
    switch self {
    case .downloads: "Pobrane"
    case .desktop: "Biurko"
    case .documents: "Dokumenty"
    case .pictures: "Obrazy"
    case .movies: "Filmy"
    case .music: "Muzyka"
    case .trash: "Kosz"
    case .docker: "Docker Desktop"
    case .developer: "Narzędzia Apple"
    case .caches: "Pamięć podręczna"
    case .logs: "Dzienniki aplikacji"
    case .cloud: "Dostawcy chmur"
    case .icloud: "iCloud Drive"
    case .library: "Dane aplikacji"
    }
  }
  var icon: String {
    switch self {
    case .downloads: "arrow.down.circle"
    case .desktop: "desktopcomputer"
    case .documents: "doc"
    case .pictures: "photo"
    case .movies: "film"
    case .music: "music.note"
    case .trash: "trash"
    case .docker: "shippingbox"
    case .developer: "hammer"
    case .caches: "archivebox"
    case .logs: "list.bullet.rectangle"
    case .cloud, .icloud: "icloud"
    case .library: "externaldrive"
    }
  }
  var reason: String {
    switch self {
    case .downloads: "Pobierane pliki, archiwa i instalatory."
    case .desktop: "Pliki i projekty na Biurku."
    case .documents: "Rozmiar dokumentów i katalogów roboczych."
    case .pictures: "Pliki obrazów. Bibliotekę Zdjęć sprawdzisz osobno."
    case .movies: "Nagrania, eksporty i projekty wideo."
    case .music: "Pliki audio i lokalne biblioteki muzyczne."
    case .trash: "Pliki, które nadal zajmują miejsce. Bez opróżniania."
    case .docker: "Obraz maszyny Docker Desktop. Wymaga dostępu do danych tej aplikacji."
    case .developer: "Xcode, symulatory, DerivedData i pamięć narzędzi programistycznych."
    case .caches:
      "Pliki tymczasowe. Odczyt podfolderów może wywołać dodatkowe pytania systemu o multimedia."
    case .logs: "Lokalne pliki dzienników. Mierzymy ich rozmiary bez czytania treści."
    case .cloud: "Lokalne kopie u dostawców chmur. Pomijamy dane oznaczone jako zdalne."
    case .icloud: "Dane iCloud zapisane lokalnie na tym Macu."
    case .library:
      "Pozostałe ~/Library, w tym kontenery aplikacji. Test odczytu ~/Library/Mail. Kolejne aplikacje mogą wymagać osobnej zgody."
    }
  }
  func path(in home: String) -> String { home + "/" + rawValue }
  func probe(in home: String) -> String {
    path(in: home) + (self == .library ? "/Mail" : self == .docker ? "/Data/vms" : "")
  }
}

enum ReadStatus: String {
  case unknown = "Do sprawdzenia"
  case reading = "Sprawdzam…"
  case enabled = "Odczyt działa"
  case denied = "Brak dostępu"
  case missing = "Brak folderu"
  case skipped = "Pominięto"
  case unavailable = "Niedostępny"

  static func check(_ path: String) -> Self {
    // Listing a protected directory may prompt. Only run this after an explicit user action.
    guard let dir = opendir(path) else { return error(errno) }
    defer { closedir(dir) }
    errno = 0
    if readdir(dir) == nil && errno != 0 { return error(errno) }
    return .enabled
  }
  static func error(_ code: Int32) -> Self {
    switch code {
    case EPERM, EACCES: .denied
    case ENOENT, ENOTDIR: .missing
    default: .unavailable
    }
  }
}

struct AccessScope {
  let home: String
  var enabled: Set<Area>
  var key: String { enabled.map(\.rawValue).sorted().joined(separator: "|") }

  // Check before descending. Standard developer folders remain monitored without a wizard.
  func excluded(_ path: String) -> Area? {
    guard path.hasPrefix(home + "/") else { return nil }
    let relative = String(path.dropFirst(home.count + 1))
    let lower = relative.lowercased()
    if lower == "library" {
      return enabled.contains { $0.rawValue.hasPrefix("Library") } ? nil : .library
    }
    if lower == "library/containers" && enabled.contains(.docker) { return nil }
    for area in Area.allCases {
      let key = area.rawValue.lowercased()
      if lower == key || lower.hasPrefix(key + "/") { return enabled.contains(area) ? nil : area }
    }
    return nil
  }
}

@MainActor
final class AccessCenter: ObservableObject {
  @Published private(set) var states = [Area: ReadStatus]()
  @Published var photos = PHPhotoLibrary.authorizationStatus(for: .readWrite)
  @Published var photoCount: Int?
  @Published var checking: Area?
  @Published var external: String?
  @Published var diskOK = false
  @Published var evidence = Set<Area>()
  @Published private(set) var checked = [String: Date]()
  var pending: Area?
  let prefs: UserDefaults
  let home: String
  let key = "accessChoices.v3"
  init(prefs: UserDefaults, home: String) {
    self.prefs = prefs
    self.home = home
    let saved = prefs.dictionary(forKey: key) as? [String: String] ?? [:]
    checked = prefs.dictionary(forKey: "accessTimes.v3") as? [String: Date] ?? [:]
    for area in Area.allCases {
      states[area] = saved[area.rawValue].flatMap(ReadStatus.init(rawValue:)) ?? .unknown
    }
    refresh()
  }
  var scope: AccessScope {
    AccessScope(home: home, enabled: Set(Area.allCases.filter { states[$0] == .enabled }))
  }
  func refresh() {
    photos = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    if photos != .authorized && photos != .limited { photoCount = nil }
    diskOK = (try? Sample.measure()) != nil
  }
  func updateEvidence(_ reports: [Report]) {
    let visible = reports.flatMap(\.entries)
    evidence = Set(
      Area.allCases.filter { area in
        area != .library && visible.contains { $0.path == area.path(in: home) && $0.files > 0 }
      })
  }
  func set(_ state: ReadStatus, for area: Area) {
    states[area] = state
    checked[area.rawValue] = state == .skipped || state == .unknown ? nil : Date()
    prefs.set(checked, forKey: "accessTimes.v3")
    prefs.set(
      Dictionary(uniqueKeysWithValues: states.map { ($0.key.rawValue, $0.value.rawValue) }),
      forKey: key)
  }
  func check(_ area: Area) async {
    guard checking == nil else { return }
    checking = area
    let path = area.probe(in: home)
    let status = await Task.detached(priority: .userInitiated) { ReadStatus.check(path) }.value
    set(status, for: area)
    checking = nil
  }
  func privacy(_ pane: String, retry: Area? = nil) {
    pending = retry
    if let url = URL(
      string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane)
    {
      NSWorkspace.shared.open(url)
    }
  }
  func countPhotos() async {
    if photos == .notDetermined {
      photos = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }
    guard photos == .authorized || photos == .limited else { return }
    photoCount = await Task.detached(priority: .userInitiated) {
      PHAsset.fetchAssets(with: .image, options: nil).count
    }.value
  }
}
