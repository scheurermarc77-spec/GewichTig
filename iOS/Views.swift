import Charts
import SwiftUI
import UniformTypeIdentifiers

let purple = Color(red: 0.39, green: 0.26, blue: 0.81)
extension View {
  func card() -> some View {
    self.frame(maxWidth: .infinity, alignment: .leading).padding(18)
      .background(
        Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24))
  }
}
@main struct GewichTigApp: App {
  @StateObject private var store = Store()
  @Environment(\.scenePhase) var phase
  var body: some Scene {
    WindowGroup {
      Group {
        if store.failed {
          VStack {
            Text("Daten nicht lesbar. Es wird nichts überschrieben.")
            Button("Erneut laden") { store.load() }
          }.padding()
        } else if !store.unlocked {
          VStack(spacing: 20) {
            Image(systemName: "lock.shield").font(.largeTitle)
            Button("GewichTig entsperren") { Task { await store.authenticate() } }.buttonStyle(
              .borderedProminent)
          }
        } else {
          Home().environmentObject(store).task { await store.sync() }
        }
      }
      .tint(purple).environment(\.locale, Locale(identifier: "de_CH"))
      .alert(
        "GewichTig",
        isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })
      ) {
        Button("OK") {}
      } message: {
        Text(store.message ?? "")
      }
      .onChange(of: phase) { _, p in
        if p == .background && store.diary.locked { store.unlocked = false }
        if p == .active { Task { await store.sync() } }
      }
      .overlay {
        if phase != .active && store.diary.locked {
          Color(uiColor: .systemBackground).ignoresSafeArea().overlay(
            Image(systemName: "lock.fill"))
        }
      }
    }
  }
}
enum Panel: Identifiable {
  case weight(String)
  case settings, profile
  var id: String { String(describing: self) }
}
struct Home: View {
  @EnvironmentObject var s: Store
  @State var panel: Panel?
  @State var now = Date()
  @Environment(\.scenePhase) var phase
  var items: [Reading] { s.diary.readings }
  var body: some View {
    TabView {
      NavigationStack {
        ScrollView {
          VStack(spacing: 16) {
            hero
            changes(compact: true)
            bmi
            Trend(items: items)
            if !items.isEmpty {
              VStack(alignment: .leading, spacing: 14) {
                Text("Letzte Einträge").font(.headline)
                rows(Array(items.suffix(3).reversed()))
              }.card()
            }
          }.padding()
        }.background(Color(uiColor: .systemGroupedBackground)).navigationTitle("Mein Gewicht")
          .toolbar {
            Button("Einstellungen", systemImage: "slider.horizontal.3") { panel = .settings }
          }
      }.tabItem { Label("Übersicht", systemImage: "house") }
      NavigationStack {
        List { rows(Array(items.reversed())) }
          .overlay {
            if items.isEmpty {
              ContentUnavailableView("Noch keine Messungen", systemImage: "scalemass")
            }
          }
          .navigationTitle("Einträge")
          .toolbar {
            Button("Hinzufügen", systemImage: "plus") { panel = .weight(Day.key(Date())) }
          }
      }.tabItem { Label("Einträge", systemImage: "list.bullet") }
      NavigationStack {
        ScrollView {
          VStack(spacing: 16) {
            changes(compact: false)
            Trend(items: items)
            bmi
          }.padding()
        }
        .background(Color(uiColor: .systemGroupedBackground)).navigationTitle("Statistik")
      }.tabItem { Label("Statistik", systemImage: "chart.xyaxis.line") }
    }
    .onChange(of: phase) { _, p in if p == .active { now = Date() } }
    .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in now = Date()
    }
    .sheet(item: $panel) { page in
      NavigationStack {
        switch page {
        case .weight(let day): Editor(day: day)
        case .profile: ProfileView()
        case .settings: Settings()
        }
      }.tint(purple)
        .alert(
          "GewichTig",
          isPresented: Binding(get: { s.message != nil }, set: { if !$0 { s.message = nil } })
        ) {
          Button("OK") {}
        } message: {
          Text(s.message ?? "")
        }
        .overlay {
          if phase != .active && s.diary.locked {
            Color(uiColor: .systemBackground).ignoresSafeArea()
          }
        }
    }
  }
  func rows(_ list: [Reading]) -> some View {
    ForEach(list) { r in
      Button {
        panel = .weight(r.id)
      } label: {
        HStack {
          Text(Day.label(r.id))
          Spacer()
          Text(number(r.kg) + " kg").bold()
          Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
        }
      }.foregroundStyle(.primary)
    }
  }
  var hero: some View {
    let today = Day.key(now)
    let value = s.diary.weights[today]
    return VStack(spacing: 14) {
      Label("Heute · " + Day.label(today), systemImage: "calendar").font(.subheadline.bold())
      if let value {
        Text(number(value) + " kg").font(.system(size: 48, weight: .bold, design: .rounded))
          .minimumScaleFactor(0.6)
        Button("Eintrag ändern", systemImage: "pencil") { panel = .weight(today) }
          .buttonStyle(.borderedProminent).foregroundStyle(.white)
      } else {
        QuickWeight(day: today, previous: items.last).id(today)
      }
    }.foregroundStyle(Color(red: 0.14, green: 0.12, blue: 0.25)).padding(22).background {
      ZStack {
        LinearGradient(
          colors: [Color(red: 0.85, green: 0.83, blue: 1), Color(red: 1, green: 0.84, blue: 0.79)],
          startPoint: .top, endPoint: .bottom)
        Canvas { ctx, size in
          let w = size.width
          let h = size.height
          ctx.fill(
            Path(ellipseIn: CGRect(x: w - 70, y: h * 0.36, width: 42, height: 42)),
            with: .color(.yellow.opacity(0.42)))
          for i in 0...2 {
            let y = h * 0.52 + CGFloat(i * 19)
            var p = Path()
            p.move(to: CGPoint(x: 0, y: y))
            p.addCurve(
              to: CGPoint(x: w, y: y - 10), control1: CGPoint(x: w * 0.5, y: y + 85),
              control2: CGPoint(x: w * 0.58, y: y - 54))
            p.addLine(to: CGPoint(x: w, y: h))
            p.addLine(to: CGPoint(x: 0, y: h))
            p.closeSubpath()
            ctx.fill(p, with: .color(purple.opacity(0.26)))
          }
        }
      }.clipShape(RoundedRectangle(cornerRadius: 26))
    }
  }
  func changes(compact: Bool) -> some View {
    let today = Day.key(now)
    return VStack(alignment: .leading, spacing: 12) {
      if compact {
        HStack(spacing: 12) {
          ForEach([WeightPeriod.today, .week], id: \.rawValue) { period in
            VStack(spacing: 4) {
              Text(period.rawValue).font(.subheadline).foregroundStyle(.secondary)
              Text(period.difference(s.diary.weights, on: today)).font(.title3.bold())
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            }.frame(maxWidth: .infinity).accessibilityElement(children: .combine)
            if period == .today { Divider() }
          }
        }
      } else {
        Text("Veränderung").font(.headline)
        ForEach(WeightPeriod.allCases, id: \.rawValue) { period in
          HStack {
            VStack(alignment: .leading) {
              Text(period.rawValue)
              Text("Vergleich mit " + Day.label(period.reference(today)))
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(period.difference(s.diary.weights, on: today)).monospacedDigit().bold()
          }.accessibilityElement(children: .combine)
        }
        Text("Ein Strich bedeutet, dass heute oder am Vergleichstag eine Messung fehlt.")
          .font(.footnote).foregroundStyle(.secondary)
      }
    }.card()
  }
  var bmi: some View {
    VStack(alignment: .leading, spacing: 13) {
      HStack {
        Text("Aktueller BMI").font(.headline)
        Spacer()
        Button(s.diary.profile == nil ? "Einrichten" : "Profil ändern") { panel = .profile }.font(
          .subheadline)
      }
      if let p = s.diary.profile, let r = items.last, let b = BMI(p, r) {
        HStack {
          Text(b.display).font(.largeTitle.bold())
          Spacer()
          Text(b.status).font(.subheadline).foregroundStyle(purple)
        }
        Text(Day.label(r.id) + " · " + number(r.kg) + " kg · " + number(p.cm) + " cm").font(
          .caption
        ).foregroundStyle(.secondary)
        GeometryReader { g in
          let a = min(b.low - 5, b.score - 1)
          let z = max(b.high + 5, b.score + 1)
          let factor = (g.size.width - 18) / (z - a)
          ZStack(alignment: .leading) {
            Capsule().fill(.gray.opacity(0.18)).frame(height: 10)
            Capsule().fill(.mint).frame(width: (b.high - b.low) * factor, height: 10).offset(
              x: 9 + (b.low - a) * factor)
            Circle().fill(purple).frame(width: 18, height: 18).overlay(
              Circle().stroke(.white, lineWidth: 2)
            ).offset(x: (b.score - a) * factor)
          }
        }.frame(height: 18).accessibilityHidden(true)
        Text("Referenzbereich " + number(b.low, 2) + " bis unter " + number(b.high, 2)).font(
          .subheadline)
        if let goal = b.goal {
          VStack(alignment: .leading, spacing: 6) {
            HStack {
              Text("Gewichtsziel")
              Spacer()
              Text(goal)
            }.bold()
            Text("Zielbereich " + b.range).font(.subheadline)
          }.padding().background(.mint.opacity(0.14), in: RoundedRectangle(cornerRadius: 16))
        }
        DisclosureGroup("Einordnung und Quelle") {
          Text(
            "BMI = Gewicht in kg geteilt durch die Körpergrösse in Metern zum Quadrat. "
              + (b.adult
                ? "Ab 20 Jahren zeigt das Ziel den nächsten Wert im Referenzbereich in 100-Gramm-Schritten."
                : "Die Referenz folgt der 5. bis unter die 85. Perzentile für Alter und Geschlecht. Aktualisiere die Grösse bei Wachstum.")
              + " Nur zur Orientierung. Keine Diagnose oder individuelle Empfehlung. Bei Fragen ärztlich beraten lassen."
          ).padding(.vertical, 6)
          Link(
            "CDC · BMI",
            destination: URL(
              string: b.adult
                ? "https://www.cdc.gov/bmi/adult-calculator/bmi-categories.html"
                : "https://www.cdc.gov/bmi/child-teen-calculator/bmi-categories.html")!)
        }.font(.footnote)
      } else {
        Text(
          s.diary.profile == nil
            ? "Ergänze deine Grösse und Altersgruppe für den BMI-Vergleich."
            : items.isEmpty ? "Speichere deine erste Messung." : "Bitte prüfe das Alter am Messtag."
        ).foregroundStyle(.secondary)
      }
    }.card()
  }
}
struct QuickWeight: View {
  @EnvironmentObject var store: Store
  let day: String
  let previous: Reading?
  @State private var draft: String?
  @FocusState private var focused: Bool

  var input: String { draft ?? previous.map { number($0.kg) } ?? "" }
  var body: some View {
    VStack(spacing: 10) {
      if draft == nil, let previous {
        Text("Vorschlag vom " + Day.label(previous.id)).font(.caption)
      }
      HStack(spacing: 8) {
        adjust(-1)
        TextField("–.–", text: Binding(get: { input }, set: { draft = decimalInput($0) }))
          .focused($focused).keyboardType(.decimalPad).multilineTextAlignment(.center)
          .font(.system(size: 36, weight: .bold, design: .rounded)).minimumScaleFactor(0.6)
          .accessibilityLabel("Gewicht in Kilogramm")
          .onChange(of: focused) { _, active in
            if active && draft == nil { draft = "" }
            if !active && draft == "" { draft = nil }
          }
        Text("kg").font(.headline)
        adjust(1)
      }
      Button {
        guard day == Day.key(Date()), store.diary.weights[day] == nil else { return }
        guard let kg = decimal(input), Diary.validWeights([day: kg]) else {
          store.message = "Gib 0.1 bis 999.9 kg mit höchstens einer Nachkommastelle ein."
          return
        }
        if store.change({ $0.record(day, kg) }) { Task { await store.sync() } }
      } label: {
        Label("Gewicht speichern", systemImage: "checkmark")
          .frame(maxWidth: .infinity).padding(.vertical, 6)
      }.buttonStyle(.borderedProminent).foregroundStyle(.white)
        .tint(Color(red: 0.27, green: 0.15, blue: 0.62)).disabled(input.isEmpty)
    }
  }
  func adjust(_ direction: Int) -> some View {
    Button {
      guard let start = decimal(input) ?? previous?.kg else { focused = true; return }
      draft = number(min(999.9, max(0.1, start + Double(direction) / 10)))
    } label: {
      Image(systemName: direction > 0 ? "plus" : "minus").font(.headline)
        .frame(width: 46, height: 46).background(.white.opacity(0.8), in: Circle())
    }.accessibilityLabel(direction > 0 ? "100 Gramm mehr" : "100 Gramm weniger")
  }
}
struct Trend: View {
  let items: [Reading]
  @State private var days = 30
  @State private var cursor: Date?
  var body: some View {
    let first = Day.calendar.date(byAdding: .day, value: 1 - days, to: Date())!
    let list = items.filter { days == 0 || $0.id >= Day.key(first) }
    let values = list.map(\.kg)
    let lo = values.min() ?? 0
    let hi = values.max() ?? 0
    let selected = list.min {
      abs($0.date.timeIntervalSince(cursor ?? Date()))
        < abs($1.date.timeIntervalSince(cursor ?? Date()))
    }
    return VStack(alignment: .leading, spacing: 14) {
      Text("Gewichtsverlauf").font(.headline)
      Picker("Zeitraum", selection: $days) {
        ForEach([7, 30, 90, 0], id: \.self) { d in Text(d == 0 ? "Alle" : "\(d) Tage").tag(d) }
      }.pickerStyle(.segmented).onChange(of: days) { _, _ in cursor = nil }
      if let r = selected {
        Chart {
          ForEach(list) { v in
            LineMark(x: .value("Datum", v.date), y: .value("kg", v.kg)).foregroundStyle(purple)
            PointMark(x: .value("Datum", v.date), y: .value("kg", v.kg)).foregroundStyle(purple)
              .symbolSize(v.id == r.id ? 68 : 16)
          }
          RuleMark(x: .value("Auswahl", r.date)).foregroundStyle(purple.opacity(0.25))
        }.chartYAxis {
          AxisMarks { value in
            AxisGridLine()
            AxisTick()
            AxisValueLabel {
              if let kg = value.as(Double.self) { Text(number(kg)) }
            }
          }
        }.chartYScale(domain: (lo - 0.5)...(hi + 0.5)).chartXSelection(value: $cursor).frame(
          height: 180)
        Text(Day.label(r.id) + " · " + number(r.kg) + " kg").foregroundStyle(purple).font(
          .subheadline.bold())
        Divider()
        Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 12) {
          GridRow {
            metric("Durchschnitt", number(values.reduce(0, +) / Double(values.count)))
            metric("Messungen", String(values.count), unit: "")
          }
          GridRow {
            metric("Tiefstwert", number(lo))
            metric("Höchstwert", number(hi))
          }
        }
      } else {
        Text("Keine Messungen in diesem Zeitraum.").foregroundStyle(.secondary)
      }
    }.card()
  }
  func metric(_ label: String, _ value: String, unit: String = " kg") -> some View {
    VStack(alignment: .leading) {
      Text(label).font(.caption).foregroundStyle(.secondary)
      Text(value + unit).bold()
    }
  }
}
struct Editor: View {
  let day: String
  @EnvironmentObject var s: Store
  @Environment(\.dismiss) var dismiss
  @State var date = Date()
  @State var input = ""
  @State var deleting = false
  @State var error = ""
  var key: String { Day.key(date) }
  var body: some View {
    Form {
      DatePicker("Datum", selection: $date, in: ...Date(), displayedComponents: .date)
      Section {
        HStack {
          Button("−") { step(-1) }.buttonStyle(.bordered)
          TextField("Gewicht", text: Binding(get: { input }, set: { input = decimalInput($0) }))
            .keyboardType(.decimalPad).multilineTextAlignment(
              .center
            ).font(.title)
          Text("kg")
          Button("+") { step(1) }.buttonStyle(.bordered)
        }
        if !error.isEmpty { Text(error).foregroundStyle(.red) }
        Button(s.diary.weights[key] == nil ? "Gewicht speichern" : "Änderung speichern") {
          guard let kg = decimal(input), Diary.validWeights([key: kg]) else {
            error = "Gib ein Gewicht von 0.1 bis 999.9 kg mit höchstens einer Nachkommastelle ein."
            return
          }
          if s.change({ $0.record(key, kg) }) {
            dismiss()
            Task { await s.sync() }
          }
        }
      } footer: {
        Text("Eine Messung pro Tag. Die Tasten ändern den Wert um 100 g.")
      }
      if s.diary.weights[key] != nil {
        Button("Lokal löschen", role: .destructive) { deleting = true }
      }
    }.navigationTitle("Gewicht").toolbar { Button("Schliessen") { dismiss() } }
      .onAppear {
        date = min(Day.date(day) ?? Date(), Date())
        fill()
      }
      .onChange(of: date) { _, _ in fill() }
      .alert("Eintrag lokal löschen?", isPresented: $deleting) {
        Button("Löschen", role: .destructive) { if s.change({ $0.remove(key) }) { dismiss() } }
        Button("Abbrechen", role: .cancel) {}
      } message: {
        Text("In Health gespeicherte Werte bleiben erhalten und können erneut erscheinen.")
      }
  }
  func fill() {
    input = s.diary.weights[key].map { number($0) } ?? ""
    error = ""
  }
  func step(_ n: Double) {
    if let kg = decimal(input) ?? s.diary.readings.last?.kg {
      input = number(min(999.9, max(0.1, kg + n / 10)))
    }
  }
}
struct ProfileView: View {
  @EnvironmentObject var s: Store
  @Environment(\.dismiss) var dismiss
  @State var height = ""
  @State var young = false
  @State var birth = Date()
  @State var sex = ""
  @State var error = ""
  var body: some View {
    Form {
      Section("Grösse am Messtag") {
        HStack {
          TextField(
            "Körpergrösse", text: Binding(get: { height }, set: { height = decimalInput($0) })
          ).keyboardType(.decimalPad)
          Text("cm")
        }
        if s.diary.health, let h = s.healthHeight {
          Button("Aus Health übernehmen · " + number(h) + " cm") { height = number(h) }
        }
      }
      Picker("Alter am Messtag", selection: $young) {
        Text("Ab 20 Jahren").tag(false)
        Text("2 bis 19 Jahre").tag(true)
      }
      if young {
        DatePicker("Geburtsdatum", selection: $birth, in: ...Date(), displayedComponents: .date)
        Picker("Referenzkurve", selection: $sex) {
          Text("Auswählen").tag("")
          Text("Weiblich").tag("2")
          Text("Männlich").tag("1")
        }
      }
      Text(
        "Während einer Schwangerschaft oder bei einer Essstörung bitte keinen BMI-Vergleich verwenden."
      ).font(.footnote)
      if !error.isEmpty { Text(error).foregroundStyle(.red) }
      Button("Profil speichern") {
        let p = Profile(
          cm: decimal(height) ?? 0, birth: young ? Day.key(birth) : nil, sex: young ? sex : nil)
        guard p.valid,
          !young
            || (24..<240).contains(p.months(s.diary.readings.last?.id ?? Day.key(Date())) ?? -1)
        else {
          error = "Prüfe die Grösse (50–275 cm), die Altersgruppe und die Referenzkurve."
          return
        }
        if s.change({ $0.profile = p }) {
          dismiss()
          Task { await s.sync() }
        }
      }
      if s.diary.profile != nil {
        Button("Profil entfernen", role: .destructive) {
          if s.change({ $0.profile = nil }) { dismiss() }
        }
      }
    }.navigationTitle("BMI-Profil").toolbar { Button("Schliessen") { dismiss() } }
      .onAppear {
        if let p = s.diary.profile {
          height = number(p.cm)
          young = p.birth != nil
          birth = Day.date(p.birth ?? "") ?? Date()
          sex = p.sex ?? ""
        }
      }
  }
}
struct Settings: View {
  @EnvironmentObject var s: Store
  @Environment(\.dismiss) var dismiss
  @State var time = Date()
  @State var importing = false
  @State private var historyPrompt = false
  @State var backup: Backup?
  @State var document: ExportFile?
  @State var kind = UTType.json
  @State var exporting = false
  @State var notice = ""

  @MainActor private func syncHealth(connect: Bool = false, history: Bool? = nil) {
    Task {
      await s.sync(connect: connect, historyMode: history)
      guard s.unlocked else { return }
      notice = s.status
      if s.diary.health && s.diary.history?.enabled != true && connect {
        notice += "\nFür bisherige Einträge wähle «Verlauf und BMI übertragen»."
      }
    }
  }

  var body: some View {
    Form {
      Section("Privatsphäre") {
        Toggle(
          "Face ID oder Gerätecode",
          isOn: Binding(
            get: { s.diary.locked }, set: { value in Task { await s.authenticate(enable: value) } })
        )
        Text(
          "Deine Daten liegen geschützt auf diesem Gerät. Eine Deinstallation entfernt die lokalen Daten. Sichere sie vor dem Gerätewechsel."
        ).font(.footnote)
      }
      Section("Apple Health") {
        if s.busy { ProgressView("Abgleich läuft") }
        if s.diary.health || s.status != "Noch kein Abgleich" { Text(s.status).font(.footnote) }
        if s.diary.health {
          if !s.diary.pending.isEmpty {
            Text("Offene Gewichtseinträge: " + String(s.diary.pending.count))
          }
          if s.diary.history?.enabled == true {
            Label("Verlauf und BMI aktiviert", systemImage: "checkmark.circle")
            Button("Verlauf und BMI deaktivieren") {
              s.change {
                $0.history?.enabled = false
                $0.history?.allowProfileHeight = false
              }
            }
          }
          Button("Jetzt abgleichen") { syncHealth() }
          Button("Verbindung trennen") {
            s.change {
              $0.health = false
              $0.pending = [:]
              $0.history?.enabled = false
              $0.history?.allowProfileHeight = false
            }
            s.healthHeight = nil
            s.status = "Noch kein Abgleich"
          }
        } else {
          Button("Health verbinden") { syncHealth(connect: true) }
        }
        if s.diary.history?.enabled != true {
          Button("Verlauf und BMI übertragen") { historyPrompt = true }
            .confirmationDialog(
              "Gewichte und BMI mit Health teilen?", isPresented: $historyPrompt,
              titleVisibility: .visible
            ) {
              if let p = s.diary.profile, p.birth == nil {
                Button("Bei fehlender Grösse " + number(p.cm) + " cm verwenden") {
                  syncHealth(history: true)
                }
              }
              Button("Frühere BMI nur mit Grösse vom Messtag") {
                syncHealth(history: false)
              }
              Button("Abbrechen", role: .cancel) {}
            } message: {
              Text(
                "Auch frühere und importierte Gewichte werden übertragen. Künftige Messungen werden automatisch abgeglichen. Verwende die Profilgrösse nur, wenn sie auch früher zutraf. Erlaube in Health Lesen und Schreiben, damit vorhandene Werte erkannt werden."
              )
            }
        }
        Text(
          "Health verbinden liest Gewicht und Grösse und schreibt neue oder bearbeitete Gewichte. Mit Verlauf und BMI werden auch ältere Einträge ergänzt. Für heute gilt die Profilgrösse, sonst die in Health gemessene Grösse. Ohne passende Grösse entfällt der BMI. Trennen löscht keine Daten."
        ).font(.footnote)
      }.disabled(s.busy)
      Section("Tägliche Erinnerung") {
        DatePicker("Uhrzeit", selection: $time, displayedComponents: .hourAndMinute)
        Button(s.diary.reminder == nil ? "Erinnerung aktivieren" : "Uhrzeit speichern") {
          let c = Day.calendar.dateComponents([.hour, .minute], from: time)
          Task { await s.reminder(c.hour! * 60 + c.minute!) }
        }
        if s.diary.reminder != nil { Button("Deaktivieren") { Task { await s.reminder(nil) } } }
      }
      Section("Daten und Sicherung") {
        Button("Sicherung erstellen") {
          do {
            document = try ExportFile(
              JSONEncoder().encode(Backup(weights: s.diary.weights, profile: s.diary.profile)))
            kind = .json
            exporting = true
          } catch { notice = "Export fehlgeschlagen." }
        }.disabled(s.diary.weights.isEmpty && s.diary.profile == nil)
        Button("JSON einlesen · auch Web-App") { importing = true }
        Button("Verlauf als PDF") {
          document = ExportFile(report(s.diary.readings))
          kind = .pdf
          exporting = true
        }.disabled(s.diary.weights.isEmpty)
        Text(
          "JSON enthält Messungen und BMI-Profil. PDF und JSON sind unverschlüsselt. Wähle einen geschützten Speicherort auf dem Gerät."
        ).font(.footnote)
      }
    }.navigationTitle("Einstellungen").toolbar { Button("Fertig") { dismiss() } }
      .onAppear {
        let m = s.diary.reminder ?? 480
        time =
          Day.calendar.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
      }
      .fileExporter(
        isPresented: $exporting, document: document, contentType: kind,
        defaultFilename: "GewichTig-" + Day.key(Date())
      ) { result in
        if case .failure = result { notice = "Export fehlgeschlagen." }
      }
      .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
        do {
          let url = try result.get()
          let ok = url.startAccessingSecurityScopedResource()
          defer { if ok { url.stopAccessingSecurityScopedResource() } }
          backup = try Backup.parse(Data(contentsOf: url))
        } catch { notice = "Keine lesbare GewichTig-Sicherung." }
      }
      .alert(
        "Daten ergänzen?",
        isPresented: Binding(get: { backup != nil }, set: { if !$0 { backup = nil } }),
        presenting: backup
      ) { b in
        Button("Einlesen") {
          if s.change({ d in
            for (day, v) in b.weights where d.weights[day] == nil { d.weights[day] = v }
            if d.profile == nil { d.profile = b.profile }
          }) {
            notice = "Sicherung eingelesen."
            Task { await s.sync() }
          }
        }
        Button("Abbrechen", role: .cancel) {}
      } message: { b in
        Text(
          "\(b.weights.count) Messungen in der Datei. Bestehende Tage und ein vorhandenes Profil bleiben erhalten. Bei aktivierter Verlaufsübertragung werden neue Daten auch mit Health geteilt."
        )
      }
      .alert(
        "GewichTig", isPresented: Binding(get: { !notice.isEmpty }, set: { if !$0 { notice = "" } })
      ) {
        Button("OK") {}
      } message: {
        Text(notice)
      }
  }
}
