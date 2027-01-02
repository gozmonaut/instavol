import SwiftUI

/// Which photos of a collage its card shows; the reader shows them all.
struct Collage {
    let shown: [URL]
    let hidden: Int

    init(_ urls: [URL]) {
        shown = Array(urls.prefix(4))
        hidden = urls.count - shown.count
    }
}

/// Two to four photos in the shape of a single picture, laid out as on the website (PhotoCollage.tsx).
struct CollageView: View {
    let collage: Collage
    let client: APIClient

    private let gap: CGFloat = 2

    var body: some View {
        Color.clear
            .aspectRatio(16 / 9, contentMode: .fit)
            .overlay {
                GeometryReader { space in
                    let photos = collage.shown
                    let left = photos.count == 3 ? (space.size.width - gap) * 2 / 3 : (space.size.width - gap) / 2
                    HStack(spacing: gap) {
                        VStack(spacing: gap) {
                            tile(0)
                            if photos.count == 4 { tile(2) }
                        }
                        .frame(width: left)
                        VStack(spacing: gap) {
                            tile(1)
                            if photos.count > 2 { tile(photos.count - 1) }
                        }
                    }
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .accessibilityHidden(true)
    }

    @ViewBuilder private func tile(_ index: Int) -> some View {
        if collage.shown.indices.contains(index) {
            ItemImage(url: collage.shown[index], client: client, isTile: true)
                .overlay {
                    if collage.hidden > 0, index == collage.shown.count - 1 {
                        Color.black.opacity(0.45)
                        Text("+\(collage.hidden)").font(.title.weight(.semibold)).foregroundStyle(.white)
                    }
                }
        }
    }
}
