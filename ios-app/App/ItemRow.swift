import SwiftUI

private let rowDate: DateFormatter = {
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

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if let category = item.category {
                    Button(category) { onCategory(category) }
                        .font(.footnote.weight(.medium))
                }
                Spacer()
                Text(rowDate.string(from: item.createdAt))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .top, spacing: 12) {
                if item.kind == "link", let url = item.imageURL(base: client.baseURL) {
                    ItemImage(url: url, client: client)
                        .frame(width: 80, height: 80)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name).font(.headline).lineLimit(3)
                    if !details.isEmpty {
                        Text(details).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            if item.kind != "link" {
                if let url = item.imageURL(base: client.baseURL) {
                    ItemImage(url: url, client: client)
                        .frame(height: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                if let note = item.notes.first {
                    Text(note.text)
                        .font(.subheadline)
                        .lineLimit(6)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.yellow.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
                }
            }
            if item.status == "done", let summary = item.summary {
                Text(summary).font(.subheadline)
            }
            if item.kind != "note", item.status == "pending" {
                Label { Text("Wordt verwerkt...") } icon: { ProgressView() }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if item.kind != "note", item.status == "failed" {
                Text("Mislukt: \(item.errorMessage ?? "onbekende fout")")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            if !item.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(item.tags, id: \.self) { tag in
                            Button(tag) { onTag(tag) }
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.secondary)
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

    var body: some View {
        Color(.tertiarySystemFill)
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .clipped()
            .accessibilityHidden(true)
            .task(id: url) {
                if let data = try? await client.data(for: url) { image = UIImage(data: data) }
            }
    }
}
