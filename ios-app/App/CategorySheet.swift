import SwiftUI

struct CategorySheet: View {
    let model: ListModel
    let item: Item

    @State private var typed = ""
    @Environment(\.dismiss) private var dismiss

    private var name: String { typed.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Nieuwe categorie", text: $typed)
                        .submitLabel(.done)
                        .onChange(of: typed) { _, value in typed = value.limited(to: 40) }
                        .onSubmit { save(name) }
                }
                Section("Kies een categorie") {
                    ForEach(model.categories, id: \.self) { category in
                        Button {
                            save(category)
                        } label: {
                            HStack {
                                Text(category).foregroundStyle(.primary)
                                Spacer()
                                if category == (model.item(item.id) ?? item).category {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }
            }
            .disabled(model.busy.contains(item.id))
            .navigationTitle("Categorie wijzigen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleren") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bewaar") { save(name) }.disabled(name.isEmpty)
                }
            }
            .actionAlert(model)
        }
    }

    private func save(_ category: String) {
        guard !category.isEmpty else { return }
        Task { if await model.update(item.id, ItemChange(category: category)) { dismiss() } }
    }
}
