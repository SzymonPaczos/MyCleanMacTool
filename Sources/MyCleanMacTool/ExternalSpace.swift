import SwiftUI

struct ExternalSpace: View {
  let volume: ExternalVolume?
  let connected: Bool
  @Binding var page: Page
  @EnvironmentObject private var m: Monitor
  @SessionWorkspace private var workspace

  var body: some View {
    if let volume, connected {
      overview(volume)
      recent(volume)
    } else {
      unavailable
    }
  }

  private func overview(_ volume: ExternalVolume) -> some View {
    VStack(spacing: 0) {
      driveIcon
      Text(verbatim: volume.name).font(face(24, .bold)).tracking(-0.6)
        .padding(.top, 20).accessibilityAddTraits(.isHeader)
      Text(verbatim: volume.url.path).font(face(13)).foregroundStyle(CarePalette.secondary)
        .textSelection(.enabled).padding(.top, 5)
      Text(
        "Wybierz folder na tym dysku. Sprawdź największe pliki i podfoldery lub przygotuj plan porządkowania."
      )
      .font(face(14)).foregroundStyle(CarePalette.secondary).lineSpacing(3)
      .frame(maxWidth: 450).fixedSize(horizontal: false, vertical: true).padding(.top, 16)
      HStack(spacing: 10) {
        Button {
          if volume.start(.browse, monitor: m) { page = .folders }
        } label: {
          Label("Przejrzyj foldery…", systemImage: "folder")
        }.buttonStyle(Action(prominent: true))
        Button {
          if volume.start(.archive, monitor: m) { page = .archive }
        } label: {
          Label("Zaproponuj porządek…", systemImage: "archivebox")
        }.buttonStyle(Action()).disabled(m.exporting)
      }.disabled(m.running != nil).padding(.top, 24)
      Text("Jednorazowy odczyt. Pliki pozostaną na miejscu.")
        .small().padding(.top, 14)
    }.multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 355)
  }

  private var driveIcon: some View {
    Image(systemName: "externaldrive").font(.system(size: 34, weight: .medium))
      .foregroundStyle(CarePalette.blue).frame(width: 76, height: 76)
      .background(CarePalette.tile, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
      .accessibilityHidden(true)
  }

  private var unavailable: some View {
    VStack(spacing: 0) {
      driveIcon
      Text(volume == nil ? "Wybierz dysk zewnętrzny" : "Dysk jest odłączony")
        .font(face(24, .bold)).tracking(-0.6).padding(.top, 20).accessibilityAddTraits(.isHeader)
      Text(
        volume.map { "Podłącz ponownie dysk „\($0.name)”, aby wybrać na nim folder." }
          ?? "Wybierz podłączony dysk na pasku bocznym. Możesz też przygotować plan dla folderu na Macu."
      )
      .font(face(14)).foregroundStyle(CarePalette.secondary).lineSpacing(3)
      .frame(maxWidth: 450).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
      if volume == nil {
        Button {
          page = .archive
        } label: {
          Label(
            m.archive == nil ? "Otwórz Archiwum" : "Pokaż ostatni plan archiwum",
            systemImage: "archivebox")
        }.buttonStyle(Action()).padding(.top, 24)
      }
    }.multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 355)
  }

  @ViewBuilder private func recent(_ volume: ExternalVolume) -> some View {
    let report = [m.explorer, workspace.recall(volume: volume.id)]
      .compactMap { $0 }
      .first { $0.hasMeasurement && volume.matches($0.volume, path: $0.path) }
    let plan = m.archive?.plan
    let hasPlan = plan.map { volume.matches($0.volume, path: $0.root) } == true
    if report != nil || hasPlan {
      Panel("Ostatnie wyniki na tym dysku", "clock") {
        if let report {
          result("Pokaż folder", path: report.path) {
            m.explorer = report
            page = .folders
          }.disabled(m.running == .browse)
        }
        if hasPlan, let plan {
          result("Pokaż plan", path: plan.root) { page = .archive }
            .disabled(m.running == .archive)
        }
      }
    }
  }

  private func result(_ title: String, path: String, open: @escaping () -> Void) -> some View {
    HStack {
      Text(verbatim: path).font(face(13)).lineLimit(1).truncationMode(.middle).help(path)
      Spacer()
      Button(title, action: open).buttonStyle(.link).foregroundStyle(CarePalette.blue).fixedSize()
    }
  }
}

extension ExternalVolume {
  @MainActor @discardableResult
  func start(_ job: Job, monitor: Monitor) -> Bool {
    guard !monitor.isPreview, monitor.running == nil, job == .browse || job == .archive else {
      return false
    }
    let panel = NSOpenPanel()
    panel.directoryURL = url
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.canCreateDirectories = false
    panel.prompt = "Wybierz folder"
    panel.message = "Wybierz folder na dysku „\(name)”. Odczyt nie zmieni plików."
    guard panel.runModal() == .OK, let chosen = panel.url else { return false }
    let folder = chosen.resolvingSymlinksInPath().standardizedFileURL
    // The disk may have changed while the panel was open. The scanner validates
    // the UUID again on the selected folder, including nested mount points.
    guard accepts(folder, mounted: Self.mounted()) else {
      monitor.message = "Sprawdź połączenie z dyskiem „\(name)” i wybierz folder na tym dysku."
      return false
    }
    guard monitor.running == nil else {
      monitor.message = "Zaczekaj na zakończenie trwającego skanu i ponów wybór."
      return false
    }
    monitor.scan(job, roots: [folder.path], expectedVolume: id)
    return true
  }
}
