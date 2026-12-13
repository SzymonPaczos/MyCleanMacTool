import SwiftUI

struct DecisionHistoryView: View {
  @ObservedObject var journal: DecisionJournal
  @State private var confirmingClear = false
  @State private var clearFailed = false

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("Na tym Macu · do \(DecisionJournal.limit) ostatnich ocen").small()
        Spacer()
        if !journal.entries.isEmpty {
          Button("Wyczyść dziennik…") { confirmingClear = true }
            .disabled(!journal.canClear)
            .confirmationDialog("Wyczyścić dziennik decyzji AI?", isPresented: $confirmingClear) {
              Button("Wyczyść dziennik", role: .destructive) {
                do { try journal.clear() } catch { clearFailed = true }
              }
              Button("Anuluj", role: .cancel) {}
            } message: {
              Text(
                "Usuniesz lokalne oceny i zapisane tu wyniki. Historia porządków i możliwość przywracania plików pozostaną bez zmian."
              )
            }
        }
      }
      if let message = journal.error {
        Label(message, systemImage: "exclamationmark.triangle")
          .font(face(13)).foregroundStyle(Color.amber).fixedSize(horizontal: false, vertical: true)
      }
      if journal.entries.isEmpty {
        VStack(spacing: 10) {
          if journal.error == nil {
            Text("Nie ma jeszcze ocen").font(face(17, .semibold))
            Text(
              "Tutaj pojawią się oceny planów z trybu deweloperskiego. Przed wykonaniem porządków wybierz „Poproś o ocenę”."
            )
            .foregroundStyle(Color.sub).frame(maxWidth: 390).multilineTextAlignment(.center)
          }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 12) {
            ForEach(journal.entries) { item in
              DecisionRow(item: item)
              Divider()
            }
          }.padding(.trailing, 10)
        }
      }
    }.alert("Nie udało się wyczyścić dziennika", isPresented: $clearFailed) {
      Button("OK", role: .cancel) {}
    }
  }
}

private struct DecisionRow: View {
  let item: DecisionEntry

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        Text((item.restoring ? "Przywracanie" : "Do Kosza") + " · " + item.category.title)
          .font(face(15, .semibold))
        Spacer()
        Text(item.date, format: .dateTime.day().month(.abbreviated).year().hour().minute().second())
          .small()
      }
      HStack(spacing: 12) {
        Text(item.reviewer.title + " · " + verdict.title)
          .font(face(13, .medium)).foregroundStyle(verdict.tint)
        Spacer()
        Text(plan).small().monospacedDigit()
      }
      Text(result).font(face(13)).fixedSize(horizontal: false, vertical: true)
    }.accessibilityElement(children: .combine)
  }

  private var plan: String {
    if item.interrupted { return "Wznowienie · pozostało " + bytes(item.bytes) }
    let count = item.count
    let few = (2...4).contains(count % 10) && !(12...14).contains(count % 100)
    let label = count == 1 ? "plik" : few ? "pliki" : "plików"
    return "Plan · \(count) \(label) · \(bytes(item.bytes))"
  }

  private var verdict: (title: String, tint: Color) {
    switch item.state {
    case .waiting: ("Ocenia plan", .sub)
    case .cancelled: ("Ocena przerwana", .sub)
    case .blocked: ("Odmowa", .amber)
    case .failed: ("Brak poprawnej oceny", .amber)
    case .approved, .abandoned, .executing, .completed, .uncertain, .executionFailed:
      ("Zgoda na plan", .good)
    }
  }

  private var result: String {
    switch item.state {
    case .waiting, .cancelled, .failed: return "Bez zmian w plikach."
    case .blocked(let reason):
      switch reason {
      case .risk: return "Zbyt duże ryzyko. Pliki pozostały na miejscu."
      case .invalid: return "Niespójne dane planu. Pliki pozostały na miejscu."
      case .uncertain: return "Za mało danych do oceny. Pliki pozostały na miejscu."
      }
    case .approved: return "Oczekuje na Twoje potwierdzenie."
    case .abandoned: return "Operacja nie została rozpoczęta."
    case .executing: return "Operacja w toku."
    case .uncertain: return "Wynik nieznany. Sprawdź historię porządków."
    case .executionFailed: return "Błąd operacji. Sprawdź historię porządków."
    case .completed(let amount, let change):
      let action = item.restoring ? "Przywrócono " : "Przeniesiono do Kosza "
      let balance =
        change.map { "Zmiana wolnego miejsca " + delta($0) } ?? "Brak pomiaru zmiany miejsca"
      return action + bytes(amount) + " · " + balance
    }
  }
}
