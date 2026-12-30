// Target: App only
import SwiftUI

struct ContentView: View {
    let model: AppModel
    @State private var showSettings = false

    var body: some View {
        let usage = model.store.usage
        let limit = model.store.limitGB * 1_073_741_824
        let fraction = Double(usage.total) / limit

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Label(model.connection.rawValue, systemImage: model.connection.icon)
                    HStack(spacing: 12) {
                        card("Download", "arrow.down", model.down, .cyan)
                        card("Upload", "arrow.up", model.up, .orange)
                    }
                    GroupBox("This cycle") {
                        VStack(spacing: 10) {
                            ProgressView(value: min(fraction, 1)).tint(fraction > 0.9 ? .red : .accentColor)
                            row("Used", "\(Format.bytes(usage.total)) of \(model.store.limitGB.formatted()) GB")
                            row("Wi-Fi ↓ / ↑", "\(Format.bytes(usage.wifiDown)) / \(Format.bytes(usage.wifiUp))")
                            row("Cellular ↓ / ↑", "\(Format.bytes(usage.cellDown)) / \(Format.bytes(usage.cellUp))")
                            row("Since", usage.cycleStart.formatted(date: .abbreviated, time: .omitted))
                        }
                    }
                    Button(model.isLive ? "Stop Live Activity" : "Start Live Activity") {
                        Task { await model.toggleActivity() }
                    }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    if let error = model.errorMessage { Text(error).foregroundStyle(.red) }
                    Text("iOS pauses live speeds shortly after you leave the app. Usage totals catch up when you return.")
                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.padding()
            }
            .navigationTitle("NetMeter")
            .toolbar { Button("Settings", systemImage: "gearshape") { showSettings = true } }
            .sheet(isPresented: $showSettings) { SettingsView(store: model.store) }
        }
    }

    private func card(_ title: String, _ icon: String, _ value: Double, _ color: Color) -> some View {
        VStack(spacing: 8) {
            Label(title, systemImage: icon).foregroundStyle(color)
            Text(Format.speed(value)).font(.title2.bold().monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity).padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func row(_ label: String, _ value: String) -> some View {
        LabeledContent(label, value: value).monospacedDigit()
    }
}

struct SettingsView: View {
    @Bindable var store: DataUsageStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            Form {
                Stepper("Cap: \(store.limitGB.formatted()) GB", value: $store.limitGB, in: 1...1000)
                Picker("Reset day", selection: $store.resetDay) {
                    ForEach(1...31, id: \.self) { Text("\($0)").tag($0) }
                }
                Button("Reset usage now", role: .destructive) { confirmReset = true }
            }
            .navigationTitle("Settings")
            .toolbar { Button("Done") { dismiss() } }
            .confirmationDialog("Erase this cycle’s totals?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset", role: .destructive) { store.reset() }
            }
        }
    }
}
