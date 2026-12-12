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
  static let canvas = adaptive(0xF6F6F8, 0x171719)
  static let side = adaptive(0xECECEF, 0x202023)
  static let panel = adaptive(0xFFFFFF, 0x252528)
  static let elevated = adaptive(0xF6F6F8, 0x323236)
  static let ink = adaptive(0x1C1C1E, 0xF6F6F8)
  static let sub = adaptive(0x4A4A50, 0xC5C5CE)
  static let muted = adaptive(0x5A5A60, 0xABABB4)
  static let actionTint = adaptive(0x0A60C8, 0x82BCFF)
  static let sky = adaptive(0x176B84, 0x77D4EA)
  static let amber = adaptive(0x974200, 0xFFC379)
  static let good = adaptive(0x1E6B34, 0x78DB97)
  static let edge = adaptive(0xE2E2E7, 0x414148)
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
  @Environment(\.isEnabled) var enabled
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(face(13, .semibold)).padding(.horizontal, 12).padding(.vertical, 8)
      .foregroundStyle(prominent ? Color.white : Color.ink)
      .box(prominent ? Color(0x0A60C8) : .elevated, radius: 8)
      .opacity(enabled ? (configuration.isPressed ? 0.6 : 1) : 0.4)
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
      HStack(spacing: 7) {
        Image(systemName: icon).foregroundStyle(Color.actionTint)
        Text(title).font(face(17, .bold)).foregroundStyle(Color.ink)
      }
      content()
    }.padding(.horizontal, 20).padding(.vertical, 18)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).box()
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
      Text(title).font(face(28, .bold)).tracking(-0.6)
      Text(detail).font(face(15)).foregroundStyle(Color.sub).fixedSize(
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
  @AppStorage("sidebarHidden") private var sidebarHidden = false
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
              StartupScreen(prefs: m.prefs)
            } else {
              content
            }
            if page != .overview && page != .startup {
              Divider()
              statusBar
            }
          }.background(
            page == .overview || page == .startup
              ? Color.adaptive(0xFFFFFF, 0x050305) : Color.canvas)
        }
      }
    }.frame(minWidth: 1050, minHeight: 660).background(Color.canvas).ignoresSafeArea(
      .container, edges: .top
    )
    .foregroundStyle(Color.ink).font(face()).tint(.actionTint).buttonStyle(Action())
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
        case .diagnostics: Diagnostics()
        case .archive: ArchiveScreen(page: $page)
        case .access: AccessScreen(access: m.access, page: $page)
        case .settings: Preferences(setup: $setup)
        }

      }.padding(.horizontal, page == .overview ? 0 : 28)
        .padding(.vertical, page == .overview ? 0 : 24)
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
      Text(page.rawValue).font(face(14, .semibold))
      if page == .overview {
        if let snap = m.snapshots.last, snap.recovery != nil {
          Text(
            "Skan · "
              + snap.sample.date.formatted(
                .dateTime.day().month().hour().minute().locale(Locale(identifier: "pl_PL")))
          ).font(face(12.5))
            .foregroundStyle(CarePalette.secondary)
        }
        Spacer()
        if m.running != nil && !m.recoveryScanning {
          if m.running == .watch { Text("Skan w tle").font(.caption).foregroundStyle(.secondary) }
          ProgressView().controlSize(.small)
          Button("Anuluj") { m.cancel() }.buttonStyle(.plain)
            .font(face(13)).help("Anuluj trwający skan")
        }
        Label("Bez usuwania", systemImage: "checkmark.shield")
          .font(face(12)).foregroundStyle(CarePalette.secondary)
          .padding(.horizontal, 11).padding(.vertical, 5)
          .background(CarePalette.pill, in: Capsule())
          .overlay(Capsule().strokeBorder(CarePalette.line))
          .help("Skan nie zmienia plików.")
      } else if page == .startup {
        Text("LaunchAgents i LaunchDaemons").foregroundStyle(.secondary).font(.callout)
        Spacer()
        Label("Bez zmian w systemie", systemImage: "checkmark.shield")
          .font(.callout).foregroundStyle(CarePalette.secondary)
      } else {
        Spacer()
        if page != .access {
          Button {
            page = m.paths.isEmpty ? .settings : .overview
            if !m.paths.isEmpty { m.scanForRecovery() }
          } label: {
            Label("Skanuj Maca", systemImage: "arrow.clockwise")
          }.buttonStyle(Action(prominent: true))
            .disabled(m.running == .archive || m.running == .browse)
        }
      }
    }.padding(.leading, sidebarHidden ? 94 : 22).padding(.trailing, 28).frame(height: 52)
  }

  private var statusBar: some View {
    HStack(spacing: 12) {
      Circle().fill(m.recording ? Color.good : Color.muted).frame(width: 6, height: 6)
      Text(m.recording ? "Monitoring aktywny" : "Monitoring wyłączony")
      if m.running != nil {
        Divider().frame(height: 12)
        ProgressView().controlSize(.small)
        Text(m.running == .watch ? "Skanowanie folderów w tle" : m.progress)
          .lineLimit(1).truncationMode(.middle).help(m.progress)
        Button("Anuluj") { m.cancel() }.buttonStyle(.plain).foregroundStyle(Color.actionTint)
      }
      Spacer()
      if let s = m.live {
        Button {
          m.tick()
        } label: {
          Label("Wolne \(bytes(s.free)) z \(bytes(s.total))", systemImage: "arrow.clockwise")
        }.buttonStyle(.plain).help("Odśwież pomiar dysku · \(stamp(s))").keyboardShortcut("r")
      }
    }.small().padding(.horizontal, 16).frame(height: 32).background(Color.side)

  }

  private var sidebar: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 10) {
        Image(systemName: "desktopcomputer").foregroundStyle(.white)
          .frame(width: 28, height: 28).background(
            Color(0x424045), in: RoundedRectangle(cornerRadius: 7))
        Text("MyCleanMacTool").font(face(14, .semibold)).tracking(-0.2)
      }.padding(.horizontal, 8).padding(.bottom, 20)
      ScrollView {
        VStack(spacing: 2) {
          ForEach(Page.allCases, id: \.self) { item in
            if item == .monitor { Divider().padding(.horizontal, 8).padding(.vertical, 10) }
            NavigationItem(item: item, page: $page)
          }
        }.padding(.horizontal, 2)
      }.scrollBounceBehavior(.basedOnSize)
      Spacer(minLength: 4)
      Divider()
      HStack(spacing: 8) {
        Circle().fill(Color.adaptive(0x198859, 0x34D399)).frame(width: 7, height: 7)
        Text("Tylko odczyt").font(face(12)).foregroundStyle(CarePalette.secondary)
      }.padding(.top, 10).padding(.horizontal, 10)
    }.padding(.horizontal, 12).padding(.top, 52).padding(.bottom, 18)
      .frame(width: 236).background(Color.adaptive(0xF5F3F8, 0x070407))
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
        Image(systemName: item.icon).font(.system(size: 15)).frame(width: 17)
          .foregroundStyle(active ? CarePalette.violet : CarePalette.secondary)
        Text(item.rawValue).font(face(13.5, active ? .medium : .regular))
        Spacer()
        if active {
          Circle().fill(CarePalette.glow).frame(width: 6, height: 6)
            .shadow(color: CarePalette.glow.opacity(0.7), radius: 4)
        }
      }.foregroundStyle(active || hovered ? CarePalette.ink : CarePalette.secondary)
        .padding(.horizontal, 10).frame(height: 37)
        .background(
          active ? Color.adaptive(0xEAE2F7, 0x211C24) : (hovered ? CarePalette.hover : .clear),
          in: shape
        )
        .overlay(shape.strokeBorder(active ? Color.adaptive(0xDFD4F1, 0x2F2834) : .clear))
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
