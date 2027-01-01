import SwiftUI

struct TagSheet: View {
    let model: ListModel
    let item: Item

    @State private var typed = ""
    @State private var all: [String] = []
    @Environment(\.dismiss) private var dismiss

    private var own: [String] { (model.item(item.id) ?? item).tags }
    private var isBusy: Bool { model.busy.contains(item.id) }
    private var name: String { typed.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func same(_ a: String, _ b: String) -> Bool { a.caseInsensitiveCompare(b) == .orderedSame }

    private var suggestions: [String] {
        matchTags(all.filter { tag in !own.contains { same($0, tag) } }, typed: typed)
    }

    private var isNew: Bool { !name.isEmpty && !(all + own).contains { same($0, name) } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Zoek of maak een tag", text: $typed)
                        .textInputAutocapitalization(.never)
                        .submitLabel(.done)
                        .onChange(of: typed) { _, value in typed = value.limited(to: 40) }
                        // Return picks the best match, or makes the tag that was typed.
                        .onSubmit { add(name.isEmpty ? "" : suggestions.first ?? name) }
                }
                if !own.isEmpty {
                    Section("Op dit artikel") {
                        ForEach(own, id: \.self) { tag in
                            Button {
                                save(own.filter { $0 != tag })
                            } label: {
                                HStack {
                                    Text(tag).foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                                }
                            }
                            .accessibilityLabel("Tag \(tag) verwijderen")
                        }
                    }
                }
                if !suggestions.isEmpty || isNew {
                    Section(name.isEmpty ? "Eerder gebruikt" : "Kies een tag") {
                        ForEach(suggestions, id: \.self) { tag in
                            Button(tag) { add(tag) }
                        }
                        if isNew {
                            Button("+ \(name)") { add(name) }
                        }
                    }
                }
            }
            .disabled(isBusy)
            .navigationTitle("Tags")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Klaar") { dismiss() } }
            }
            .actionAlert(model)
        }
        .task { all = await model.tags() }
    }

    private func add(_ tag: String) {
        guard !tag.isEmpty, !own.contains(where: { same($0, tag) }) else { return }
        save(own + [tag]) {
            typed = ""
            if !all.contains(where: { same($0, tag) }) { all.append(tag) }
        }
    }

    private func save(_ tags: [String], then: @escaping () -> Void = {}) {
        Task { if await model.update(item.id, ItemChange(tags: tags)) { then() } }
    }
}
