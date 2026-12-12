import CoreText
import SwiftUI

extension Color {
  init(_ rgb: Int) {
    self.init(
      red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
      blue: Double(rgb & 255) / 255)
  }

  private static func adaptive(_ light: Int, _ dark: Int) -> Color {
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
  case access = "Dostępy"
  case overview = "Przegląd"
  case archive = "Archiwum zewnętrzne"
  case monitor = "Monitoring ciągły"
  case development = "Projekty i narzędzia"
  case folders = "Eksplorator folderów"
  case diagnostics = "Diagnostyka zmian"
  case settings = "Ustawienia skanu"
  var icon: String {
    switch self {
    case .overview: "square.grid.2x2"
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
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Text("MyCleanMacTool").font(face(14, .bold))
        Text("dostęp i diagnostyka").font(face(13)).foregroundStyle(Color.muted)
        Spacer()
        Label("Tylko do odczytu", systemImage: "lock")
          .small().padding(.horizontal, 10).padding(.vertical, 4).box(.canvas, radius: 16)
      }.padding(.leading, 94).padding(.trailing, 20).frame(height: 52).background(Color.side)
      Divider()
      if !m.configured || setup {
        Setup { archive in
          setup = false
          page = archive ? .archive : .overview
        }
      } else {
        HStack(spacing: 0) {
          sidebar
          Divider()
          ScrollView {
            VStack(alignment: .leading, spacing: 22) {
              if let error = m.storageError ?? m.lastError {
                Text(error).foregroundStyle(Color.amber)
              }
              switch page {
              case .overview:
                AccessReminder(access: m.access, page: $page)
                Dashboard(hours: $hours, page: $page)
              case .monitor: TimelineViewScreen(hours: $hours)
              case .development: DevScreen(page: $page)
              case .folders: Browser()
              case .diagnostics: Diagnostics()
              case .archive: ArchiveScreen(page: $page)
              case .access: AccessScreen(access: m.access, page: $page)
              case .settings: Preferences(setup: $setup)
              }
            }.padding(.horizontal, 28).padding(.vertical, 24)
          }.id(page).frame(maxWidth: .infinity)
        }
        Divider()
        HStack(spacing: 12) {
          Circle().fill(m.recording ? Color.good : Color.muted).frame(width: 6, height: 6)
          Text(m.recording ? "Monitoring aktywny" : "Monitoring wyłączony")
          Divider().frame(height: 12)
          if m.running != nil {
            ProgressView().controlSize(.small)
            Text(m.progress).lineLimit(1).truncationMode(.middle)
            Button("Anuluj") { m.cancel() }.buttonStyle(.plain).foregroundStyle(Color.actionTint)
          } else {
            Text("Obserwowane foldery • \(m.paths.count)")
          }
          Spacer()
          if let s = m.live { Text("Wolne \(bytes(s.free)) z \(bytes(s.total))") }
          Divider().frame(height: 12)
          Text(
            "Wersja "
              + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                ?? "robocza"))
        }.small().padding(.horizontal, 16).frame(height: 32).background(Color.side)
      }
    }.frame(minWidth: 1050, minHeight: 660).background(Color.canvas).ignoresSafeArea(
      .container, edges: .top
    )
    .foregroundStyle(Color.ink).font(face()).tint(.actionTint).buttonStyle(Action())
    .onChange(of: page) { old, _ in if old == .access { reviewed = true } }
    .alert(
      "MyCleanMacTool",
      isPresented: Binding(get: { m.message != nil }, set: { if !$0 { m.message = nil } })
    ) {
      Button("OK") { m.message = nil }
    } message: {
      Text(m.message ?? "")
    }
  }

  private var sidebar: some View {
    VStack(alignment: .leading, spacing: 4) {
      ForEach(Page.allCases, id: \.self) { item in
        if item == .monitor {
          Divider().padding(.vertical, 8)
          Text("Narzędzia").captionStyle().padding(.leading, 10).padding(.bottom, 4)
        }
        let active = page == item
        Button {
          page = item
        } label: {
          HStack(spacing: 10) {
            Image(systemName: item.icon).font(.system(size: 15)).frame(width: 17)
            Text(item.rawValue).font(face(14, active ? .semibold : .regular))
          }.foregroundStyle(active ? Color.selectedText : .ink)
            .padding(.horizontal, 10).frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 36)
            .background(active ? Color.selectedRow : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
      }
      Divider().padding(.vertical, 10)
      VStack(alignment: .leading, spacing: 8) {
        Text(m.recording ? "Działa w tle" : "Monitoring wstrzymany").font(face(12, .semibold))
        if m.recording {
          schedule("Pomiar dysku · co 1 min", enabled: m.lastError == nil)
          schedule(
            m.paths.isEmpty ? "Brak folderów" : "Skan folderów · co \(m.interval) min",
            enabled: !m.paths.isEmpty)
        }
      }.padding(.horizontal, 10)
      Spacer(minLength: 4)
      Button {
        m.tick()
      } label: {
        HStack {
          VStack(alignment: .leading, spacing: 4) {
            Text("Ostatni odczyt dysku").small()
            Text(m.live.map(stamp) ?? "Odśwież").font(face(12, .semibold))
          }
          Spacer()
          Image(systemName: "arrow.clockwise").foregroundStyle(Color.actionTint)
        }.padding(12).box()
      }.buttonStyle(.plain).help("Zmierz wolne miejsce teraz").keyboardShortcut("r")
    }.padding(.horizontal, 12).padding(.vertical, 16).frame(width: 220).background(Color.side)
  }

  private func schedule(_ text: String, enabled: Bool) -> some View {
    HStack(spacing: 8) {
      Circle().fill(enabled ? Color.good : .muted).frame(width: 8, height: 8)
      Text(text).small()
    }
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
