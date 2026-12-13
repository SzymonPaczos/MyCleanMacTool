import SwiftUI

struct AdvisorPanel: View {
  @EnvironmentObject var model: Monitor
  @ObservedObject var session: AdvisorSession
  let navigate: (Page) -> Void
  @Environment(\.dismiss) private var dismiss
  private enum Tab { case analyses, chat }
  @State private var tab = Tab.analyses
  @State private var confirmWatch = false
  @State private var confirmClear = false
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
        Picker("Widok asystenta", selection: $tab) {
          Text("Analizy").tag(Tab.analyses)
          Text("Rozmowa").tag(Tab.chat)
        }.pickerStyle(.segmented).labelsHidden().frame(width: 212)
        Spacer()
        Button("Zamknij") { dismiss() }.keyboardShortcut(confirmWatch ? nil : .cancelAction)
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
        if tab == .analyses {
          automation.fixedSize()
        } else if !session.history.isEmpty {
          Button("Wyczyść rozmowę") { session.clearChat() }
            .buttonStyle(.link).foregroundStyle(Color.actionTint)
            .disabled(session.busy)
        }
      }.padding(14).box(CarePalette.tile, radius: 14)
      if tab == .analyses {
        if confirmWatch { consent } else { analyses }
      } else {
        conversation
      }
      if let error = session.notice {
        Text(verbatim: error).font(face(13)).foregroundStyle(Color.amber).fixedSize(
          horizontal: false, vertical: true)
      }
      if !installed {
        Text(
          "Do analizy i rozmowy potrzebujesz Codex CLI z logowaniem przez ChatGPT. Możesz też skopiować raport."
        ).font(face(13))
      }
      if tab == .chat {
        composer(report)
      }
    }
    .font(face(14)).foregroundStyle(Color.ink).padding(24)
    .frame(width: 600, height: 560).background(Color.canvas)
    .onAppear { session.unread = false }
    .onChange(of: tab) { _, value in
      confirmWatch = false
      typing = value == .chat
      if value == .analyses { session.unread = false }
    }
    .onChange(of: session.unread) { _, value in
      if value && tab == .analyses { session.unread = false }
    }
    .onChange(of: AdvisorScope(model)) { _, _ in
      preview = nil
      confirmWatch = false
      confirmClear = false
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

  @ViewBuilder private var automation: some View {
    if session.watching {
      Button("Zatrzymaj analizy") { session.pauseWatching() }
    } else if !confirmWatch {
      Button("Analizuj każdy skan…") { confirmWatch = true }
        .buttonStyle(Action(prominent: true))
        .keyboardShortcut("a", modifiers: [.command, .shift])
        .disabled(!installed)
    }
  }

  private var consent: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Włączyć automatyczne analizy?").font(face(19, .semibold))
        .accessibilityAddTraits(.isHeader)
      Text(
        "Codex otrzyma statystyki każdego nowego skanu, bez ścieżek i rozmowy. Zacznie od ostatniego wyniku, jeśli nie ma go w historii analiz. Każda analiza korzysta z limitu konta ChatGPT."
      )
      Text(
        "Analizy działają także po zamknięciu okna i ponownym uruchomieniu aplikacji. Zatrzymasz je w tym panelu. Zmiana zakresu skanu również je zatrzyma."
      )
      Text("Raporty i odpowiedzi pozostaną na Macu do wyczyszczenia historii.")
        .font(face(13)).foregroundStyle(Color.sub)
      HStack {
        Spacer()
        Button("Anuluj") { confirmWatch = false }.keyboardShortcut(.cancelAction)
        Button("Włącz analizy") {
          confirmWatch = false
          session.startWatching(model)
        }.buttonStyle(Action(prominent: true)).keyboardShortcut(.return, modifiers: .command)
      }
    }.lineSpacing(3).padding(.horizontal, 12)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }

  private var analyses: some View {
    VStack(alignment: .leading, spacing: 12) {
      if session.analyses.isEmpty {
        VStack(spacing: 10) {
          Image(systemName: "chart.xyaxis.line").font(.title).foregroundStyle(Color.actionTint)
          Text(session.watching ? "Czekam na wynik skanu" : "Jak zmienia się zajętość dysku?")
            .font(face(18, .semibold))
          Text(
            session.watching
              ? (model.recording
                ? "Uruchom skan w Auto Care lub poczekaj na następny pomiar folderów."
                : "Monitoring jest wstrzymany. Uruchom skan ręcznie w Auto Care.")
              : "Po każdym skanie Codex może wyjaśnić wynik i podpowiedzieć, co sprawdzić. Tutaj znajdziesz wszystkie oceny."
          )
          .font(face(13)).foregroundStyle(Color.sub).frame(maxWidth: 350)
        }.multilineTextAlignment(.center).frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 16) {
            ForEach(session.analyses) { record in
              analysis(record)
              Divider()
            }
            if session.hasMore {
              Button("Pokaż starsze analizy") { session.loadMore() }
                .buttonStyle(.link).foregroundStyle(Color.actionTint)
            }
          }.padding(.trailing, 10).frame(maxWidth: .infinity, alignment: .leading)
        }
        HStack {
          if session.analyzing {
            ProgressView().controlSize(.small)
            Text("Codex analizuje skan…").small()
          } else if session.watching && !model.recording {
            Text("Monitoring wstrzymany · analizuję skany ręczne").small()
          } else {
            Text(
              session.watching ? "Automatyczne analizy włączone" : "Automatyczne analizy wyłączone"
            ).small()
          }
          Spacer()
          Button("Wyczyść analizy…") { confirmClear = true }
            .buttonStyle(.link).foregroundStyle(Color.actionTint).font(face(12))
            .confirmationDialog(
              "Usunąć wszystkie zapisane analizy?", isPresented: $confirmClear,
              titleVisibility: .visible
            ) {
              Button("Wyczyść analizy", role: .destructive) { session.clearAnalyses() }
              Button("Anuluj", role: .cancel) {}
            } message: {
              Text(
                "Automatyczne analizy zostaną wyłączone. Znikną wszystkie lokalne raporty asystenta i ich oceny. Historia pomiarów dysku pozostanie bez zmian."
              )
            }
        }
      }
    }
  }

  private func analysis(_ record: AdvisorAnalysis) -> some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Text(
          Date(timeIntervalSince1970: record.time),
          format: .dateTime.day().month(.wide).year().hour().minute().second()
        ).font(face(13, .semibold)).accessibilityAddTraits(.isHeader)
        if !session.isCurrent(record, model: model) {
          Text("Inny zakres skanu").small()
        }
      }
      if let answer = record.reply {
        reply(answer)
      } else if let failure = record.failure {
        Text(verbatim: failure).font(face(13)).foregroundStyle(Color.amber)
        if installed && session.watching && session.canRetry(record, model: model) {
          Button("Ponów analizę") { session.retry(record, model: model) }
            .buttonStyle(.link).foregroundStyle(Color.actionTint)
        }
      } else {
        Text("Oczekuje na ocenę").font(face(13)).foregroundStyle(Color.sub)
      }
      DisclosureGroup("Raport ze skanu") {
        Text(verbatim: record.report).textSelection(.enabled).lineSpacing(3)
          .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
      }.font(face(12)).foregroundStyle(Color.sub)
    }.padding(.vertical, 3)
  }

  private func reply(_ answer: AdvisorReply) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(verbatim: answer.text).textSelection(.enabled).lineSpacing(3)
      if let page = answer.page {
        Button {
          navigate(page)
          dismiss()
        } label: {
          Label("Otwórz · " + page.rawValue, systemImage: page.icon)
        }.buttonStyle(.link).foregroundStyle(Color.actionTint)
      }
    }
  }

  @ViewBuilder private func composer(_ report: AdvisorReport) -> some View {
    Divider()
    HStack(alignment: .bottom) {
      TextField("Zapytaj o wynik skanu…", text: $session.draft, axis: .vertical)
        .lineLimit(1...4).textFieldStyle(.plain).focused($typing)
        .padding(11).box(CarePalette.tile, radius: 10)
        .disabled(session.busy)
      if session.busy {
        Button("Przerwij") { session.cancelChat() }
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
                Text(verbatim: turn.question).font(face(14, .semibold))
                Spacer()
                Text(turn.date, style: .time).foregroundStyle(Color.sub).font(face(11))
              }
              reply(turn.reply)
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
