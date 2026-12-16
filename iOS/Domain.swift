import Foundation

enum Day {
  static var calendar: Calendar { Calendar(identifier: .gregorian) }
  static func key(_ d: Date) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
  }
  static func date(_ s: String) -> Date? {
    let a = s.split(separator: "-").compactMap { Int($0) }
    guard a.count == 3, (1...9999).contains(a[0]), (1...12).contains(a[1]), (1...31).contains(a[2]),
      let d = calendar.date(from: DateComponents(year: a[0], month: a[1], day: a[2], hour: 12)),
      key(d) == s
    else { return nil }
    return d
  }
  static func label(_ s: String) -> String {
    guard let d = date(s) else { return s }
    return d.formatted(
      .dateTime.day().month(.abbreviated).year().locale(Locale(identifier: "de_CH")))
  }
}
func number(_ n: Double, _ digits: Int = 1) -> String {
  String(format: "%.*f", locale: Locale(identifier: "en_US_POSIX"), digits, n)
}
func decimalInput(_ text: String) -> String {
  text.replacingOccurrences(of: ",", with: ".")
}
func decimal(_ s: String) -> Double? {
  Double(decimalInput(s).trimmingCharacters(in: .whitespacesAndNewlines))
}
struct Reading: Identifiable {
  let id: String
  let kg: Double
  var date: Date { Day.date(id)! }
}
struct Profile: Codable {
  var cm: Double
  var birth: String?
  var sex: String?
  func months(_ day: String) -> Int? {
    guard let birth else { return 240 }
    guard let a = Day.date(birth), let b = Day.date(day) else { return nil }
    return Day.calendar.dateComponents([.month], from: a, to: b).month
  }
  var valid: Bool {
    (50...275).contains(cm)
      && (birth == nil || (Day.date(birth!) != nil && (sex == "1" || sex == "2")))
  }
}
struct BMI {
  let score, low, high: Double
  let adult: Bool
  let range: String
  let goal: String?
  static let curves: [String: [[Double]]] = {
    guard let url = Bundle.main.url(forResource: "Curves", withExtension: "json"),
      let d = try? Data(contentsOf: url)
    else { return [:] }
    return (try? JSONDecoder().decode([String: [[Double]]].self, from: d)) ?? [:]
  }()
  init?(_ p: Profile, _ r: Reading, tables: [String: [[Double]]] = BMI.curves) {
    guard p.valid, let age = p.months(r.id), age >= 24 else { return nil }
    adult = age >= 240
    let square = Int((p.cm * 10).rounded()) * Int((p.cm * 10).rounded())
    score = r.kg * 1_000_000 / Double(square)
    if adult {
      low = 18.5
      high = 25
      let minT = (185 * square + 999999) / 1_000_000
      let maxT = (250 * square - 1) / 1_000_000
      range = number(Double(minT) / 10) + "–" + number(Double(maxT) / 10) + " kg"
      let t = Int((r.kg * 10).rounded())
      goal =
        (minT...maxT).contains(t)
        ? "Im Zielbereich" : number(Double(min(max(t, minT), maxT)) / 10) + " kg"
    } else {
      guard let rows = tables[p.sex ?? ""], rows.indices.contains(age - 24),
        rows[age - 24].count == 2
      else { return nil }
      low = rows[age - 24][0]
      high = rows[age - 24][1]
      range = ""
      goal = nil
    }
  }
  var status: String {
    score < low ? "Unter dem Bereich" : score >= high ? "Über dem Bereich" : "Im Bereich"
  }
  var display: String {
    for bound in [low, high] where score < bound && number(score, 2) == number(bound, 2) {
      return "< " + number(bound, 2)
    }
    return number(score, 2)
  }
}
struct Diary: Codable {
  var history: HealthHistory?
  var weights: [String: Double] = [:]
  var profile: Profile?
  var health = false
  var locked = false
  var reminder: Int?
  var pending: [String: Int] = [:]
  var imported: [String: String] = [:]
  var hidden: [String: String] = [:]
  var readings: [Reading] { weights.keys.sorted().map { Reading(id: $0, kg: weights[$0]!) } }
  static func validWeights(_ values: [String: Double]) -> Bool {
    values.allSatisfy { day, v in
      Day.date(day) != nil && (0.1...999.9).contains(v)
        && abs((v * 10).rounded() - v * 10) < 0.000001
    }
  }
  mutating func record(_ day: String, _ kg: Double) {
    weights[day] = kg
    if let uuid = imported.removeValue(forKey: day) { hidden[day] = uuid }
    if health { pending[day] = Int(Date().timeIntervalSince1970 * 1000) }
  }
  mutating func remove(_ day: String) {
    history?.weights[day] = nil
    history?.indices[day] = nil
    history?.heights[day] = nil
    weights[day] = nil
    pending[day] = nil
    if let uuid = imported.removeValue(forKey: day) { hidden[day] = uuid }
  }
}
struct Backup: Codable {
  var weights: [String: Double]
  var profile: Profile?
  static func parse(_ bytes: Data) throws -> Backup {
    let decoder = JSONDecoder()
    let b: Backup
    if let old = try? decoder.decode([String: Double].self, from: bytes) {
      b = Backup(weights: old)
    } else {
      b = try decoder.decode(Self.self, from: bytes)
    }
    guard Diary.validWeights(b.weights), b.weights.keys.allSatisfy({ $0 <= Day.key(Date()) }),
      b.profile?.valid != false, !b.weights.isEmpty || b.profile != nil
    else { throw CocoaError(.fileReadCorruptFile) }
    return b
  }
}

// Optional so that the first TestFlight version's diary remains readable.
struct HealthHistory: Codable {
  var enabled = false
  var allowProfileHeight = false
  var weights: [String: Double] = [:]
  var indices: [String: Double] = [:]
  var heights: [String: Double] = [:]
}

struct HealthPlan {
  var weights: [String: Double] = [:]
  var indices: [String: Double] = [:]
  var heights: [String: Double] = [:]
  var missing = 0
  var conflicts = 0

  init(
    _ d: Diary, today: String, knownWeights: [String: Double], knownBMI: [String: Double],
    sizes: [String: Double]
  ) {
    let history = d.history ?? HealthHistory()
    for (day, kg) in d.weights where day <= today {
      let manual = d.pending[day] != nil
      guard manual || history.enabled else { continue }
      if d.imported[day] == nil {
        if manual || (knownWeights[day] == nil && history.weights[day] != kg) {
          weights[day] = kg
        } else if let other = knownWeights[day], other != kg, history.weights[day] != kg {
          conflicts += 1
          continue
        }
      }
      guard history.enabled else { continue }
      let cm: Double?
      if let saved = history.heights[day], history.indices[day] != nil && day != today {
        cm = saved
      } else if day == today, let profile = d.profile {
        cm = profile.cm
      } else if let measured = sizes[day] {
        cm = measured
      } else if history.allowProfileHeight, let p = d.profile, p.birth == nil {
        cm = p.cm
      } else {
        cm = nil
      }
      guard let cm, (50...275).contains(cm) else {
        missing += 1
        continue
      }
      let bmi = (kg * 1_000_000 / (cm * cm)).rounded() / 100
      guard bmi.isFinite, bmi > 0 else {
        missing += 1
        continue
      }
      if let previous = history.indices[day] {
        if previous == bmi { continue }
      } else if knownBMI[day] != nil {
        continue
      }
      indices[day] = bmi
      heights[day] = cm
    }
  }
}

enum WeightPeriod: String, CaseIterable {
  case today = "Heute", week = "Woche", month = "Monat", halfYear = "6 Monate", year = "Jahr"

  func reference(_ day: String) -> String {
    let offset: DateComponents
    switch self {
    case .today: offset = DateComponents(day: -1)
    case .week: offset = DateComponents(day: -7)
    case .month: offset = DateComponents(month: -1)
    case .halfYear: offset = DateComponents(month: -6)
    case .year: offset = DateComponents(year: -1)
    }
    return Day.key(Day.calendar.date(byAdding: offset, to: Day.date(day)!)!)
  }

  func difference(_ weights: [String: Double], on day: String) -> String {
    guard let current = weights[day], let previous = weights[reference(day)] else { return "–" }
    let change = ((current - previous) * 10).rounded() / 10
    return (change > 0 ? "+" : "") + number(change == 0 ? 0 : change) + " kg"
  }
}
