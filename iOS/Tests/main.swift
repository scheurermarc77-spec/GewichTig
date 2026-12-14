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
