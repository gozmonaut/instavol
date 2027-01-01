import SwiftUI

struct ItemListView: View {
    let client: APIClient
    let onSessionEnded: () -> Void
    let onPairAgain: () -> Void
    let onSignOut: () -> Void

    @State private var model: ListModel
    @State private var path: [Item] = []
    @State private var request: ActionRequest?
    @AppStorage(Appearance.key) private var appearance = Appearance.auto
    @State private var site: WebPage?
    @State private var confirmsSignOut = false
    @State private var showsTextSettings = false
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
                .tint(Theme.accent)
                // The title names the back button; on screen the logo takes its place.
                .navigationTitle("Instavol")
                .navigationBarTitleDisplayMode(.inline)
                .searchable(text: $model.query.q, prompt: "Zoek")
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .toolbar { toolbar }
                .sheet(isPresented: $showsTextSettings) { TextSettingsSheet() }
                .navigationDestination(for: Item.self) { opened in reader(opened) }
        }
        .modifier(ItemActionsHost(model: model, client: client, request: $request,
                                  onDeleted: { id in path.removeAll { $0.id == id } }))
        .onChange(of: appearance) { _, appearance in appearance.apply() }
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
        let groups = groupByDate(model.items, now: Date())
        return ScrollViewReader { scroller in
            List {
                if let error = model.error {
                    Text(error).foregroundStyle(.red).plainRow()
                }
                if let tag = model.query.tag {
                    Button("Tag: \(tag) ✕") { model.query.tag = nil }.plainRow()
                }
                ForEach(groups, id: \.label) { group in
                    Section {
                        ForEach(group.items) { item in row(item) }
                    } header: {
                        periodMenu(group.label, groups: groups, scroller: scroller)
                    }
                }
            }
            // A plain list keeps the date heading at the top while its items scroll by.
            .listStyle(.plain)
            .listRowSpacing(0)
            .scrollContentBackground(.hidden)
            .background(Theme.paper)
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

    /// A date heading; tapping it jumps to another period, as on the website.
    private func periodMenu(_ label: String, groups: [(label: String, items: [Item])],
                            scroller: ScrollViewProxy) -> some View {
        Menu {
            ForEach(groups, id: \.label) { group in
                Button("\(group.label) (\(group.items.count))") {
                    guard let first = group.items.first else { return }
                    // A little below the top, so the heading stays in sight.
                    withAnimation { scroller.scrollTo(first.id, anchor: UnitPoint(x: 0.5, y: 0.08)) }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(label)
                Image(systemName: "chevron.down").imageScale(.small)
            }
            .font(.footnote.weight(.bold))
            .kerning(1.2)
            .textCase(.uppercase)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        // Ink like on the website; a menu otherwise takes the accent colour.
        .tint(Theme.ink)
        .accessibilityLabel("\(label), kies een periode")
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        // Over the whole width, so cards do not show through while they pass under it.
        .background(.bar)
        .listRowInsets(EdgeInsets())
    }

    private func row(_ item: Item) -> some View {
        ItemRow(item: item, client: client,
                onCategory: { model.query.category = model.query.category == $0 ? nil : $0 },
                onTag: { model.query.tag = model.query.tag == $0 ? nil : $0 })
            // Its natural height; without this the list makes room that the card then leaves empty.
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: card)
            .overlay(card.strokeBorder(Color(.separator), lineWidth: 0.5))
            .contentShape(Rectangle())
            .contentShape(.contextMenuPreview, card)
            .onTapGesture { open(item) }
            .accessibilityAddTraits(.isButton)
            .overlay(alignment: .bottomTrailing) {
                if model.busy.contains(item.id) { ProgressView().padding(12) }
            }
            .contextMenu {
                ItemActions(item: item, isBusy: model.busy.contains(item.id)) { request = ActionRequest(item: item, action: $0) }
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                // Not "destructive": that removes the row before the question is answered.
                Button("Verwijderen", systemImage: "trash") { request = ActionRequest(item: item, action: .delete) }
                    .tint(.red)
                Button("Tags", systemImage: "tag") { request = ActionRequest(item: item, action: .tags) }
                    .tint(.indigo)
            }
            .plainRow()
    }

    private var card: RoundedRectangle { RoundedRectangle(cornerRadius: 6) }

    @ViewBuilder private func reader(_ opened: Item) -> some View {
        let item = model.item(opened.id) ?? opened
        if case .reader(let url) = destination(for: opened, baseURL: client.baseURL) {
            ReaderScreen(url: url, baseURL: client.baseURL, item: item, isBusy: model.busy.contains(item.id),
                         revision: model.revision[opened.id] ?? 0,
                         perform: { request = ActionRequest(item: item, action: $0) },
                         onChanged: { Task { await model.load() } }, onSessionEnded: onSessionEnded)
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Image("Wordmark")
                .resizable()
                .scaledToFit()
                .frame(height: 30)
                .accessibilityLabel("Instavol")
        }
        ToolbarItem(placement: .topBarLeading) {
            Menu(model.query.category ?? "Alles") {
                Picker("Categorie", selection: $model.query.category) {
                    Text("Alles").tag(String?.none)
                    ForEach(model.categories, id: \.self) { Text($0).tag(String?.some($0)) }
                }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Tekst", systemImage: "textformat.size") { showsTextSettings = true }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker("Weergave", selection: $appearance) {
                    ForEach(Appearance.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.menu)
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
        case .reader: path.append(item)
        case .site(let url): site = WebPage(url: url)
        }
    }
}

private extension View {
    /// A row without the list's own lines and colour, so that the cards stand apart.
    func plainRow() -> some View {
        listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}
