# NetMeter setup (iOS 17+)

## Targets and capabilities
1. Xcode: File > New > Project > iOS App (SwiftUI), named NetMeter. Delete the generated app and ContentView files.
2. File > New > Target > Widget Extension. Check **Include Live Activity**. Delete its generated Swift files.
3. Add these files and set Target Membership:

| File | App | Widget |
|---|---|---|
| NetMeterApp.swift, ContentView.swift | ✓ | |
| NetworkMonitor.swift, DataUsageStore.swift, NetworkMonitorAttributes.swift | ✓ | ✓ |
| NetworkMonitorLiveActivity.swift | | ✓ |

4. Both targets: Signing & Capabilities > + App Groups > `group.com.example.netmeter` (use your own ID and update `DataUsageStore.appGroup`).
5. App target: + Background Modes > **Background fetch**.

6. Both targets, Build Settings: Swift Language Version **5**, and Default Actor Isolation **nonisolated** if your Xcode shows that setting.

## App Info.plist
```xml
<key>NSSupportsLiveActivities</key><true/>
<key>NSSupportsLiveActivitiesFrequentUpdates</key><true/>
<key>BGTaskSchedulerPermittedIdentifiers</key>
<array><string>com.example.netmeter.refresh</string></array>
```
The frequent-updates key only raises the budget for **ActivityKit push** updates. This project uses local updates, so it has no effect here and can be removed.

Before submitting, add a privacy manifest (`PrivacyInfo.xcprivacy`) declaring UserDefaults access, reason `1C8F.1` (App Group).

## Background execution
| State | Speeds | Usage totals |
|---|---|---|
| App on screen | Every second (iOS hides your own app's Dynamic Island) | Live |
| Just left the app | About 25 s of updates | Live |
| Suspended | Shows "Paused" | Refreshed only when iOS grants a background refresh |
| Reopened | Resumes | Catches up from the interface counters |

- **Don't** use silent audio, fake location tracking or VoIP modes to stay alive. App Review rejects background modes used for unrelated purposes.
- **Packet tunnel (Network Extension):** it can keep running, but it isn't a supported way to drive a Live Activity every second. A monitoring-only VPN also adds review risk, battery cost and complexity.
- **APNs pushes:** these need a server that receives the device's readings, and iOS throttles them. They don't give per-second speeds.
- Live Activities are also time-limited (about 8 hours active).

## Accuracy limits
- Counts are device-wide estimates and may differ from your carrier's bill.
- Traffic is missed if the phone reboots before the app samples it, or if a 32-bit counter wraps more than once between samples.
- A gap that spans the reset date is counted in the new cycle.
- Traffic from before first launch isn't counted.

## Test on a real iPhone
The Simulator doesn't reflect real Wi-Fi/cellular counters.
