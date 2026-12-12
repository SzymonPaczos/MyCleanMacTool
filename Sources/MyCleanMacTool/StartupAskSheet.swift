import SwiftUI

struct StartupAskSheet: View {
  let item: StartupItem
  @Environment(\.dismiss) private var dismiss
  private enum Provider { case apple, openAI }
  private let model = "gpt-5-mini"
  @State private var provider = Provider.apple
  @State private var apiKey = ""
  @State private var request: Task<Void, Never>?
  @State private var problem: String?
  @State private var response: String?
  @State private var copied = false

  private var preview: String {
    StartupExplanation.prompt(label: item.label, executable: item.executable, trigger: item.trigger)
  }

  private var canAsk: Bool {
    guard request == nil else { return false }
    switch provider {
    case .apple: return StartupExplanation.localAvailable
    case .openAI: return !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(response == nil ? "Podgląd danych przed użyciem AI" : "Propozycja modelu")
          .font(face(16, .semibold))
        Spacer()
        Button(action: close) {
          Image(systemName: "xmark").font(.system(size: 12)).frame(width: 28, height: 28)
            .foregroundStyle(CarePalette.secondary).box(CarePalette.pill, radius: 7)
        }.buttonStyle(.plain).accessibilityLabel("Zamknij")
      }
      if let response {
        explanation(response)
      } else {
        ViewThatFits(in: .vertical) {
          form.fixedSize(horizontal: false, vertical: true)
          ScrollView { form }
        }.frame(maxHeight: 440)
      }
      HStack(spacing: 10) {
        if request == nil && response == nil {
          Button {
            let board = NSPasteboard.general
            board.clearContents()
            copied = board.setString(
              StartupExplanation.question(preview: preview), forType: .string)
            if !copied { problem = "Nie udało się skopiować pytania." }
          } label: {
            Label(
              copied ? "Skopiowano" : "Kopiuj pytanie",
              systemImage: copied ? "checkmark" : "doc.on.doc")
          }.buttonStyle(.bordered).help(
            "Kopiuj treść pytania z tymi trzema polami do własnego czatu")
        }
        if request != nil {
          ProgressView().controlSize(.small)
          Text("Czekam na odpowiedź…").font(face(12)).foregroundStyle(CarePalette.secondary)
        }
        Spacer()
        Button(response == nil ? "Anuluj" : "Zamknij", action: close)
          .buttonStyle(.bordered).keyboardShortcut(.cancelAction)
        if response == nil && request == nil {
          Button(provider == .apple ? "Zapytaj na Macu" : "Wyślij do OpenAI", action: ask)
            .buttonStyle(.borderedProminent).tint(CarePalette.violet).disabled(!canAsk)
        }
      }.controlSize(.large)
    }
    .font(face(13)).foregroundStyle(CarePalette.ink)
    .padding(.horizontal, 24).padding(.vertical, 22).frame(width: 500)
    .background(Color.adaptive(0xFFFFFF, 0x0A070B))
    .onDisappear { reset() }
  }

  private var form: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(
        "Model zaproponuje nazwę i możliwy cel wpisu. Z autostartu przekażemy tylko te trzy pola."
      )
      .foregroundStyle(CarePalette.secondary)
      Text(verbatim: preview)
        .font(.system(size: 12, design: .monospaced)).lineSpacing(5).textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading).padding(14)
        .box(Color.adaptive(0xF8F7FA, 0x050305), radius: 10)
      Picker("Model", selection: $provider) {
        Text("Apple · na Macu").tag(Provider.apple)
        Text("OpenAI · GPT-5 mini").tag(Provider.openAI)
      }.pickerStyle(.segmented).labelsHidden().disabled(request != nil)
        .onChange(of: provider) { _, _ in
          apiKey = ""
          problem = nil
        }
      if provider == .apple {
        if let language = StartupExplanation.localLanguage {
          Label("Dane zostają na Macu. Język odpowiedzi • " + language, systemImage: "lock.shield")
            .font(face(12)).foregroundStyle(Color.good)
        } else {
          Text(
            "Model Apple jest niedostępny. Możesz skopiować pytanie i wkleić je do własnego czatu. Samo kopiowanie niczego nie wysyła do modelu."
          )
          .foregroundStyle(CarePalette.secondary)
        }
      } else {
        if request == nil {
          SecureField("Klucz API OpenAI do tego pytania", text: $apiKey)
            .textFieldStyle(.roundedBorder).privacySensitive()
        }
        VStack(alignment: .leading, spacing: 6) {
          Text("OpenAI rozlicza API osobno, poza subskrypcją ChatGPT.")
            .font(face(13, .semibold))
          Text(
            "Sprawdź, czy pola nie ujawniają prywatnych nazw. Aplikacja nie zapisuje klucza. OpenAI może przechowywać treść w dziennikach bezpieczeństwa zwykle do 30 dni."
          )
          if request != nil { Text("Anulowanie nie cofnie wysłanego zapytania ani opłaty.") }
        }.font(face(12)).foregroundStyle(CarePalette.secondary)
      }
      if let problem {
        Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(Color.amber)
      }
    }.fixedSize(horizontal: false, vertical: true)
  }

  private func explanation(_ text: String) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(
        (provider == .apple ? "Apple · na Macu" : "OpenAI · GPT-5 mini") + "   ·   " + item.label
      )
      .font(face(12)).foregroundStyle(CarePalette.secondary).lineLimit(1).truncationMode(.middle)
      ScrollView {
        Text(verbatim: text).textSelection(.enabled).font(face(14)).lineSpacing(5)
          .frame(maxWidth: .infinity, alignment: .leading)
      }.frame(height: 180).padding(14).box(CarePalette.pill, radius: 10)
      Text(
        "Model może się mylić. Możesz zaznaczyć nazwę i skopiować ją do własnego opisu. Wpis w systemie pozostaje bez zmian."
      )
      .foregroundStyle(CarePalette.secondary)
    }
  }

  private func ask() {
    guard canAsk else { return }
    let key = apiKey
    apiKey = ""
    problem = nil
    request = Task { @MainActor [provider, preview] in
      defer { request = nil }
      do {
        let reply: String
        switch provider {
        case .apple:
          reply = try await StartupExplanation.askLocal(prompt: preview)
        case .openAI:
          reply = try await StartupExplanation.askOpenAI(prompt: preview, apiKey: key, model: model)
        }
        if !Task.isCancelled { response = reply }
      } catch {
        if !Task.isCancelled { problem = error.localizedDescription }
      }
    }
  }

  private func reset() {
    request?.cancel()
    apiKey = ""
  }

  private func close() {
    reset()
    dismiss()
  }
}
