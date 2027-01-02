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
                .font(prefs.headline(32 * unit))
                .foregroundStyle(Theme.ink)
                .lineLimit(4)
            picture
            if item.kind != "link" {
                if let note = item.notes.first {
                    Text(note.text)
                        .font(prefs.text(20 * unit))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(6)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.yellow.opacity(0.18), in: RoundedRectangle(cornerRadius: 4))
                }
            }
            if item.status == "done", let summary = item.summary {
                Text(summary)
                    .font(prefs.text(20 * unit))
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
        let photos = item.photoURLs(base: client.baseURL)
        if photos.count > 1 {
            CollageView(collage: Collage(photos), client: client)
                .padding(.horizontal, -16)
        } else if let url = photos.first {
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
struct ItemImage: View {
    let url: URL
    let client: APIClient
    /// One of the photos of a collage: fills the room it gets, and stays grey when it cannot be fetched.
    var isTile = false
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        // A picture that cannot be fetched takes no room, as on the website.
        if !failed || isTile {
            shape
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
                        let loaded = UIImage(data: try await client.data(for: url))
                        image = isTile ? await loaded?.small() : loaded
                        failed = image == nil
                    } catch {
                        // Scrolled away before it arrived: try again next time.
                        failed = !Task.isCancelled
                    }
                }
        }
    }

    @ViewBuilder private var shape: some View {
        if isTile {
            Color(.tertiarySystemFill)
        } else {
            Color(.tertiarySystemFill).aspectRatio(16 / 9, contentMode: .fit)
        }
    }
}

private extension UIImage {
    /// A tile needs few pixels, and a list full of whole photos takes a lot of memory.
    func small(longestSide: CGFloat = 1000) async -> UIImage? {
        let scale = longestSide / max(size.width, size.height, 1)
        guard scale < 1 else { return self }
        return await byPreparingThumbnail(ofSize: CGSize(width: size.width * scale, height: size.height * scale)) ?? self
    }
}
