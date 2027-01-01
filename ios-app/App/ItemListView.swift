import SwiftUI

struct ItemListView: View {
    let client: APIClient
    let onSessionEnded: () -> Void
    let onPairAgain: () -> Void
    let onSignOut: () -> Void

    @State private var model: ListModel
    @State private var path: [URL] = []
    @State private var site: WebPage?
    @State private var confirmsSignOut = false
    @Environment(\.scenePhase) private var scenePhase

    init(client: APIClient, onSessionEnded: @escaping () -> Void, onPairAgain: @escaping () -> Void,
         onSignOut: @escaping () -> Void) {
        self.client = client
        self.onSessionEnded = onSessionEnded
        self.onPairAgain = onPairAgain
        self.onSignOut = onSignOut
        _model = State(initialValue: ListModel(source: client))
    }

    private var pending: [String] { model.items.filter { $0.status == "pending" }.map(\.id) }

    var body: some View {
        NavigationStack(path: $path) {
            list
                .navigationTitle("Instavol")
                .searchable(text: $model.query.q, prompt: "Zoek")
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .toolbar { toolbar }
                .navigationDestination(for: URL.self) { url in
                    ReaderScreen(url: url, baseURL: client.baseURL, onChanged: { Task { await model.load() } },
                                 onSessionEnded: onSessionEnded)
                }
        }
        .fullScreenCover(item: $site) { SafariView(url: $0.url).ignoresSafeArea() }
        // A new search or filter cancels the one that was still waiting.
        .task(id: model.query) {
            if model.loaded { try? await Task.sleep(for: .milliseconds(300)) }
            if !Task.isCancelled { await model.load() }
        }
        // Starts over when something new is waiting, so one stuck item doesn't end the checking for the rest.
        .task(id: pending) {
            guard !pending.isEmpty else { return }
            for _ in 0..<40 { // every 3 seconds, at most 2 minutes
                try? await Task.sleep(for: .seconds(3))
                if Task.isCancelled { return }
                await model.load()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.load() } }
        }
        .onChange(of: model.sessionEnded) { _, ended in
            if ended { onSessionEnded() }
        }
    }

    private var list: some View {
        List {
            if let error = model.error {
                Text(error).foregroundStyle(.red)
            }
            if let tag = model.query.tag {
                Button("Tag: \(tag) ✕") { model.query.tag = nil }
            }
            ForEach(groupByDate(model.items, now: Date()), id: \.label) { group in
                Section(group.label) {
                    ForEach(group.items) { item in
                        ItemRow(item: item, client: client,
                                onCategory: { model.query.category = model.query.category == $0 ? nil : $0 },
                                onTag: { model.query.tag = model.query.tag == $0 ? nil : $0 })
                            .contentShape(Rectangle())
                            .onTapGesture { open(item) }
                            .accessibilityAddTraits(.isButton)
                    }
                }
            }
        }
        .refreshable { await model.load() }
        .overlay {
            if !model.loaded {
                ProgressView()
            } else if model.items.isEmpty, model.error == nil {
                if model.query == ListQuery() {
                    ContentUnavailableView("Nog niets bewaard", systemImage: "tray",
                                           description: Text("Kies in een app Deel → Instavol."))
                } else {
                    ContentUnavailableView("Geen resultaten", systemImage: "magnifyingglass")
                }
            }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Menu(model.query.category ?? "Alles") {
                Picker("Categorie", selection: $model.query.category) {
                    Text("Alles").tag(String?.none)
                    ForEach(model.categories, id: \.self) { Text($0).tag(String?.some($0)) }
                }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                // The way out when the share menu says that the pairing has expired.
                Button("Koppel opnieuw", action: onPairAgain)
                Button("Uitloggen", role: .destructive) { confirmsSignOut = true }
            } label: {
                Label("Instellingen", systemImage: "gearshape")
            }
            .confirmationDialog("Weet je zeker dat je wilt uitloggen?", isPresented: $confirmsSignOut,
                                titleVisibility: .visible) {
                Button("Uitloggen", role: .destructive, action: onSignOut)
                Button("Annuleer", role: .cancel) {}
            }
        }
    }

    private func open(_ item: Item) {
        switch destination(for: item, baseURL: client.baseURL) {
        case .reader(let url): path.append(url)
        case .site(let url): site = WebPage(url: url)
        }
    }
}
