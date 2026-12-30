// Target: Widget only
import ActivityKit
import SwiftUI
import WidgetKit

@main
struct NetMeterWidgets: WidgetBundle {
    var body: some Widget { NetworkMonitorLiveActivity() }
}

private struct Speed: View {
    let arrow: String, value: Double, paused: Bool, color: Color
    var body: some View {
        Text("\(arrow) \(paused ? "—" : Format.speed(value))")
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            .foregroundStyle(paused ? .secondary : color)
    }
}

struct NetworkMonitorLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NetworkMonitorAttributes.self) { context in
            // Lock Screen and banner
            let s = context.state
            let paused = s.isPaused || context.isStale
            VStack(alignment: .leading, spacing: 8) {
                Label(s.connection.rawValue, systemImage: s.connection.icon).font(.caption)
                HStack {
                    Speed(arrow: "↓", value: s.down, paused: paused, color: .cyan)
                    Spacer()
                    Speed(arrow: "↑", value: s.up, paused: paused, color: .orange)
                }.font(.title2.bold())
                Text(paused ? "Used: \(Format.bytes(s.used)) · Paused, open app to resume"
                            : "Used: \(Format.bytes(s.used))")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding()
            .activityBackgroundTint(.black.opacity(0.8))
            .activitySystemActionForegroundColor(.white)
            .foregroundStyle(.white)
        } dynamicIsland: { context in
            let s = context.state
            let paused = s.isPaused || context.isStale
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Speed(arrow: "↓", value: s.down, paused: paused, color: .cyan).font(.headline)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Speed(arrow: "↑", value: s.up, paused: paused, color: .orange).font(.headline)
                }
                DynamicIslandExpandedRegion(.center) {
                    Image(systemName: s.connection.icon).accessibilityLabel(s.connection.rawValue)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Used: \(Format.bytes(s.used))\(paused ? " · Paused" : "")").font(.subheadline)
                }
            } compactLeading: {
                Speed(arrow: "↓", value: s.down, paused: paused, color: .cyan)
                    .font(.caption2).frame(maxWidth: 64)
            } compactTrailing: {
                Speed(arrow: "↑", value: s.up, paused: paused, color: .orange)
                    .font(.caption2).frame(maxWidth: 64)
            } minimal: {
                Image(systemName: paused ? "pause.circle" : (s.down >= s.up ? "arrow.down.circle" : "arrow.up.circle"))
                    .foregroundStyle(paused ? .gray : (s.down >= s.up ? .cyan : .orange))
            }
        }
    }
}
