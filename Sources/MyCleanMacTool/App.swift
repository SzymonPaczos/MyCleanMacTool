import CoreText
import SwiftUI

extension Color {
  init(_ rgb: Int) {
    self.init(
      red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
      blue: Double(rgb & 255) / 255)
  }
  static let canvas = Color(0x13171d), side = Color(0x10141a), panel = Color(0x1a202a),
    elevated = Color(0x222a36)
  static let ink = Color(0xf8fafc), sub = Color(0x94a3b8), muted = Color(0x64748b)
  static let gold = Color(0xf5c518), sky = Color(0x79c4dc), amber = Color(0xeb9c25),
    good = Color(0x35b26c)
  static let edge = Color.white.opacity(0.06)
}
func face(_ size: CGFloat = 13, _ weight: Font.Weight = .regular) -> Font {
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
  func box(_ tint: Color = .panel, radius: CGFloat = 10) -> some View {
    background(tint, in: RoundedRectangle(cornerRadius: radius))
      .overlay(
        RoundedRectangle(cornerRadius: radius).strokeBorder(Color.edge).allowsHitTesting(false))
  }
  func small() -> some View { font(face(11)).foregroundStyle(Color.sub) }
  func captionStyle() -> some View {
    font(face(10, .semibold)).tracking(1).textCase(.uppercase).foregroundStyle(Color.sub)
  }
}
struct Action: ButtonStyle {
  var prominent = false
  @Environment(\.isEnabled) var enabled
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(face(12, .semibold)).padding(.horizontal, 12).padding(.vertical, 8)
      .foregroundStyle(prominent ? Color.side : Color.ink)
      .box(prominent ? .gold : .elevated, radius: 6)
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
        Image(systemName: icon).foregroundStyle(Color.gold)
        Text(title.uppercased()).font(face(12, .semibold)).tracking(0.5).foregroundStyle(Color.sub)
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
      Text(title).font(face(22, .bold)).tracking(-0.6)
      Text(detail).foregroundStyle(Color.sub).fixedSize(horizontal: false, vertical: true)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
enum Page: String, CaseIterable {
  case overview = "Przegląd dysku"
  case monitor = "Monitoring ciągły"
  case development = "Projekty i narzędzia"
  case folders = "Eksplorator folderów"
  case diagnostics = "Diagnostyka zmian"
  case archive = "Zewnętrzne archiwum"
  case access = "Dostępy"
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
      Shell().environmentObject(model).preferredColorScheme(.dark)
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
      HStack(spacing: 7) {
        Text("MyCleanMacTool").font(face(13, .semibold)).foregroundStyle(Color.sub)
        Text("Tylko do odczytu").font(face(10, .medium)).foregroundStyle(Color.gold).padding(
          .horizontal, 6
        ).padding(.vertical, 3).box(.gold.opacity(0.12), radius: 4)
      }.frame(maxWidth: .infinity).frame(height: 48)
        .overlay(alignment: .trailing) {
          HStack(spacing: 6) {
            Circle().fill(Color.good).frame(width: 6, height: 6)
            Text("Bezpieczny podgląd").small()
          }.padding(.horizontal, 10).padding(.vertical, 4).box(.panel, radius: 20).padding(
            .trailing, 18)
        }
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
              case .overview: Dashboard(hours: $hours, page: $page)
              case .monitor: TimelineViewScreen(hours: $hours)
              case .development: DevScreen(page: $page)
              case .folders: Browser()
              case .diagnostics: Diagnostics()
              case .archive: ArchiveScreen()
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
            Button("Anuluj") { m.cancel() }.buttonStyle(.plain).foregroundStyle(Color.gold)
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
    .foregroundStyle(Color.ink).font(face()).tint(.gold).buttonStyle(Action())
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

  var sidebar: some View {
    VStack(alignment: .leading, spacing: 2) {
      ForEach(Page.allCases, id: \.self) { item in
        if item == .overview || item == .archive {
          Text(item == .overview ? "Główny widok" : "Magazyn i narzędzia").captionStyle()
            .padding(.leading, 10).padding(.top, item == .overview ? 10 : 24).padding(.bottom, 6)
        }
        let active = page == item
        Button {
          page = item
        } label: {
          HStack(spacing: 10) {
            Image(systemName: item.icon).font(.system(size: 15)).foregroundStyle(
              active ? Color.gold : Color.sub
            ).frame(width: 17)
            Text(item.rawValue).font(face(13, active ? .semibold : .regular)).foregroundStyle(
              active ? Color.ink : Color.sub)
          }.padding(.horizontal, 12).frame(maxWidth: .infinity, alignment: .leading).frame(
            height: 35
          )
          .background(active ? Color.elevated : Color.clear)
          .overlay(alignment: .leading) { if active { Color.gold.frame(width: 3) } }
          .clipShape(RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
        }.buttonStyle(.plain)
      }
      Spacer()
      Button {
        m.tick()
      } label: {
        HStack {
          VStack(alignment: .leading, spacing: 4) {
            Text("Ostatni odczyt dysku").small()
            Text(m.live.map(stamp) ?? "Odśwież").font(face(12, .semibold))
          }
          Spacer()
          Image(systemName: "arrow.clockwise").foregroundStyle(Color.gold)
        }.padding(12).box()
      }.buttonStyle(.plain).help("Zmierz wolne miejsce teraz").keyboardShortcut("r")
    }.padding(.horizontal, 12).padding(.vertical, 16).frame(width: 230).background(Color.side)
  }
}
