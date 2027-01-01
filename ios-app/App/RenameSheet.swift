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
                    .onChange(of: name) { _, value in name = value.limited(to: 200) }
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
