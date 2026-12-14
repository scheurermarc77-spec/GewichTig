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
  func sync(connect: Bool = false) async {
    guard unlocked, !busy, diary.health || connect else { return }
    busy = true
    defer { busy = false }
    do {
      if connect {
        try await health.request()
        guard change({ $0.health = true }) else { return }
      }
      repeat {
        guard diary.health, unlocked, health.writable else { break }
        let batch = diary.pending
        for (day, version) in batch {
          guard diary.health, unlocked else { return }
          guard diary.pending[day] == version, let kg = diary.weights[day] else { continue }
          try await health.save(day, kg: kg, version: version)
          guard change({ if $0.pending[day] == version { $0.pending[day] = nil } }) else { return }
        }
        let (rows, size) = try await health.read()
        guard diary.health, unlocked else { return }
        apply(rows, size)
      } while !diary.pending.isEmpty
      if diary.health && unlocked && !health.writable {
        let (rows, size) = try await health.read()
        guard diary.health, unlocked else { return }
        apply(rows, size)
        status = "Schreiben nicht erlaubt. Prüfe die Health-Freigaben."
      }
    } catch { status = "Abgleich nicht abgeschlossen. Prüfe Health und die Freigaben." }
  }
  private func apply(_ rows: [HealthRow], _ size: Double?) {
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
    status =
      rows.isEmpty
      ? "Keine Gewichte lesbar. Prüfe die Freigaben."
      : "Zuletzt geprüft um " + Date().formatted(date: .omitted, time: .shortened)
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
