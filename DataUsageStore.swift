// Targets: App + Widget. Only the app writes, which avoids cross-process races.
import Foundation
import Observation

struct UsageData: Codable {
    var wifiDown: UInt64 = 0, wifiUp: UInt64 = 0
    var cellDown: UInt64 = 0, cellUp: UInt64 = 0
    var cycleStart: Date = .distantPast
    var lastSnapshot: Snapshot?

    var wifi: UInt64 { wifiDown + wifiUp }
    var cellular: UInt64 { cellDown + cellUp }
    var total: UInt64 { wifi + cellular }
}

@MainActor @Observable
final class DataUsageStore {
    static let appGroup = "group.com.example.netmeter"   // change to yours
    @ObservationIgnored private let defaults = UserDefaults(suiteName: appGroup)!
    private(set) var usage = UsageData()

    var resetDay: Int { didSet { defaults.set(resetDay, forKey: "resetDay"); usage.cycleStart = Self.cycleStart(for: .now, day: resetDay); save() } }
    var limitGB: Double { didSet { defaults.set(limitGB, forKey: "limitGB") } }

    init() {
        resetDay = defaults.object(forKey: "resetDay") as? Int ?? 1
        limitGB = defaults.object(forKey: "limitGB") as? Double ?? 20
        if let d = defaults.data(forKey: "usage"),
           let saved = try? JSONDecoder().decode(UsageData.self, from: d) { usage = saved }
        rollOverIfNeeded()
    }

    /// Adds traffic since the last snapshot, including time the app was suspended.
    /// A gap that spans the reset date is counted in the new cycle.
    func ingest(_ snapshot: Snapshot) -> (traffic: Traffic, seconds: TimeInterval) {
        rollOverIfNeeded()
        var traffic = Traffic()
        var seconds: TimeInterval = 0
        if let last = usage.lastSnapshot {
            traffic = NetworkMonitor.delta(from: last, to: snapshot)
            seconds = snapshot.date.timeIntervalSince(last.date)
        }
        usage.wifiDown += traffic.wifiDown; usage.wifiUp += traffic.wifiUp
        usage.cellDown += traffic.cellDown; usage.cellUp += traffic.cellUp
        usage.lastSnapshot = snapshot
        save()
        return (traffic, seconds)
    }

    func reset() {
        usage = UsageData(cycleStart: Self.cycleStart(for: .now, day: resetDay),
                          lastSnapshot: NetworkMonitor.snapshot())
        save()
    }

    private func rollOverIfNeeded() {
        let start = Self.cycleStart(for: .now, day: resetDay)
        guard start > usage.cycleStart else { return }
        usage = UsageData(cycleStart: start, lastSnapshot: usage.lastSnapshot)
    }

    /// Latest occurrence of `day`, clamped to short months (31 becomes Feb 28/29).
    static func cycleStart(for date: Date, day: Int, calendar: Calendar = .current) -> Date {
        func start(inMonthOf d: Date) -> Date {
            let first = calendar.dateInterval(of: .month, for: d)!.start
            let length = calendar.range(of: .day, in: .month, for: d)!.count
            return calendar.date(byAdding: .day, value: min(day, length) - 1, to: first)!
        }
        let this = start(inMonthOf: date)
        return this <= date ? this : start(inMonthOf: calendar.date(byAdding: .month, value: -1, to: date)!)
    }

    private func save() {
        if let d = try? JSONEncoder().encode(usage) { defaults.set(d, forKey: "usage") }
    }
}
