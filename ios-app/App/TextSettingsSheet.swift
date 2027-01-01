import SwiftUI

/// "Aa" above the list.
struct TextSettingsSheet: View {
    @AppStorage(ReaderPrefs.key) private var json = ""
    @Environment(\.dismiss) private var dismiss

    private var prefs: ReaderPrefs { ReaderPrefs(json: json) }

    private func binding<Value>(_ path: WritableKeyPath<ReaderPrefs, Value>) -> Binding<Value> {
        Binding(get: { prefs[keyPath: path] }, set: { value in
            var changed = prefs
            changed[keyPath: path] = value
            json = changed.json
        })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Tekstgrootte") {
                    Slider(value: Binding(get: { Double(prefs.size) }, set: { binding(\.size).wrappedValue = Int($0) }),
                           in: 0...Double(ReaderPrefs.sizes.count - 1), step: 1) {
                        Text("Tekstgrootte")
                    } minimumValueLabel: {
                        Text("A").font(.footnote)
                    } maximumValueLabel: {
                        Text("A").font(.title2)
                    }
                }
                Section("Lettertype") {
                    Picker("Lettertype", selection: binding(\.font)) {
                        ForEach(ReaderPrefs.Typeface.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Regelafstand") {
                    Picker("Regelafstand", selection: binding(\.leading)) {
                        ForEach(ReaderPrefs.Leading.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Toggle("Vettere tekst", isOn: binding(\.bold))
                Button("Standaard herstellen") { json = "" }
            }
            .navigationTitle("Weergave")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Klaar") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
