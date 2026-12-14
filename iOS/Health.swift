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
  var writable: Bool { store.authorizationStatus(for: mass) == .sharingAuthorized }
  func request() async throws {
    guard HKHealthStore.isHealthDataAvailable() else { throw CocoaError(.featureUnsupported) }
    try await store.requestAuthorization(toShare: [mass], read: [mass, height])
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
  func save(_ d: String, kg: Double, version: Int) async throws {
    guard let date = Day.date(d) else { return }
    let stamp = d == Day.key(Date()) ? Date() : date
    let value = HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kg)
    let sample = HKQuantitySample(
      type: mass, quantity: value, start: stamp, end: stamp,
      metadata: [
        HKMetadataKeySyncIdentifier: "GewichTig-" + d, HKMetadataKeySyncVersion: version,
        HKMetadataKeyWasUserEntered: true, "GewichTigDay": d,
      ])
    try await store.save(sample)
  }
}
