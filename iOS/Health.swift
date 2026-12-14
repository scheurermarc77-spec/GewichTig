import Foundation
import HealthKit

struct HealthRow {
  let day: String
  let kg: Double
  let uuid: String
}
final class HealthBridge {
  let store = HKHealthStore()
  let mass = HKQuantityType.quantityType(forIdentifier: .bodyMass)!
  let height = HKQuantityType.quantityType(forIdentifier: .height)!
  let index = HKQuantityType.quantityType(forIdentifier: .bodyMassIndex)!
  var bmiWritable: Bool { store.authorizationStatus(for: index) == .sharingAuthorized }
  var writable: Bool { store.authorizationStatus(for: mass) == .sharingAuthorized }
  func request(extended: Bool) async throws {
    guard HKHealthStore.isHealthDataAvailable() else { throw CocoaError(.featureUnsupported) }
    if extended {
      try await store.requestAuthorization(toShare: [mass, index], read: [mass, height, index])
    } else {
      try await store.requestAuthorization(toShare: [mass], read: [mass, height])
    }
  }
  func samples(_ type: HKQuantityType, limit: Int) async throws -> [HKQuantitySample] {
    try await withCheckedThrowingContinuation { continuation in
      let predicate = HKQuery.predicateForSamples(
        withStart: nil, end: Date(), options: .strictEndDate)
      let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
      store.execute(
        HKSampleQuery(sampleType: type, predicate: predicate, limit: limit, sortDescriptors: [sort])
        { _, result, error in
          if let error {
            continuation.resume(throwing: error)
          } else {
            continuation.resume(returning: result as? [HKQuantitySample] ?? [])
          }
        })
    }
  }
  func read() async throws -> ([HealthRow], Double?) {
    let size = try await samples(height, limit: 1).first?.quantity.doubleValue(
      for: .meterUnit(with: .centi))
    let list = try await samples(mass, limit: HKObjectQueryNoLimit)
    var seen = Set<String>()
    var rows = [HealthRow]()
    for sample in list {
      let day = sample.metadata?["GewichTigDay"] as? String ?? Day.key(sample.startDate)
      let kg = (sample.quantity.doubleValue(for: .gramUnit(with: .kilo)) * 10).rounded() / 10
      guard Day.date(day) != nil, day <= Day.key(Date()), (0.1...999.9).contains(kg),
        seen.insert(day).inserted
      else { continue }
      rows.append(HealthRow(day: day, kg: kg, uuid: sample.uuid.uuidString))
    }
    return (rows, size)
  }
  func daily(_ type: HKQuantityType, unit: HKUnit) async throws -> [String: Double] {
    let list = try await samples(type, limit: HKObjectQueryNoLimit)
    var result = [String: Double]()
    for row in list {
      let day = row.metadata?["GewichTigDay"] as? String ?? Day.key(row.startDate)
      if result[day] == nil { result[day] = row.quantity.doubleValue(for: unit) }
    }
    return result
  }
  func save(_ rows: [String: Double], isBMI: Bool) async throws {
    let now = Date()
    let version = Int(now.timeIntervalSince1970 * 1000)
    let samples = rows.compactMap { day, value -> HKQuantitySample? in
      guard let date = Day.date(day) else { return nil }
      let stamp = day == Day.key(now) ? now : date
      let unit: HKUnit = isBMI ? .count() : .gramUnit(with: .kilo)
      return HKQuantitySample(
        type: isBMI ? index : mass, quantity: HKQuantity(unit: unit, doubleValue: value),
        start: stamp, end: stamp,
        metadata: [
          HKMetadataKeySyncIdentifier: (isBMI ? "GewichTig-BMI-" : "GewichTig-") + day,
          HKMetadataKeySyncVersion: version, HKMetadataKeyWasUserEntered: !isBMI,
          "GewichTigDay": day,
        ])
    }
    if !samples.isEmpty { try await store.save(samples) }
  }
}
