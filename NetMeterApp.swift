// Target: App only
import ActivityKit
import BackgroundTasks
import Network
import SwiftUI

@main
struct NetMeterApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup { ContentView(model: model) }
            .onChange(of: phase) { _, new in
                if new == .active { model.enterForeground() }
                if new == .background { model.enterBackground() }
            }
            .backgroundTask(.appRefresh(AppModel.refreshID)) { await model.backgroundRefresh() }
    }
}

@MainActor @Observable
final class AppModel {
    static let refreshID = "com.example.netmeter.refresh"   // match Info.plist
    let store = DataUsageStore()
    private(set) var down = 0.0
    private(set) var up = 0.0
    private(set) var connection = ConnectionType.offline
    private(set) var isLive = false
    var errorMessage: String?

    private var activity = Activity<NetworkMonitorAttributes>.activities.first
    private let path = NWPathMonitor()
    private var loop: Task<Void, Never>?
    private var grace: Task<Void, Never>?
    private var bgTask = UIBackgroundTaskIdentifier.invalid

    init() {
        isLive = activity != nil
        path.pathUpdateHandler = { [weak self] p in
            let type: ConnectionType = p.status != .satisfied ? .offline
                : p.usesInterfaceType(.wifi) ? .wifi
                : p.usesInterfaceType(.cellular) ? .cellular : .other
            Task { @MainActor in self?.connection = type }
        }
        path.start(queue: .global(qos: .utility))
    }

    func enterForeground() {
        grace?.cancel(); endBackgroundTask()
        // The system or the user may have ended the activity while we were away.
        activity = Activity<NetworkMonitorAttributes>.activities.first { $0.activityState == .active || $0.activityState == .stale }
        isLive = activity != nil
        guard loop == nil else { return }
        loop = Task {
            while !Task.isCancelled {
                await tick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// Keeps sampling for the short grace period iOS grants, then marks data as paused.
    func enterBackground() {
        scheduleRefresh()
        bgTask = UIApplication.shared.beginBackgroundTask { [weak self] in
            MainActor.assumeIsolated { self?.stopLoop(); self?.endBackgroundTask() }
        }
        grace = Task {
            try? await Task.sleep(for: .seconds(isLive ? 25 : 0))
            guard !Task.isCancelled else { return }
            stopLoop()
            await push(paused: true)
            endBackgroundTask()
        }
    }

    func backgroundRefresh() async {
        scheduleRefresh()
        if let snap = NetworkMonitor.snapshot() { _ = store.ingest(snap) }
        await push(paused: true)
    }

    func toggleActivity() async {
        if let activity {
            await activity.end(nil, dismissalPolicy: .immediate)
            self.activity = nil
        } else if !ActivityAuthorizationInfo().areActivitiesEnabled {
            errorMessage = "Turn on Live Activities for this app in Settings."
        } else {
            do {
                activity = try Activity.request(attributes: NetworkMonitorAttributes(),
                                                content: content(paused: false), pushType: nil)
                errorMessage = nil
            } catch { errorMessage = error.localizedDescription }
        }
        isLive = activity != nil
    }

    private func tick() async {
        guard let snap = NetworkMonitor.snapshot() else { return }
        let (t, seconds) = store.ingest(snap)
        // After a long gap, count the bytes but don't report them as current speed.
        let valid = seconds > 0 && seconds < 3
        down = valid ? Double(t.down) / seconds : 0
        up = valid ? Double(t.up) / seconds : 0
        await push(paused: false)
    }

    private func content(paused: Bool) -> ActivityContent<NetworkMonitorAttributes.ContentState> {
        .init(state: .init(down: down, up: up, used: store.usage.total,
                           connection: connection, isPaused: paused),
              staleDate: paused ? nil : .now.addingTimeInterval(5))
    }

    private func push(paused: Bool) async { await activity?.update(content(paused: paused)) }
    private func stopLoop() { loop?.cancel(); loop = nil }
    private func endBackgroundTask() {
        guard bgTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(bgTask); bgTask = .invalid
    }
    private func scheduleRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshID)
        request.earliestBeginDate = .now.addingTimeInterval(15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
