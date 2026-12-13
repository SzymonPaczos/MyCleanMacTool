import IOKit.ps
import SwiftUI

enum Places {
  // A built-in battery distinguishes notebooks without reading the user's computer name.
  static let notebook: Bool = {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
      let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
    else { return false }
    return sources.contains { source in
      let record =
        IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any]
      return record?[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
    }
  }()
  static let mac = notebook ? "MacBook" : "Ten Mac"
  static let macPages: [Page] = [.usage, .folders, .development, .startup]
  static func macSection(_ page: Page) -> Page? {
    if page == .monitor || page == .diagnostics { return .usage }
    return macPages.contains(page) ? page : nil
  }
  static func destination(for job: Job) -> Page {
    switch job {
    case .watch: .overview
    case .archive: .archive
    case .browse: .folders
    case .cloud: .cloud
    }
  }
  static func label(for job: Job) -> String {
    switch job {
    case .watch: "Skan w tle"
    case .archive: "Analiza archiwum"
    case .browse: "Skan folderu"
    case .cloud: "Skan iCloud Drive"
    }
  }
  static func tab(_ page: Page) -> String {
    switch page {
    case .usage: "Zajętość"
    case .folders: "Foldery"
    default: page.rawValue
    }
  }
  static func matching(_ id: String?, among items: [ExternalVolume]) -> ExternalVolume? {
    guard let id else { return nil }
    return items.first { $0.id.caseInsensitiveCompare(id) == .orderedSame }
  }
}

struct MacTabs: View {
  let page: Page
  let navigate: (Page) -> Void
  @AppStorage("pinnedProjects") private var pinned = true
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Namespace private var underline

  var body: some View {
    HStack(spacing: 24) {
      ForEach(Places.macPages, id: \.self) { item in
        let current = Places.macSection(page) == item
        Button {
          navigate(item)
        } label: {
          Text(Places.tab(item))
            .font(face(13, current ? .semibold : .medium))
            .foregroundStyle(current ? CarePalette.blue : CarePalette.secondary)
            .padding(.horizontal, 2).frame(height: 39)
            .overlay(alignment: .bottom) {
              if current {
                Capsule().fill(CarePalette.blue).frame(height: 2)
                  .matchedGeometryEffect(id: "selection", in: underline)
              }
            }.contentShape(Rectangle())
        }.buttonStyle(.plain)
          .accessibilityAddTraits(current ? .isSelected : [])
      }
      Spacer()
      if page == .development {
        let title = pinned ? "Odepnij Projekty" : "Przypnij Projekty"
        Button {
          pinned.toggle()
        } label: {
          Image(systemName: pinned ? "pin.fill" : "pin").frame(width: 26, height: 26)
            .foregroundStyle(pinned ? CarePalette.blue : CarePalette.secondary)
        }.buttonStyle(.plain).help(title).accessibilityLabel(title)
      }
    }.animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: Places.macSection(page))
      .padding(.horizontal, 36)
      .accessibilityElement(children: .contain).accessibilityLabel("Widoki Maca")
  }
}

struct PlaceRow: View {
  let title: String
  let icon: String
  var detail: String? = nil
  var active = false
  let action: () -> Void
  @State private var hovered = false

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
    Button(action: action) {
      HStack(spacing: 11) {
        Image(systemName: icon).font(.system(size: 16)).frame(width: 19).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Text(verbatim: title).font(face(13, active ? .semibold : .medium))
            .lineLimit(1).truncationMode(.middle)
          if let detail {
            Text(verbatim: detail).font(face(11)).foregroundStyle(CarePalette.secondary)
              .lineLimit(1).truncationMode(.middle)
          }
        }
        Spacer(minLength: 0)
      }
      .foregroundStyle(
        active ? CarePalette.blue : (hovered ? CarePalette.ink : CarePalette.secondary)
      )
      .padding(.horizontal, 10).frame(height: detail == nil ? 36 : 47)
      .background(
        active ? Color.adaptive(0xFFFFFF, 0x292E41) : (hovered ? CarePalette.hover : .clear),
        in: shape
      )
      .shadow(color: .black.opacity(active ? 0.05 : 0), radius: 1.5, y: 1)
      .contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
      .help(title).onHover { hovered = $0 }
  }
}

struct PlacesList: View {
  let page: Page
  let volumes: [ExternalVolume]
  let disk: ExternalVolume?
  let navigate: (Page) -> Void
  let openDisk: (ExternalVolume?) -> Void
  @AppStorage("pinnedProjects") private var pinned = true

  var body: some View {
    let macActive = Places.macSection(page) != nil && disk == nil
    PlaceRow(title: "Auto Care", icon: Page.overview.icon, active: page == .overview) {
      navigate(.overview)
    }
    group("Miejsca")
    PlaceRow(
      title: Places.mac, icon: Places.notebook ? "laptopcomputer" : "desktopcomputer",
      active: macActive && !(page == .development && pinned)
    ) { navigate(.usage) }
    PlaceRow(title: "iCloud Drive", icon: "icloud", detail: "Na tym Macu", active: page == .cloud) {
      navigate(.cloud)
    }
    ForEach(volumes) { item in
      let repeated = volumes.filter { $0.name == item.name }.count > 1
      PlaceRow(
        title: item.name, icon: "externaldrive",
        detail: repeated ? item.url.lastPathComponent : nil,
        active: disk?.id == item.id
      ) { openDisk(item) }
    }
    if let disk, !volumes.contains(where: { $0.id == disk.id }) {
      PlaceRow(
        title: disk.name, icon: "externaldrive.badge.xmark", detail: "Odłączony", active: true
      ) { openDisk(disk) }
    }
    if volumes.isEmpty || page == .external && disk == nil {
      PlaceRow(
        title: "Dyski zewnętrzne", icon: "externaldrive", active: page == .external && disk == nil
      ) { openDisk(nil) }
    }
    if pinned {
      group("Ulubione")
      PlaceRow(title: "Projekty", icon: Page.development.icon, active: page == .development) {
        navigate(.development)
      }
      .contextMenu { Button("Odepnij Projekty") { pinned = false } }
    }
  }

  private func group(_ title: String) -> some View {
    Text(title).font(face(10, .semibold)).tracking(0.6).textCase(.uppercase)
      .foregroundStyle(CarePalette.secondary).padding(.horizontal, 10)
      .padding(.top, 16).padding(.bottom, 3).accessibilityAddTraits(.isHeader)
  }
}
