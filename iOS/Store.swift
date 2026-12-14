import LocalAuthentication
import SwiftUI
import UserNotifications

@MainActor final class Store: ObservableObject {
  @Published private(set) var diary = Diary()
  @Published var message: String?
  @Published var unlocked = false
  @Published var failed = false
  @Published var busy = false
  @Published var healthHeight: Double?
  @Published var status = "Noch kein Abgleich"
  @Published var authenticating = false
  private let health = HealthBridge()
  private let dir = URL.applicationSupportDirectory.appending(
    path: "Private", directoryHint: .isDirectory)
  private var file: URL { dir.appending(path: "diary.json") }
  init() { load() }
  func load() {
    do {
      var folder = dir
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      var options = URLResourceValues()
      options.isExcludedFromBackup = true
      try folder.setResourceValues(options)
      do {
        let saved = try JSONDecoder().decode(Diary.self, from: Data(contentsOf: file))
        guard Diary.validWeights(saved.weights), saved.profile?.valid != false else {
          throw CocoaError(.fileReadCorruptFile)
        }
        diary = saved
      } catch let e as CocoaError where e.code == .fileReadNoSuchFile { diary = Diary() }
      failed = false
      unlocked = !diary.locked
    } catch {
      failed = true
      unlocked = false
    }
  }
  @discardableResult func change(_ edit: (inout Diary) -> Void) -> Bool {
    guard !failed else { return false }
    var next = diary
    edit(&next)
    do {
      let bytes = try JSONEncoder().encode(next)
      try bytes.write(to: file, options: [.atomic, .completeFileProtection])
      diary = next
      return true
    } catch {
      message = "Speichern fehlgeschlagen. Bitte prüfe den Gerätespeicher."
      return false
    }
  }
  func authenticate(enable: Bool? = nil) async {
    guard !authenticating else { return }
    authenticating = true
    defer { authenticating = false }
    do {
      let ok = try await LAContext().evaluatePolicy(
        .deviceOwnerAuthentication, localizedReason: "Deine Gewichtsdaten schützen")
      guard ok else { return }
      if let enable { change { $0.locked = enable } }
      unlocked = true
    } catch { message = "Entsperren mit Face ID oder Gerätecode nicht möglich." }
  }
  private var refreshRequested = false
  func sync(connect: Bool = false, historyMode: Bool? = nil) async {
    guard unlocked, diary.health || connect || historyMode != nil else { return }
    if busy {
      refreshRequested = true
      return
    }
    busy = true
    status = connect || historyMode != nil ? "Health-Freigabe wird angefragt …" : "Abgleich läuft …"
    defer {
      busy = false
      if refreshRequested {
        refreshRequested = false
        Task { await self.sync() }
      }
    }
    do {
      if connect || historyMode != nil {
        try await health.request(extended: historyMode != nil)
        status = "Abgleich läuft …"
        guard unlocked,
          change({ d in
            d.health = true
            if let allow = historyMode {
              var log = d.history ?? HealthHistory()
              log.enabled = true
              log.allowProfileHeight = allow
              d.history = log
            }
          })
        else { return }
      }
      let extended = diary.history?.enabled == true
      let (rows, size) = try await health.read()
      guard diary.health, unlocked else { return }
      if let size, (50...275).contains(size) {
        healthHeight = (size * 10).rounded() / 10
      } else {
        healthHeight = nil
      }
      guard
        change({ d in
          for row in rows
          where d.hidden[row.day] != row.uuid
            && (d.weights[row.day] == nil || d.imported[row.day] != nil)
          {
            d.weights[row.day] = row.kg
            d.imported[row.day] = row.uuid
          }
        })
      else { return }
      var sizes = [String: Double]()
      var indices = [String: Double]()
      if extended && health.bmiWritable {
        sizes = try await health.daily(health.height, unit: .meterUnit(with: .centi))
        indices = try await health.daily(health.index, unit: .count())
      }
      guard unlocked, diary.health else { return }
      let snapshot = diary
      let plan = HealthPlan(
        snapshot, today: Day.key(Date()),
        knownWeights: Dictionary(uniqueKeysWithValues: rows.map { ($0.day, $0.kg) }),
        knownBMI: indices, sizes: sizes)
      var notes = [String]()
      if health.writable {
        try await health.save(plan.weights, isBMI: false)
        if !plan.weights.isEmpty {
          guard
            change({ d in
              if d.history == nil { d.history = HealthHistory() }
              for (day, kg) in plan.weights where d.weights[day] == kg {
                d.history?.weights[day] = kg
                if d.pending[day] == snapshot.pending[day] { d.pending[day] = nil }
              }
            })
          else { return }
        }
      } else {
        notes.append("Schreibzugriff für Gewicht fehlt.")
      }
      if extended && unlocked && diary.health {
        if health.bmiWritable {
          let values = plan.indices.filter { diary.weights[$0.key] == snapshot.weights[$0.key] }
          try await health.save(values, isBMI: true)
          if !values.isEmpty {
            guard
              change({ d in
                for (day, bmi) in values where d.weights[day] == snapshot.weights[day] {
                  d.history?.indices[day] = bmi
                  d.history?.heights[day] = plan.heights[day]
                }
              })
            else { return }
          }
          if plan.missing > 0 {
            notes.append("Ohne passende Grösse: " + String(plan.missing) + " Tage.")
          }
        } else {
          notes.append("Schreibzugriff für BMI fehlt.")
        }
        if plan.conflicts > 0 {
          notes.append("Abweichende Health-Werte übersprungen: " + String(plan.conflicts) + ".")
        }
        if historyMode != nil {
          notes.insert(
            "An Health übertragen: " + String(health.writable ? plan.weights.count : 0)
            + " Gewichtswerte und " + String(health.bmiWritable ? plan.indices.count : 0)
            + " BMI-Werte.", at: 0)
        }
      }
      status =
        notes.isEmpty
        ? "Zuletzt abgeglichen um " + Date().formatted(date: .omitted, time: .shortened)
        : notes.joined(separator: " ")
    } catch {
      let e = error as NSError
      let reason = e.localizedDescription
      if reason.localizedCaseInsensitiveContains("entitlement") {
        status = "Dieser App-Version fehlt die HealthKit-Berechtigung. Bitte prüfe in TestFlight, ob ein Update verfügbar ist."
      } else if e.domain == NSCocoaErrorDomain && e.code == CocoaError.featureUnsupported.rawValue {
        status = "Apple Health ist auf diesem Gerät nicht verfügbar."
      } else {
        status = "Health konnte den Abgleich nicht abschliessen. " + reason
      }
      status += " (\(e.domain) \(e.code))"
    }
  }
  func reminder(_ minutes: Int?) async {
    let center = UNUserNotificationCenter.current()
    do {
      if let minutes {
        guard try await center.requestAuthorization(options: [.alert, .sound]) else {
          message = "Bitte erlaube Mitteilungen in den iPhone-Einstellungen."
          return
        }
        let content = UNMutableNotificationContent()
        content.title = "GewichTig"
        content.body = "Zeit für deinen Eintrag."
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(
          dateMatching: DateComponents(hour: minutes / 60, minute: minutes % 60), repeats: true)
        try await center.add(
          UNNotificationRequest(identifier: "daily", content: content, trigger: trigger))
      } else {
        center.removePendingNotificationRequests(withIdentifiers: ["daily"])
      }
      if change({ $0.reminder = minutes }) {
        message = minutes == nil ? "Erinnerung deaktiviert." : "Tägliche Erinnerung gespeichert."
      }
    } catch { message = "Erinnerung konnte nicht gespeichert werden." }
  }
}
