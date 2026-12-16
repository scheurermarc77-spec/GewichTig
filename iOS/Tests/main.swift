import Foundation

let table = try JSONDecoder().decode(
  [String: [[Double]]].self, from: Data(contentsOf: URL(fileURLWithPath: "Curves.json")))
let day = "2026-12-14"
func calc(_ cm: Double, _ kg: Double) -> BMI {
  BMI(Profile(cm: cm), Reading(id: day, kg: kg), tables: table)!
}
precondition(calc(175, 82).goal == "76.5 kg")
precondition(calc(175, 50).goal == "56.7 kg")
precondition(calc(200, 100).goal == "99.9 kg")
precondition(calc(200, 74).goal == "Im Zielbereich")
for sex in ["1", "2"] {
  precondition(table[sex]?.count == 216)
  let p = Profile(cm: 160, birth: "2006-12-15", sex: sex)
  precondition(BMI(p, Reading(id: day, kg: 60), tables: table)?.adult == false)
  precondition(BMI(p, Reading(id: "2026-12-15", kg: 60), tables: table)?.adult == true)
}
let old = try Backup.parse(Data(#"{"2024-02-29":72.5}"#.utf8))
precondition(old.weights.count == 1)
precondition((try? Backup.parse(Data(#"{"2023-02-29":72.5}"#.utf8))) == nil)
var diary = Diary()
diary.health = true
diary.record(day, 70)
diary.record(day, 72)
let copy = try JSONDecoder().decode(Diary.self, from: JSONEncoder().encode(diary))
precondition(copy.readings.count == 1 && copy.weights[day] == 72 && copy.pending[day] != nil)
diary.remove(day)
precondition(diary.weights.isEmpty && diary.pending.isEmpty)
print("GewichTig tests passed")
for mm in 500...2750 {
  let cm = Double(mm) / 10
  let lo = (185 * mm * mm + 999999) / 1_000_000
  let hi = (250 * mm * mm - 1) / 1_000_000
  for tenth in [lo - 1, lo, hi, hi + 1] {
    let b = calc(cm, Double(tenth) / 10)
    precondition((b.goal == "Im Zielbereich") == ((lo...hi).contains(tenth)))
    precondition((b.status == "Im Bereich") == ((lo...hi).contains(tenth)))
  }
}
let native = Backup(weights: old.weights, profile: Profile(cm: 171.5))
let restored = try Backup.parse(JSONEncoder().encode(native))
precondition(restored.weights == old.weights && restored.profile?.cm == 171.5)
print("All 9004 target boundaries and native import passed")

precondition(number(72.5) == "72.5")
precondition(number(22.34, 2) == "22.34")
precondition(decimalInput("72,") == "72.")
precondition(decimal("72.5") == decimal("72,5") && decimal("72.5") == 72.5)
precondition(decimalInput("175,5") == "175.5")
print("Decimal point tests passed")

let legacy = try JSONDecoder().decode(
  Diary.self,
  from: Data(
    #"{"weights":{"2024-01-02":72.5},"health":true,"locked":false,"pending":{},"imported":{},"hidden":{}}"#
      .utf8))
var historyDiary = legacy
let earlier = "2024-01-02"
func plan(
  _ weights: [String: Double] = [:], _ indices: [String: Double] = [:],
  _ heights: [String: Double] = [:]
) -> HealthPlan {
  HealthPlan(historyDiary, today: day, knownWeights: weights, knownBMI: indices, sizes: heights)
}
precondition(plan().weights.isEmpty && plan().indices.isEmpty)
historyDiary.profile = Profile(cm: 175)
historyDiary.history = HealthHistory(enabled: true)
precondition(plan().weights[earlier] == 72.5 && plan().indices.isEmpty && plan().missing == 1)
historyDiary.history?.allowProfileHeight = true
precondition(plan().indices[earlier] == 23.67)
precondition(plan([:], [:], [earlier: 170]).indices[earlier] == 25.09)
precondition(
  plan([earlier: 72.5], [earlier: 22]).weights.isEmpty
    && plan([earlier: 72.5], [earlier: 22]).indices.isEmpty)
precondition(plan([earlier: 80]).conflicts == 1 && plan([earlier: 80]).indices.isEmpty)
historyDiary.history?.weights[earlier] = 72.5
historyDiary.history?.indices[earlier] = 25.09
historyDiary.history?.heights[earlier] = 170
precondition(plan().weights.isEmpty && plan().indices.isEmpty)
historyDiary.record(earlier, 72.3)
precondition(plan().weights[earlier] == 72.3 && plan().indices[earlier] == 25.02)
historyDiary.remove(earlier)
precondition(plan().weights.isEmpty && plan().indices.isEmpty)
historyDiary.weights[earlier] = 60
historyDiary.imported[earlier] = "external"
historyDiary.profile = Profile(cm: 165, birth: "2010-01-01", sex: "1")
precondition(plan().weights.isEmpty && plan().indices.isEmpty)
precondition(plan([:], [:], [earlier: 150]).indices[earlier] == 26.67)
print("Health history, consent, height selection and update tests passed")

let comparisonDay = "2024-03-31"
let comparisonWeights = [comparisonDay: 72.4, "2024-03-30": 72.5, "2024-03-24": 72.1,
                         "2024-02-29": 72.4, "2023-09-30": 72.9]
precondition(WeightPeriod.allCases.map { $0.difference(comparisonWeights, on: comparisonDay) }
  == ["-0.1 kg", "+0.3 kg", "0.0 kg", "-0.5 kg", "–"])
precondition(WeightPeriod.year.reference("2024-02-29") == "2023-02-28")
precondition(WeightPeriod.today.difference(comparisonWeights, on: "2024-04-01") == "–")

 // Read the original diary format without optional Health history, then simulate an update.
func testDiaryUpgrade() throws {
  let fixture = #"""
  {"weights":{"2024-02-29":72.5,"2026-12-13":72.1},"profile":{"cm":175},
   "locked":true,"health":true,"reminder":480,"pending":{"2026-12-13":123},
   "imported":{"2024-02-29":"sample"},"hidden":{"2024-01-01":"hidden"}}
  """#
  let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: file) }
  try Data(fixture.utf8).write(to: file)
  var saved = try JSONDecoder().decode(Diary.self, from: Data(contentsOf: file))
  precondition(Diary.validWeights(saved.weights) && saved.profile?.valid == true)
  saved.record("2026-12-14", 71.9)
  try JSONEncoder().encode(saved).write(to: file, options: .atomic)
  let reopened = try JSONDecoder().decode(Diary.self, from: Data(contentsOf: file))
  precondition(reopened.weights == ["2024-02-29":72.5,"2026-12-13":72.1,"2026-12-14":71.9])
  precondition(reopened.profile?.cm == 175 && reopened.locked && reopened.health)
  precondition(reopened.reminder == 480 && reopened.pending["2026-12-13"] == 123)
  precondition(reopened.imported["2024-02-29"] == "sample" && reopened.hidden["2024-01-01"] == "hidden")
}
try testDiaryUpgrade()
print("Diary upgrade and persistence passed")
