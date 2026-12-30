// Targets: App + Widget
import ActivityKit
import Foundation

enum ConnectionType: String, Codable, Hashable {
    case wifi = "Wi-Fi", cellular = "Cellular", other = "Other", offline = "Offline"
    var icon: String {
        switch self {
        case .wifi: "wifi"
        case .cellular: "antenna.radiowaves.left.and.right"
        case .other: "network"
        case .offline: "wifi.slash"
        }
    }
}

struct NetworkMonitorAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var down: Double          // bytes per second
        var up: Double
        var used: UInt64          // bytes this cycle
        var connection: ConnectionType
        var isPaused: Bool
    }
}

enum Format {
    static func speed(_ b: Double) -> String {
        if b >= 1_048_576 { return String(format: "%.1f MB/s", b / 1_048_576) }
        if b >= 1024 { return String(format: "%.0f KB/s", b / 1024) }
        return String(format: "%.0f B/s", b)
    }
    static func bytes(_ b: UInt64) -> String {
        Int64(clamping: b).formatted(.byteCount(style: .binary))
    }
}
