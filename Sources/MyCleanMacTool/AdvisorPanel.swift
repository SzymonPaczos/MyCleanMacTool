import SwiftUI

struct AdvisorPanel: View {
  @EnvironmentObject var model: Monitor
  @ObservedObject var session: AdvisorSession
  let navigate: (Page) -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var confirmWatch = false
  @State private var preview: String?
  @State private var copied = false
  @State private var installed = AdvisorClient.codex.available
  @FocusState private var typing: Bool

  var body: some View {
    let report = AdvisorReport(model: model)
    VStack(alignment: .leading, spacing: 15) {
      HStack {
        Label("Asystent", systemImage: "bubble.left.and.bubble.right").font(face(19, .semibold))
        Spacer()
        if !session.history.isEmpty {
          Button("Wyczyść rozmowę") { session.clear() }.buttonStyle(.link).foregroundStyle(
            Color.actionTint
          )
          .disabled(session.busy || session.watching)
        }
        Button("Zamknij") { dismiss() }.keyboardShortcut(.cancelAction)
      }
      HStack {
        VStack(alignment: .leading, spacing: 5) {
          Text(report.summary).font(face(13, .semibold))
          Button(copied ? "Skopiowano raport" : "Kopiuj raport dla innego agenta") {
            NSPasteboard.general.clearContents()
            copied = NSPasteboard.general.setString(report.text, forType: .string)
          }.buttonStyle(.link).foregroundStyle(Color.actionTint).font(face(12))
        }
        Spacer()
        if session.watching {
          Button("Zatrzymaj obserwację (\(session.remaining))") { session.stop() }
        } else {
          Button("Obserwuj skany…") { confirmWatch = true }
            .disabled(!installed || session.busy)
        }
      }.padding(14).box(CarePalette.tile, radius: 14)
        .confirmationDialog(
          "Włączyć obserwację skanów?", isPresented: $confirmWatch, titleVisibility: .visible
        ) {
          Button("Włącz na 30 minut") {
            session.startWatching(model)
          }
          Button("Anuluj", role: .cancel) {}
        } message: {
          Text(
            "Po kolejnych skanach Codex otrzyma do 3 raportów o zajętości, zmianach i kategoriach plików. Bez ścieżek i rozmowy. Obowiązują limity konta ChatGPT. Obserwacja nie uruchamia skanów. Trwa po zamknięciu panelu. Zatrzymasz ją na górnym pasku."
          )
        }
      conversation
      if let error = session.notice {
        Text(error).font(face(13)).foregroundStyle(Color.amber).fixedSize(
          horizontal: false, vertical: true)
      }
      if !installed {
        Text(
          "Do rozmowy potrzebujesz Codex CLI z logowaniem przez ChatGPT. Możesz też skopiować raport."
        ).font(face(13))
      }
      Divider()
      HStack(alignment: .bottom) {
        TextField("Zapytaj o wynik skanu…", text: $session.draft, axis: .vertical)
          .lineLimit(1...4).textFieldStyle(.plain).focused($typing)
          .padding(11).box(CarePalette.tile, radius: 10)
          .disabled(session.busy)
        if session.busy {
          Button("Przerwij") { session.stop() }
        } else {
          Button("Wyślij") { session.ask(session.draft, report: report) }
            .buttonStyle(Action(prominent: true)).keyboardShortcut(.return, modifiers: .command)
            .disabled(
              !installed || session.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }
      HStack {
        Text(
          "Codex przez ChatGPT otrzyma pytanie, statystyki skanu i ostatnią wymianę zdań, jeśli była."
        ).font(face(12)).foregroundStyle(Color.sub)
          .fixedSize(horizontal: false, vertical: true)
        Spacer()
        Button("Podejrzyj treść") {
          preview = session.prompt(session.draft, report: report)
        }.buttonStyle(.link).foregroundStyle(Color.actionTint).disabled(session.busy)
      }
    }
    .font(face(14)).foregroundStyle(Color.ink).padding(24)
    .frame(width: 600, height: 560).background(Color.canvas)
    .onAppear {
      session.unread = false
      typing = true
    }
    .onChange(of: session.unread) { _, value in if value { session.unread = false } }
    .onChange(of: AdvisorScope(model)) { _, _ in
      preview = nil
      confirmWatch = false
    }
    .onChange(of: report.text) { copied = false }
    .sheet(isPresented: Binding(get: { preview != nil }, set: { if !$0 { preview = nil } })) {
      VStack(alignment: .leading, spacing: 15) {
        Text("Treść dla Codex").font(face(18, .semibold))
        ScrollView {
          Text(verbatim: preview ?? "").font(face(13)).textSelection(.enabled).frame(
            maxWidth: .infinity, alignment: .leading)
        }
        HStack {
          Button("Wróć do rozmowy") { preview = nil }.keyboardShortcut(.cancelAction)
          Spacer()
          if preview != session.prompt(session.draft, report: AdvisorReport(model: model)) {
            Button("Odśwież zmienione dane") {
              preview = session.prompt(session.draft, report: AdvisorReport(model: model))
            }
          } else {
            Button("Wyślij tę treść") {
              let current = AdvisorReport(model: model)
              guard preview == session.prompt(session.draft, report: current) else { return }
              session.ask(session.draft, report: current)
              preview = nil
            }.buttonStyle(Action(prominent: true))
              .disabled(
                !installed || session.busy
                  || session.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
          }
        }
      }.padding(24).frame(width: 540, height: 470)
    }
  }

  private var conversation: some View {
    ScrollViewReader { reader in
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          if session.history.isEmpty && !session.busy {
            Text("Co chcesz sprawdzić?").font(face(21, .semibold)).padding(.top, 12)
            ForEach(
              [
                "Co zajmuje najwięcej miejsca?", AdvisorSession.review,
                "Dlaczego po porządkach dysk może wciąż być pełny?",
              ], id: \.self
            ) { question in
              Button {
                session.draft = question
                typing = true
              } label: {
                Label(question, systemImage: "arrow.up.left").font(face(14))
              }.buttonStyle(.link).foregroundStyle(Color.actionTint)
            }
          }
          ForEach(session.history) { turn in
            VStack(alignment: .leading, spacing: 8) {
              HStack {
                Text(turn.automatic ? "Obserwacja skanu" : turn.question).font(face(14, .semibold))
                Spacer()
                Text(turn.date, style: .time).foregroundStyle(Color.sub).font(face(11))
              }
              Text(verbatim: turn.reply.text).textSelection(.enabled).lineSpacing(3)
              if let page = turn.reply.page {
                Button {
                  navigate(page)
                  dismiss()
                } label: {
                  Label("Otwórz · " + page.rawValue, systemImage: page.icon)
                }.buttonStyle(.link).foregroundStyle(Color.actionTint)
              }
            }.padding(.vertical, 4)
            Divider()
          }
          if let question = session.pending {
            HStack {
              ProgressView().controlSize(.small)
              Text(verbatim: question).lineLimit(2)
            }
          }
          Color.clear.frame(height: 1).id("end")
        }.frame(maxWidth: .infinity, alignment: .leading)
      }.onChange(of: session.pending, initial: true) { _, _ in
        reader.scrollTo("end", anchor: .bottom)
      }
    }
  }
}
