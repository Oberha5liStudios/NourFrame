import Flutter
import HealthKit
import UIKit

final class HealthBridge {
  private let store = HKHealthStore()
  private let channel: FlutterMethodChannel
  private let quantities: [String: (HKQuantityTypeIdentifier, HKUnit)] = [
    "steps": (.stepCount, .count()), "distance": (.distanceWalkingRunning, .meter()),
    "activeEnergy": (.activeEnergyBurned, .kilocalorie()),
    "weight": (.bodyMass, .gramUnit(with: .kilo)),
    "bodyFat": (.bodyFatPercentage, .percent()),
    "heartRate": (.heartRate, HKUnit.count().unitDivided(by: .minute())),
    "restingHeartRate": (.restingHeartRate, HKUnit.count().unitDivided(by: .minute())),
  ]
  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "nourframe/health", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result: result) }
  }
  private func type(_ key: String) -> HKSampleType? {
    if key == "workouts" { return .workoutType() }
    if key == "sleep" { return HKObjectType.categoryType(forIdentifier: .sleepAnalysis) }
    return quantities[key].flatMap { HKObjectType.quantityType(forIdentifier: $0.0) }
  }
  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let finish: FlutterResult = { value in DispatchQueue.main.async { result(value) } }
    if call.method == "status" {
      result(HKHealthStore.isHealthDataAvailable() ? "available" : "unavailable")
      return
    }
    guard HKHealthStore.isHealthDataAvailable() else {
      result(FlutterError(code: "unavailable", message: "HealthKit is unavailable.", details: nil))
      return
    }
    switch call.method {
    case "revoke":
      // Read authorization is controlled in Apple Health. Flutter has cleared the local selection.
      result(nil)
    case "settings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    case "request":
      let keys = args["categories"] as? [String] ?? []
      store.requestAuthorization(toShare: [], read: Set(keys.compactMap(type))) { completed, _ in
        if completed {
          finish(keys)
        } else {
          finish(
            FlutterError(
              code: "unavailable", message: "Health authorization was interrupted.", details: nil))
        }
      }
    case "read":
      guard let metric = args["metric"] as? String, let sampleType = type(metric),
        let a = args["from"] as? NSNumber, let b = args["to"] as? NSNumber
      else {
        result(FlutterError(code: "invalid", message: "Invalid health query.", details: nil))
        return
      }
      let start = Date(timeIntervalSince1970: a.doubleValue / 1000)
      let end = Date(timeIntervalSince1970: b.doubleValue / 1000)
      let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
      if ["steps", "distance", "activeEnergy", "restingHeartRate", "heartRate"].contains(metric),
        let quantity = sampleType as? HKQuantityType, let unit = quantities[metric]?.1
      {
        let isAverage = ["restingHeartRate", "heartRate"].contains(metric)
        let query = HKStatisticsCollectionQuery(
          quantityType: quantity, quantitySamplePredicate: predicate,
          options: isAverage ? .discreteAverage : .cumulativeSum,
          anchorDate: Calendar.current.startOfDay(for: start),
          intervalComponents: DateComponents(day: 1))
        query.initialResultsHandler = { [weak self] query, collection, error in
          self?.store.stop(query)
          guard let collection = collection, error == nil else {
            finish(
              FlutterError(
                code: "unavailable", message: "HealthKit could not read this category.",
                details: nil))
            return
          }
          var rows = [[String: Any]]()
          collection.enumerateStatistics(from: start, to: end) { stat, _ in
            if let v = (isAverage ? stat.averageQuantity() : stat.sumQuantity()),
              stat.startDate < end, stat.endDate > start
            {
              rows.append(
                Self.row(
                  "\(metric)/\(Int(stat.startDate.timeIntervalSince1970))", "HealthKit",
                  stat.startDate, min(end, stat.endDate), v.doubleValue(for: unit), ""))
            }
          }
          finish(["status": "ok", "records": rows])
        }
        store.execute(query)
        return
      }
      let query = HKSampleQuery(
        sampleType: sampleType, predicate: predicate, limit: HKObjectQueryNoLimit,
        sortDescriptors: nil
      ) { [weak self] _, samples, error in
        guard error == nil, let samples = samples else {
          finish(
            FlutterError(
              code: "unavailable", message: "HealthKit could not read this category.", details: nil)
          )
          return
        }
        let rows = samples.compactMap { s -> [String: Any]? in
          let source = s.sourceRevision.source.bundleIdentifier
          if let q = s as? HKQuantitySample, let unit = self?.quantities[metric]?.1 {
            return Self.row(
              s.uuid.uuidString, source, s.startDate, s.endDate,
              q.quantity.doubleValue(for: unit) * (metric == "bodyFat" ? 100 : 1), "")
          }
          if let w = s as? HKWorkout {
            let label: String
            switch w.workoutActivityType {
            case .walking: label = "Walking"
            case .running: label = "Running"
            case .cycling: label = "Cycling"
            case .traditionalStrengthTraining, .functionalStrengthTraining:
              label = "Strength training"
            default: label = "Exercise"
            }
            return Self.row(s.uuid.uuidString, source, s.startDate, s.endDate, 0, label)
          }
          if let sleep = s as? HKCategorySample, [1, 3, 4, 5].contains(sleep.value) {
            return Self.row(s.uuid.uuidString, source, s.startDate, s.endDate, 0, "Asleep")
          }
          return nil
        }
        finish(["status": "ok", "records": rows])
      }
      store.execute(query)
    default: result(FlutterMethodNotImplemented)
    }
  }
  private static func row(
    _ id: String, _ source: String, _ start: Date, _ end: Date, _ value: Double, _ label: String
  ) -> [String: Any] {
    [
      "id": id, "source": source, "start": Int64(start.timeIntervalSince1970 * 1000),
      "end": Int64(end.timeIntervalSince1970 * 1000), "value": value, "label": label,
    ]
  }
}
