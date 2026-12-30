// Targets: App + Widget
import Foundation
import Darwin

struct InterfaceCounters: Codable { var rx: UInt32; var tx: UInt32 }

struct Snapshot: Codable {
    var interfaces: [String: InterfaceCounters]
    var bootTime: TimeInterval
    var date: Date
}

struct Traffic {
    var wifiDown: UInt64 = 0, wifiUp: UInt64 = 0
    var cellDown: UInt64 = 0, cellUp: UInt64 = 0
    var down: UInt64 { wifiDown + cellDown }
    var up: UInt64 { wifiUp + cellUp }
}

enum NetworkMonitor {
    /// Reads link-layer byte counters for Wi-Fi (en0) and cellular (pdp_ip*).
    static func snapshot() -> Snapshot? {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0 else { return nil }
        defer { freeifaddrs(head) }

        var result: [String: InterfaceCounters] = [:]
        var cursor = head
        while let entry = cursor?.pointee {
            defer { cursor = entry.ifa_next }
            guard let addr = entry.ifa_addr,
                  addr.pointee.sa_family == UInt8(AF_LINK),
                  let raw = entry.ifa_data else { continue }
            let name = String(cString: entry.ifa_name)
            guard name == "en0" || name.hasPrefix("pdp_ip") else { continue }
            let data = raw.assumingMemoryBound(to: if_data.self).pointee
            result[name] = InterfaceCounters(rx: data.ifi_ibytes, tx: data.ifi_obytes)
        }
        return Snapshot(interfaces: result, bootTime: bootTime(), date: .now)
    }

    /// Bytes moved between two snapshots. Counters are 32-bit and reset on reboot.
    /// A gap with more than 4 GB on one interface can't be detected (undercounts).
    static func delta(from old: Snapshot, to new: Snapshot) -> Traffic {
        var t = Traffic()
        let rebooted = abs(new.bootTime - old.bootTime) > 60
        for (name, now) in new.interfaces {
            let before = rebooted ? InterfaceCounters(rx: 0, tx: 0) : old.interfaces[name]
            guard let before else { continue }
            let rx = diff(now.rx, before.rx), tx = diff(now.tx, before.tx)
            if name == "en0" { t.wifiDown += rx; t.wifiUp += tx }
            else { t.cellDown += rx; t.cellUp += tx }
        }
        return t
    }

    // Wrap-safe subtraction; an implausibly large jump means the interface was reset.
    private static func diff(_ new: UInt32, _ old: UInt32) -> UInt64 {
        let d = new &- old
        if new < old && d > UInt32.max / 2 { return UInt64(new) }
        return UInt64(d)
    }

    private static func bootTime() -> TimeInterval {
        var mib = [CTL_KERN, KERN_BOOTTIME]
        var tv = timeval()
        var size = MemoryLayout<timeval>.stride
        sysctl(&mib, 2, &tv, &size, nil, 0)
        return TimeInterval(tv.tv_sec)
    }
}
