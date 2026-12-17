import Foundation

struct HealthActivitySummary {
    let stepsToday: Int?
    let sleepHoursLastNight: Double?
    let latestRestingHeartRate: Double?
    let isAvailableOnThisBuild: Bool
    let statusMessage: String
}

protocol HealthIntegrationProviding {
    var isSupported: Bool { get }
    func requestPermissions() async -> Bool
    func saveWorkout(title: String, startDate: Date, endDate: Date, estimatedKcal: Double) async -> Bool
    func fetchRecentSummary() async -> HealthActivitySummary
}

#if FULL_CAPABILITIES && canImport(HealthKit)
import HealthKit

final class HealthKitService: HealthIntegrationProviding {
    private let store = HKHealthStore()

    var isSupported: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    func requestPermissions() async -> Bool {
        guard isSupported else { return false }
        var readTypes: Set<HKObjectType> = []
        if let steps = HKObjectType.quantityType(forIdentifier: .stepCount) { readTypes.insert(steps) }
        if let hr = HKObjectType.quantityType(forIdentifier: .restingHeartRate) { readTypes.insert(hr) }
        if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { readTypes.insert(sleep) }

        let shareTypes: Set<HKSampleType> = [HKObjectType.workoutType()]
        do {
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
            return true
        } catch {
            return false
        }
    }

    func saveWorkout(title: String, startDate: Date, endDate: Date, estimatedKcal: Double) async -> Bool {
        guard isSupported, endDate > startDate else { return false }
        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        config.locationType = .indoor

        let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: .local())
        do {
            try await builder.beginCollection(at: startDate)
            if estimatedKcal > 0, let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
                let quantity = HKQuantity(unit: .kilocalorie(), doubleValue: estimatedKcal)
                let sample = HKQuantitySample(type: energyType, quantity: quantity, start: startDate, end: endDate)
                try await builder.addSamples([sample])
            }
            try await builder.endCollection(at: endDate)
            let _ = try await builder.finishWorkout()
            return true
        } catch {
            return false
        }
    }

    func fetchRecentSummary() async -> HealthActivitySummary {
        guard isSupported else {
            return HealthActivitySummary(
                stepsToday: nil,
                sleepHoursLastNight: nil,
                latestRestingHeartRate: nil,
                isAvailableOnThisBuild: false,
                statusMessage: "HealthKit недоступен на этом устройстве."
            )
        }

        async let steps = fetchStepsToday()
        async let sleep = fetchSleepHours()
        async let rhr = fetchLatestRestingHeartRate()

        return await HealthActivitySummary(
            stepsToday: steps,
            sleepHoursLastNight: sleep,
            latestRestingHeartRate: rhr,
            isAvailableOnThisBuild: true,
            statusMessage: "Данные Apple Health используются только как ориентир активности и не заменяют субъективное самочувствие."
        )
    }

    private func fetchStepsToday() async -> Int? {
        guard let type = HKQuantityType.quantityType(forIdentifier: .stepCount) else { return nil }
        let start = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, _ in
                let value = stats?.sumQuantity()?.doubleValue(for: .count())
                continuation.resume(returning: value.map { Int($0) })
            }
            store.execute(query)
        }
    }

    private func fetchSleepHours() async -> Double? {
        guard let type = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) else { return nil }
        let start = Calendar.current.date(byAdding: .hour, value: -24, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: 30, sortDescriptors: nil) { _, samples, _ in
                let totalSeconds = (samples as? [HKCategorySample])?.filter { sample in
                    sample.value != HKCategoryValueSleepAnalysis.inBed.rawValue
                }.reduce(0.0) { acc, s in
                    acc + s.endDate.timeIntervalSince(s.startDate)
                } ?? 0
                continuation.resume(returning: totalSeconds > 0 ? (totalSeconds / 3600.0) : nil)
            }
            store.execute(query)
        }
    }

    private func fetchLatestRestingHeartRate() async -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: .restingHeartRate) else { return nil }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                let sample = samples?.first as? HKQuantitySample
                let bpm = sample?.quantity.doubleValue(for: HKUnit(from: "count/min"))
                continuation.resume(returning: bpm)
            }
            store.execute(query)
        }
    }
}
#endif

final class UnavailableHealthService: HealthIntegrationProviding {
    var isSupported: Bool { false }

    func requestPermissions() async -> Bool { false }

    func saveWorkout(title: String, startDate: Date, endDate: Date, estimatedKcal: Double) async -> Bool { false }

    func fetchRecentSummary() async -> HealthActivitySummary {
        HealthActivitySummary(
            stepsToday: nil,
            sleepHoursLastNight: nil,
            latestRestingHeartRate: nil,
            isAvailableOnThisBuild: false,
            statusMessage: "Сборка без Apple Health (совместима с бесплатной установкой через AltStore / Sideloadly). Приложение полностью работает автономно."
        )
    }
}

enum HealthServiceProvider {
    static func makeService() -> any HealthIntegrationProviding {
        #if FULL_CAPABILITIES && canImport(HealthKit)
        return HealthKitService()
        #else
        return UnavailableHealthService()
        #endif
    }
}
