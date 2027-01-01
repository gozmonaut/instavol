import SwiftUI

struct RenameSheet: View {
    let model: ListModel
    let item: Item

    @State private var name: String
    @Environment(\.dismiss) private var dismiss

    init(model: ListModel, item: Item) {
        self.model = model
        self.item = item
        _name = State(initialValue: item.title ?? "")
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Naam", text: $name, axis: .vertical)
                    .onChange(of: name) { old, value in name = value.limited(to: 200, replacing: old) }
            }
            .navigationTitle("Naam wijzigen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleren") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bewaar") {
                        Task { if await model.update(item.id, ItemChange(title: trimmed)) { dismiss() } }
                    }
                    .disabled(trimmed.isEmpty || model.busy.contains(item.id))
                }
            }
            .actionAlert(model)
        }
        .presentationDetents([.medium])
    }
}

extension String {
    /// Cut to what the server accepts: it counts UTF-16 units, so an emoji counts as two.
    func limited(to length: Int) -> String {
        var result = self
        while result.utf16.count > length { result.removeLast() }
        return result
    }
}

extension String {
    /// For typing in a field: what does not fit is left out where it was typed or pasted, never cut
    /// off the end of what was already there.
    func limited(to length: Int, replacing old: String) -> String {
        guard utf16.count > length else { return self }
        let new = Array(self), before = Array(old)
        let shortest = min(new.count, before.count)
        var head = 0
        while head < shortest, new[head] == before[head] { head += 1 }
        var tail = 0
        while tail < shortest - head, new[new.count - 1 - tail] == before[before.count - 1 - tail] { tail += 1 }
        let start = String(new[..<head]), end = String(new[(new.count - tail)...])
        var room = length - start.utf16.count - end.utf16.count
        // The old text was already too long: it can only get shorter.
        guard room >= 0 else { return utf16.count < old.utf16.count ? self : old }
        var added = ""
        for character in new[head..<(new.count - tail)] {
            room -= String(character).utf16.count
            if room < 0 { break }
            added.append(character)
        }
        return start + added + end
    }
}
