import SwiftUI

let rowDate: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "nl_NL")
    formatter.timeZone = TimeZone(identifier: "Europe/Amsterdam")
    formatter.dateStyle = .medium
    formatter.timeStyle = .short
    return formatter
}()

struct ItemRow: View {
    let item: Item
    let client: APIClient
    let onCategory: (String) -> Void
    let onTag: (String) -> Void

    @AppStorage(ReaderPrefs.key) private var settings = ""
    /// Follows the text size of the iPhone, on top of the chosen step.
    @ScaledMetric private var unit = 1.0

    private var prefs: ReaderPrefs { ReaderPrefs(json: settings) }

    var body: some View {
        // Label, headline, picture, standfirst, and the source at the foot.
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                if let category = item.category {
                    Button { onCategory(category) } label: {
                        Text(category).font(.footnote.weight(.medium))
                    }
                    .foregroundStyle(.blue)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(Color.blue.opacity(0.12), in: Capsule())
                }
                Spacer()
                Text(rowDate.string(from: item.createdAt))
                    .font(.caption)
                    .foregroundStyle(Theme.inkSecondary)
            }
            Text(item.name)
                .font(prefs.headline(21 * unit))
                .foregroundStyle(Theme.ink)
                .lineLimit(4)
            picture
            if item.kind != "link" {
                if let note = item.notes.first {
                    Text(note.text)
                        .font(prefs.text(16 * unit))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(6)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.yellow.opacity(0.18), in: RoundedRectangle(cornerRadius: 4))
                }
            }
            if item.status == "done", let summary = item.summary {
                Text(summary)
                    .font(prefs.text(16 * unit))
                    .lineSpacing(prefs.leading.spacing)
                    .foregroundStyle(Theme.inkSecondary)
            }
            if item.kind != "note", item.status == "pending" {
                Label { Text("Wordt verwerkt...") } icon: { ProgressView() }
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSecondary)
            }
            if item.kind != "note", item.status == "failed" {
                Text("Mislukt: \(item.errorMessage ?? "onbekende fout")")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            if !details.isEmpty {
                Text(details).font(.caption).foregroundStyle(Theme.inkSecondary)
            }
            if !item.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(item.tags, id: \.self) { tag in
                            Button(tag) { onTag(tag) }
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Theme.inkSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Color(.tertiarySystemFill), in: Capsule())
                        }
                    }
                }
            }
        }
        // Several buttons in one list row: without this a tap presses all of them.
        .buttonStyle(.borderless)
        .padding(.vertical, 4)
    }

    @ViewBuilder private var picture: some View {
        if let url = item.imageURL(base: client.baseURL) {
            // Over the card's padding, from edge to edge.
            ItemImage(url: url, client: client)
                .padding(.horizontal, -16)
        }
    }

    private var details: String {
        var parts: [String] = []
        if let host = item.host { parts.append(host.replacingOccurrences(of: "www.", with: "")) }
        if let minutes = item.readingMinutes { parts.append("\(minutes) min. leestijd") }
        if item.kind == "link", !item.notes.isEmpty {
            parts.append(item.notes.count == 1 ? "1 notitie" : "\(item.notes.count) notities")
        }
        return parts.joined(separator: " · ")
    }
}

/// AsyncImage can't send the session, which your own pictures need.
private struct ItemImage: View {
    let url: URL
    let client: APIClient
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        // A picture that cannot be fetched takes no room, as on the website.
        if !failed {
            Color(.tertiarySystemFill)
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay {
                    if let image {
                        Image(uiImage: image).resizable().scaledToFill()
                    }
                }
                .clipped()
                .contentShape(Rectangle())
                .accessibilityHidden(true)
                .task(id: url) {
                    do {
                        image = UIImage(data: try await client.data(for: url))
                        failed = image == nil
                    } catch {
                        // Scrolled away before it arrived: try again next time.
                        failed = !Task.isCancelled
                    }
                }
        }
    }
}
