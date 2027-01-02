import PhotosUI
import SwiftUI

/// Notes and uploaded pictures: the name and the text together. The picture is saved right away.
struct EditNoteSheet: View {
    let model: ListModel
    let client: APIClient
    let item: Item

    @State private var name: String
    @State private var text: String
    @State private var picked: PhotosPickerItem?
    @State private var preview: UIImage?
    @State private var isPreparing = false
    @Environment(\.dismiss) private var dismiss

    init(model: ListModel, client: APIClient, item: Item) {
        self.model = model
        self.client = client
        self.item = item
        _name = State(initialValue: item.title ?? "")
        _text = State(initialValue: item.notes.first?.text ?? "")
    }

    private var current: Item { model.item(item.id) ?? item }
    private var isBusy: Bool { isPreparing || model.busy.contains(item.id) }
    private var trimmedText: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Naam", text: $name)
                    .onChange(of: name) { old, value in name = value.limited(to: 200, replacing: old) }
                Section(item.kind == "image" ? "Notitie (niet verplicht)" : "Notitie") {
                    TextEditor(text: $text)
                        .frame(minHeight: 160)
                        .onChange(of: text) { old, value in text = value.limited(to: 2000, replacing: old) }
                }
                // The photos of a collage stay as they are.
                if current.photoURLs(base: client.baseURL).count < 2 {
                    Section("Afbeelding") {
                        if let preview {
                            Image(uiImage: preview).resizable().scaledToFit().frame(maxHeight: 180)
                        }
                        PhotosPicker(current.imageUrl == nil ? "Afbeelding toevoegen" : "Afbeelding vervangen",
                                     selection: $picked, matching: .images)
                            .disabled(isBusy)
                        if item.kind == "note", current.imageUrl != nil {
                            Button("Afbeelding verwijderen", role: .destructive) {
                                Task { _ = await model.removeImage(item.id) }
                            }
                            .disabled(isBusy)
                        }
                        if isBusy { ProgressView() }
                    }
                }
            }
            .navigationTitle("Bewerken")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleren") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bewaar") { Task { await save() } }
                        .disabled(isBusy || (item.kind == "note" && trimmedText.isEmpty))
                }
            }
            .actionAlert(model)
        }
        .task(id: current.imageUrl) {
            preview = nil
            if let url = current.imageURL(base: client.baseURL), let data = try? await client.data(for: url) {
                preview = UIImage(data: data)
            }
        }
        .onChange(of: picked) { _, choice in
            guard let choice else { return }
            picked = nil
            Task { await replaceImage(choice) }
        }
    }

    private func save() async {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        // A picture that never had a text is not sent an empty one.
        let sendsText = !trimmedText.isEmpty || !item.notes.isEmpty
        let change = ItemChange(title: title.isEmpty ? nil : title, text: sendsText ? trimmedText : nil)
        if change == ItemChange() { return dismiss() }
        if await model.update(item.id, change) { dismiss() }
    }

    private func replaceImage(_ choice: PhotosPickerItem) async {
        isPreparing = true
        defer { isPreparing = false }
        do {
            guard let data = try await choice.loadTransferable(type: Data.self) else { throw ShareError.failed }
            let jpeg = try await Task.detached {
                let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
                try data.write(to: file)
                defer { try? FileManager.default.removeItem(at: file) }
                return try ImageShrinker.jpeg(from: file)
            }.value
            _ = await model.setImage(item.id, jpeg: jpeg)
        } catch {
            model.actionError = "De afbeelding kon niet gewijzigd worden."
        }
    }
}
