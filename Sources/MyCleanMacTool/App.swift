import CoreText
import SwiftUI

extension Color {
  init(_ rgb: Int) {
    self.init(
      red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
      blue: Double(rgb & 255) / 255)
  }

  static func adaptive(_ light: Int, _ dark: Int) -> Color {
    Color(
      nsColor: NSColor(name: nil) { appearance in
        let rgb = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        return NSColor(
          srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
          blue: CGFloat(rgb & 255) / 255, alpha: 1)
      })
  }
  static let canvas = adaptive(0xFFFFFF, 0x050305)
  static let side = CarePalette.sidebar
  static let panel = adaptive(0xFFFFFF, 0x12141E)
  static let elevated = CarePalette.tile
  static let ink = CarePalette.ink
  static let sub = CarePalette.secondary
  static let muted = adaptive(0x636370, 0xA6ACBC)
  static let actionTint = CarePalette.blue
  static let sky = adaptive(0x176B84, 0x77D4EA)
  static let amber = adaptive(0x974200, 0xFFC379)
  static let good = adaptive(0x1E6B34, 0x78DB97)
  static let edge = CarePalette.line
  static let selectedRow = adaptive(0xD6E4F9, 0x243E64)
  static let selectedText = adaptive(0x0A3F86, 0xC4DEFF)
  static let notice = adaptive(0xE8F0FC, 0x1D324E)
}
func face(_ size: CGFloat = 14, _ weight: Font.Weight = .regular) -> Font {
  .custom("Inter", fixedSize: size).weight(weight)
}
func decimal(_ n: Double, _ digits: Int = 1) -> String {
  String(format: "%.*f", digits, n).replacingOccurrences(of: ".", with: ",")
}
func bytes(_ n: Int64, signed: Bool = false) -> String {
  let v = abs(Double(n))
  let order = min(4, max(0, Int(log10(max(1, v)) / 3)))
  let prefix = n < 0 ? "−" : (signed && n > 0 ? "+" : "")
  return prefix + decimal(v / pow(1000, Double(order)), order == 0 ? 0 : 1) + " "
    + ["B", "KB", "MB", "GB", "TB"][order]
}
func delta(_ n: Int64?) -> String { n.map { bytes($0, signed: true) } ?? "—" }
func countLabel(_ count: Int) -> String {
  let ending =
    count == 1
    ? "pomiar"
    : ((2...4).contains(count % 10) && !(12...14).contains(count % 100) ? "pomiary" : "pomiarów")
  return "\(count) \(ending)"
}
func stamp(_ s: Sample) -> String {
  s.date.formatted(
    .dateTime.day().month(.twoDigits).hour().minute().second().locale(Locale(identifier: "pl_PL")))
}
func short(_ path: String) -> String { (path as NSString).abbreviatingWithTildeInPath }

extension View {
  func box(_ tint: Color = .panel, radius: CGFloat = 12) -> some View {
    background(tint, in: RoundedRectangle(cornerRadius: radius))
      .overlay(
        RoundedRectangle(cornerRadius: radius).strokeBorder(Color.edge).allowsHitTesting(false))
  }
  func small() -> some View { font(face(12)).foregroundStyle(Color.sub) }
  func captionStyle() -> some View {
    font(face(10, .semibold)).tracking(1).textCase(.uppercase).foregroundStyle(Color.sub)
  }
}
struct Action: ButtonStyle {
  var prominent = false
  @Environment(\.isEnabled) private var enabled
  @State private var hovered = false

  func makeBody(configuration: Configuration) -> some View {
    let destructive = configuration.role == .destructive
    let tint = destructive ? Color.adaptive(0xAF2525, 0xFFA3A0) : CarePalette.blue
    let accent = hovered && enabled && !destructive ? Color.adaptive(0x1D4ED8, 0xA1C1FF) : tint
    let ink = prominent ? Color.adaptive(0xFFFFFF, 0x0C1731) : destructive ? tint : CarePalette.ink
    let fill = prominent ? accent : hovered && enabled ? CarePalette.hover : Color.clear
    configuration.label.font(face(13, .medium)).foregroundStyle(ink)
      .padding(.horizontal, prominent ? 17 : 14).frame(minHeight: 34)
      .background(fill, in: Capsule())
      .overlay(Capsule(style: .circular).strokeBorder(prominent ? .clear : CarePalette.line))
      .contentShape(Capsule()).onHover { hovered = $0 }
      .opacity(enabled ? (configuration.isPressed ? 0.78 : 1) : 0.52)
  }
}
struct Panel<Content: View>: View {
  let title: String, icon: String
  @ViewBuilder let content: () -> Content
  init(_ title: String, _ icon: String, @ViewBuilder content: @escaping () -> Content) {
    self.title = title
    self.icon = icon
    self.content = content
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      CarePalette.line.frame(height: 1)
      HStack(spacing: 9) {
        Image(systemName: icon).foregroundStyle(CarePalette.blue)
          .frame(width: 28, height: 28).background(
            CarePalette.tile, in: RoundedRectangle(cornerRadius: 8)
          )
          .accessibilityHidden(true)
        Text(title).font(face(16, .semibold)).foregroundStyle(CarePalette.ink)
          .accessibilityAddTraits(.isHeader)
      }
      content()
    }.frame(maxWidth: .infinity, alignment: .topLeading)
  }
}
struct Heading: View {
  var title: String, detail: String
  init(_ title: String, _ detail: String) {
    self.title = title
    self.detail = detail
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title).font(face(24, .bold)).tracking(-0.6).accessibilityAddTraits(.isHeader)
      Text(detail).font(face(14)).foregroundStyle(Color.sub).fixedSize(
        horizontal: false, vertical: true)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
enum Page: String, CaseIterable {
  case overview = "Auto Care"
  case usage = "Zajętość dysku"
  case development = "Projekty"
  case archive = "Archiwum"
  case folders = "Eksplorator folderów"
  case startup = "Autostart"
  case monitor = "Monitoring"
  case diagnostics = "Diagnostyka"
  case access = "Dostępy"
  case settings = "Ustawienia"
  // Group destinations by task while preserving direct access to every existing view.
  static let sections: [(title: String, pages: [Page])] = [
    ("Dysk", [.overview, .usage, .folders, .development]),
    ("Narzędzia", [.archive, .startup]),
    ("System", [.monitor, .diagnostics, .access, .settings]),
  ]
  var icon: String {
    switch self {
    case .overview: "sparkles"
    case .usage: "chart.xyaxis.line"
    case .startup: "clock.arrow.circlepath"
    case .monitor: "waveform.path.ecg"
    case .development: "chevron.left.forwardslash.chevron.right"
    case .folders: "folder"
    case .diagnostics: "stethoscope"
    case .archive: "externaldrive"
    case .access: "hand.raised"
    case .settings: "slider.horizontal.3"
    }
  }
}

private struct ActivePageKey: FocusedValueKey {
  typealias Value = Binding<Page>
}

extension FocusedValues {
  fileprivate var activePage: Binding<Page>? {
    get { self[ActivePageKey.self] }
    set { self[ActivePageKey.self] = newValue }
  }
}

private struct NavigationCommands: Commands {
  @FocusedBinding(\.activePage) private var page
  let refresh: () -> Void
  var body: some Commands {
    CommandGroup(replacing: .appSettings) {
      Button("Ustawienia…") { page = .settings }.keyboardShortcut(",").disabled(page == nil)
    }
    CommandGroup(after: .sidebar) {
      Divider()
      ForEach(Page.sections, id: \.title) { section in
        ForEach(section.pages, id: \.self) { item in
          Button(item.rawValue) { page = item }.disabled(page == nil)
        }
        Divider()
      }
      if page != .startup {
        Button("Odśwież pomiar dysku", action: refresh).keyboardShortcut("r").disabled(page == nil)
      }
    }
  }
}

@main
struct MyClean: App {
  @StateObject private var model = Monitor()
  @Environment(\.openWindow) private var openWindow
  init() {
    if let url = Bundle.main.url(forResource: "Inter", withExtension: "ttf") {
      CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
  }
  var body: some Scene {
    Window("MyCleanMacTool", id: "main") {
      Shell().environmentObject(model)
        .environment(\.locale, Locale(identifier: "pl_PL"))
    }.defaultSize(width: 1210, height: 820).windowStyle(.hiddenTitleBar)
      .commands {
        NavigationCommands { model.tick() }
        CommandGroup(replacing: .newItem) {
          Button("Pokaż okno") { openWindow(id: "main") }.keyboardShortcut("1")
        }
      }
    MenuBarExtra {
      if let sample = model.live {
        Text("Wolne \(bytes(sample.free)) z \(bytes(sample.total))")
        Text("Odczyt • \(stamp(sample))")
      }
      Button("Otwórz MyCleanMacTool") {
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: "main")
      }
      if model.configured {
        Button(model.recording ? "Wstrzymaj monitoring" : "Wznów monitoring") {
          model.setRecording(!model.recording)
        }
        Button("Odśwież pomiar") { model.tick() }
      }
      Divider()
      Button("Zakończ") { NSApp.terminate(nil) }.keyboardShortcut("q")
    } label: {
      Image(systemName: "internaldrive")
      if model.recording, let live = model.live { Text("\(Int(live.percent.rounded()))%") }
    }
  }
}

struct Shell: View {
  @EnvironmentObject var m: Monitor
  @AppStorage("reviewedAccessV3") private var reviewed = false
  @State var page = UserDefaults.standard.bool(forKey: "reviewedAccessV3") ? Page.overview : .access
  @State var hours = 24
  @State var setup = false
  var startupFixture: StartupCatalog? = nil
  @AppStorage("sidebarHidden") private var sidebarHidden = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @State private var selection: CareSelection?
  var body: some View {
    Group {
      if !m.configured || setup {
        Setup { archive in
          setup = false
          page = archive ? .archive : .overview
        }.padding(.top, 40)
      } else {
        HStack(spacing: 0) {
          if !sidebarHidden {
            sidebar
            Divider()
          }
          VStack(spacing: 0) {
            topBar
            Divider()
            if page == .startup {
              StartupScreen(prefs: m.prefs, fixture: startupFixture)
            } else if page == .overview && m.careStage == .scanning {
              CareScanView(
                folder: m.scanFolder, background: !m.recoveryScanning,
                previous: m.snapshots.last?.recovery, stopping: m.stoppingScan,
                cancel: m.cancelRecovery, reduceMotion: reduceMotion || scenePhase == .background)
            } else {
              content
            }
          }.background(Color.canvas)
        }
        .focusedSceneValue(\.activePage, $page)
      }
    }.frame(minWidth: 1050, minHeight: 660).background(Color.canvas).ignoresSafeArea(
      .container, edges: .top
    )
    .foregroundStyle(Color.ink).font(face()).tint(.actionTint).buttonStyle(Action())
    .onChange(of: m.recoveryScanning) { _, scanning in
      if scanning { selection = nil }
    }
    .onChange(of: page) { old, _ in
      if old == .access { reviewed = true }
      selection = nil
    }
    .alert(
      "MyCleanMacTool",
      isPresented: Binding(get: { m.message != nil }, set: { if !$0 { m.message = nil } })
    ) {
      Button("OK") { m.message = nil }
    } message: {
      Text(m.message ?? "")
    }
  }

  private var content: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 22) {
        if let error = m.storageError ?? m.lastError {
          Text(error).foregroundStyle(Color.amber)
            .padding(.horizontal, page == .overview ? 32 : 0)
        }
        switch page {
        case .overview:
          RecoveryScreen(page: $page, selection: $selection)
          AccessReminder(access: m.access, page: $page).padding(.horizontal, 32)
        case .usage:
          Dashboard(hours: $hours, page: $page)
        case .startup: EmptyView()  // The two panes scroll independently outside this ScrollView.
        case .monitor: TimelineViewScreen(hours: $hours)
        case .development: DevScreen(page: $page)
        case .folders: Browser()
        case .diagnostics: Diagnostics(page: $page)
        case .archive: ArchiveScreen(page: $page)
        case .access: AccessScreen(access: m.access, page: $page)
        case .settings: Preferences(setup: $setup)
        }

      }.padding(.horizontal, page == .overview ? 0 : 36)
        .padding(.vertical, page == .overview ? 0 : 28)
    }.id(page).frame(maxWidth: .infinity)
      .disabled(selection != nil)
      .accessibilityHidden(selection != nil)
      .overlay(alignment: .trailing) {
        if let selection, page == .overview, let result = m.snapshots.last?.recovery {
          Color.black.opacity(0.25).onTapGesture { self.selection = nil }.accessibilityHidden(true)
          AutoCareInspector(
            groups: result.groups.filter {
              selection.category == nil || selection.category == $0.id
            },
            category: selection.category,
            partial: result.partial, previous: m.recoveryError != nil || m.recoveryScanning,
            close: { self.selection = nil }
          ).frame(width: 398).shadow(color: .black.opacity(0.12), radius: 16)
        }
      }
  }

  private var topBar: some View {
    HStack(spacing: 10) {
      Button {
        sidebarHidden.toggle()
      } label: {
        Image(systemName: "sidebar.left").frame(width: 26, height: 26)
          .contentShape(Rectangle())
      }.buttonStyle(.plain)
        .help(sidebarHidden ? "Pokaż pasek boczny" : "Ukryj pasek boczny")
        .accessibilityLabel(sidebarHidden ? "Pokaż pasek boczny" : "Ukryj pasek boczny")
        .keyboardShortcut("s", modifiers: [.control, .command])
      Text(page.rawValue).font(face(14, .semibold)).fixedSize()
      if page == .overview, let snap = m.snapshots.last, snap.recovery != nil,
        m.running == nil && m.recoveryError == nil || m.recoveryScanning
      {
        Text(
          (m.recoveryScanning ? "Poprzedni skan · " : "Skan · ")
            + snap.sample.date.formatted(
              .dateTime.day().month().hour().minute().locale(Locale(identifier: "pl_PL")))
        )
        .font(face(12.5)).foregroundStyle(CarePalette.secondary)
      }
      Spacer(minLength: 8)
      if let job = m.running, !(page == .overview && m.careStage == .scanning) {
        activity(job)
      } else if page == .overview || page == .startup {
        Label(
          page == .overview ? "Tylko odczyt" : "Bez zmian w systemie",
          systemImage: "checkmark.shield"
        )
        .font(face(11, .medium)).foregroundStyle(Color.adaptive(0x047857, 0x80E7C3))
        .padding(.horizontal, 10).padding(.vertical, 4)
        .background(Color.adaptive(0xD1FAE5, 0x113B34), in: Capsule())
        .help(
          page == .overview ? "Skan nie zmienia plików." : "Nazwy są zapisywane tylko w aplikacji.")
      } else if page == .usage || page == .diagnostics {
        Label(
          m.recording ? "Monitoring aktywny" : "Monitoring wstrzymany",
          systemImage: m.recording ? "waveform.path.ecg" : "pause.circle"
        )
        .font(face(12)).foregroundStyle(CarePalette.secondary)
      }
    }.padding(.leading, sidebarHidden ? 94 : 22).padding(.trailing, 28).frame(height: 52)
  }

  @ViewBuilder private func activity(_ job: Job) -> some View {
    let target: Page = job == .watch ? .overview : job == .archive ? .archive : .folders
    let title = job == .watch ? "Skan w tle" : job == .archive ? "Analiza archiwum" : "Skan folderu"
    HStack(spacing: 8) {
      if !reduceMotion {
        ProgressView().controlSize(.small).accessibilityHidden(true)
      }
      if target == page || m.stoppingScan {
        Text(m.stoppingScan ? "Zatrzymywanie…" : title).fixedSize()
      } else {
        Button(title) {
          page = target
          if job == .watch { m.scanForRecovery() }
        }.buttonStyle(.link).foregroundStyle(CarePalette.blue).fixedSize().help(
          "Pokaż trwające zadanie")
      }
      if !m.stoppingScan, let detail = job == .watch ? m.scanFolder : m.progress {
        Text(verbatim: detail).lineLimit(1).truncationMode(.middle)
      }
      Button("Anuluj") {
        if job == .watch { m.cancelRecovery() } else { m.cancel() }
      }.buttonStyle(.plain)
        .foregroundStyle(Color.actionTint).fixedSize().disabled(m.stoppingScan)
        .help("Anuluj trwający skan")
    }.font(face(12.5)).foregroundStyle(CarePalette.secondary)
  }

  private var sidebar: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 10) {
        Image(systemName: "sparkle").font(.system(size: 16, weight: .medium)).foregroundStyle(
          .white
        )
        .frame(width: 28, height: 28).background(
          Color(0x2563EB), in: RoundedRectangle(cornerRadius: 8)
        ).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 1) {
          Text("MyCleanMacTool").font(face(13, .bold)).tracking(-0.3)
          Text("macOS " + String(ProcessInfo.processInfo.operatingSystemVersion.majorVersion))
            .font(face(11)).foregroundStyle(CarePalette.secondary)
        }
      }.padding(.horizontal, 8).padding(.bottom, 15)
      ScrollView {
        VStack(alignment: .leading, spacing: 2) {
          ForEach(Page.sections, id: \.title) { section in
            Text(section.title).font(face(10, .semibold)).tracking(0.6).textCase(.uppercase)
              .foregroundStyle(CarePalette.secondary).padding(.horizontal, 10)
              .padding(.top, section.pages.first == .overview ? 0 : 10).padding(.bottom, 2)
              .accessibilityAddTraits(.isHeader)
            ForEach(section.pages, id: \.self) { item in
              NavigationItem(item: item, page: $page)
            }
          }
        }.padding(.horizontal, 2)
      }.scrollBounceBehavior(.basedOnSize)
      Spacer(minLength: 4)
      if let sample = m.live {
        Divider()
        Button {
          page = .usage
        } label: {
          VStack(spacing: 6) {
            HStack {
              Text(
                "Dysk · " + sample.percent.formatted(.number.precision(.fractionLength(0))) + "%"
              )
              .font(face(11, .semibold))
              Spacer()
              Text("Wolne " + bytes(sample.free)).font(face(11)).monospacedDigit()
                .foregroundStyle(CarePalette.secondary)
            }
            GeometryReader { geo in
              Capsule().fill(CarePalette.line)
                .overlay(alignment: .leading) {
                  Capsule().fill(CarePalette.blue)
                    .frame(width: geo.size.width * min(1, max(0, sample.percent / 100)))
                }
            }.frame(height: 5)
          }.contentShape(Rectangle())
        }.buttonStyle(.plain).padding(.top, 10).padding(.horizontal, 10)
          .accessibilityLabel("Zajętość dysku")
          .accessibilityValue(
            "\(Int(sample.percent.rounded())) procent, wolne \(bytes(sample.free))"
          )
          .help("Pokaż zmiany zajętości dysku · " + stamp(sample))
      }
    }.padding(.horizontal, 12).padding(.top, 46).padding(.bottom, 18)
      .frame(width: 224).background(CarePalette.sidebar)
  }
}

private struct NavigationItem: View {
  let item: Page
  @Binding var page: Page
  @State private var hovered = false

  var body: some View {
    let active = page == item
    let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
    Button {
      page = item
    } label: {
      HStack(spacing: 10) {
        Image(systemName: item.icon).font(.system(size: 16)).frame(width: 16)
        Text(item.rawValue).font(face(13, .medium))
        Spacer()

      }.foregroundStyle(
        active ? CarePalette.blue : (hovered ? CarePalette.ink : CarePalette.secondary)
      )
      .padding(.horizontal, 10).frame(height: 34)
      .background(
        active ? Color.adaptive(0xFFFFFF, 0x292E41) : (hovered ? CarePalette.hover : .clear),
        in: shape
      )
      .shadow(color: .black.opacity(active ? 0.05 : 0), radius: 1.5, y: 1)
      .contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
      .onHover { hovered = $0 }
  }
}

private struct AccessReminder: View {
  @ObservedObject var access: AccessCenter
  @Binding var page: Page

  var body: some View {
    if !access.awaitingConfirmation.isEmpty {
      HStack(spacing: 12) {
        Image(systemName: "hand.raised").foregroundStyle(Color.actionTint)
        Text(
          "Po aktualizacji część folderów czeka na ponowne potwierdzenie. Do tego czasu skaner je pomija."
        )
        Spacer()
        Button("Sprawdź zakresy") { page = .access }.fixedSize()
      }.padding(14).box(.notice)
    }
  }
}
