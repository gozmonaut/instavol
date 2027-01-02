import SwiftUI

enum ItemAction: Hashable {
    case rename, tags, category, share, research(ResearchFocus), retry, delete
}

struct ActionRequest: Equatable {
    let item: Item
    let action: ItemAction
}

/// The menu of one item, the same in the list and in the reader.
struct ItemActions: View {
    let item: Item
    /// An action is still running for this item.
    let isBusy: Bool
    let perform: (ItemAction) -> Void

    var body: some View {
        Group {
            Button(item.kind == "link" ? "Naam wijzigen" : "Bewerken", systemImage: "pencil") { perform(.rename) }
            Button("Tags toevoegen", systemImage: "tag") { perform(.tags) }
            Button("Categorie wijzigen", systemImage: "folder") { perform(.category) }
        }
        .disabled(isBusy)
        Button("Delen", systemImage: "square.and.arrow.up") { perform(.share) }
        Menu("AI-onderzoek", systemImage: "sparkles") {
            ForEach(ResearchFocus.allCases, id: \.self) { focus in
                Button(focus.label) { perform(.research(focus)) }
            }
        }
        if item.status != "done" {
            Button("Opnieuw verwerken", systemImage: "arrow.clockwise") { perform(.retry) }
                .disabled(isBusy)
        }
        Button("Verwijderen", systemImage: "trash", role: .destructive) { perform(.delete) }
            .disabled(isBusy)
    }
}

/// Carries out what was chosen in the menu, with the windows that go with it.
struct ItemActionsHost: ViewModifier {
    let model: ListModel
    let client: APIClient
    @Binding var request: ActionRequest?
    let onDeleted: (String) -> Void

    private enum Window: Identifiable {
        case rename(Item), edit(Item), tags(Item), category(Item), share([Any])

        var id: String {
            switch self {
            case .rename(let item), .edit(let item), .tags(let item), .category(let item): item.id
            case .share: "share"
            }
        }
    }

    @State private var window: Window?
    @State private var deleting: Item?
    /// A picture is fetched before sharing; choosing something else meanwhile drops it.
    @State private var sharing: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onChange(of: request) { _, request in
                guard let request else { return }
                self.request = nil
                perform(request)
            }
            .sheet(item: $window) { window in
                switch window {
                case .rename(let item): RenameSheet(model: model, item: item)
                case .edit(let item): EditNoteSheet(model: model, client: client, item: item)
                case .tags(let item): TagSheet(model: model, item: item)
                case .category(let item): CategorySheet(model: model, item: item)
                case .share(let items): ActivityView(items: items).presentationDetents([.medium, .large])
                }
            }
            .alert("Item verwijderen?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                   presenting: deleting) { item in
                Button("Verwijderen", role: .destructive) {
                    Task { if await model.delete(item.id) { onDeleted(item.id) } }
                }
                Button("Annuleren", role: .cancel) {}
            } message: { item in
                Text("Weet je zeker dat je dit item wilt verwijderen?\n\n\(item.name)")
            }
            // A window shows its own errors; this is for actions without one.
            .actionAlert(model, when: window == nil)
    }

    private func perform(_ request: ActionRequest) {
        let item = request.item
        sharing?.cancel()
        switch request.action {
        case .rename: window = item.kind == "link" ? .rename(item) : .edit(item)
        case .tags: window = .tags(item)
        case .category: window = .category(item)
        case .delete: deleting = item
        case .retry: Task { await model.reprocess(item.id) }
        case .research(let focus):
            window = .share([researchPrompt(item, focus: focus, savedOn: rowDate.string(from: item.createdAt))])
        case .share:
            sharing = Task {
                let things = await shared(item)
                // Never over another window: that would throw away what was typed there.
                guard !Task.isCancelled, window == nil, deleting == nil else { return }
                window = .share(things)
            }
        }
    }

    /// The text, and for your own items the pictures as files. One that can't be fetched is left out.
    private func shared(_ item: Item) async -> [Any] {
        var things: [Any] = []
        if item.kind != "link" {
            let photos = item.photoURLs(base: client.baseURL)
            for (url, name) in zip(photos, shareFileNames(for: item.name, count: photos.count)) {
                guard let data = try? await client.data(for: url) else { continue }
                let file = URL.temporaryDirectory.appending(path: name)
                if (try? data.write(to: file)) != nil { things.append(file) }
            }
        }
        let text = shareText(for: item)
        if !text.isEmpty { things.append(text) }
        return things
    }
}

/// File names for the pictures of an item; the second and later photos of a collage get a number.
func shareFileNames(for name: String, count: Int) -> [String] {
    let clean = name.filter { $0.isLetter || $0.isNumber || " _-".contains($0) }.prefix(60)
    let base = clean.isEmpty ? "afbeelding" : String(clean)
    return (0..<count).map { $0 == 0 ? "\(base).jpg" : "\(base) \($0 + 1).jpg" }
}

extension View {
    func actionAlert(_ model: ListModel, when active: Bool = true) -> some View {
        alert(model.actionError ?? "", isPresented: Binding(get: { active && model.actionError != nil },
                                                            set: { if !$0 { model.actionError = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }
}
