import Foundation
#if os(iOS)
import HealthKit

/// Reads miles walked and run each day from Apple Health. It only reads, and only this one number.
enum Walking {
    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Miles for each day from `from` (like "2027-01-01") to now. Days without any are left out.
    static func miles(from: String) async throws -> [String: Double] {
        let parts = from.split(separator: "-").compactMap { Int($0) }
        let calendar = Calendar(identifier: .gregorian)
        guard isAvailable, parts.count == 3,
              let start = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return [:] }
        let health = HKHealthStore(), distance = HKQuantityType(.distanceWalkingRunning)
        try await health.requestAuthorization(toShare: [], read: [distance])
        // Health itself removes double counting between an iPhone and a watch.
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: distance, predicate: HKQuery.predicateForSamples(withStart: start, end: nil)),
            options: .cumulativeSum, anchorDate: start, intervalComponents: DateComponents(day: 1))
        var days: [String: Double] = [:]
        for day in try await query.result(for: health).statistics() {
            guard let miles = day.sumQuantity()?.doubleValue(for: .mile()), miles > 0 else { continue }
            let date = calendar.dateComponents([.year, .month, .day], from: day.startDate)
            days[String(format: "%04d-%02d-%02d", date.year ?? 0, date.month ?? 0, date.day ?? 0)] = miles
        }
        return days
    }
}
#else
/// A Mac has no Apple Health. Its miles arrive from the iPhone through iCloud.
enum Walking {
    static let isAvailable = false
    static func miles(from: String) async throws -> [String: Double] { [:] }
}
#endif
