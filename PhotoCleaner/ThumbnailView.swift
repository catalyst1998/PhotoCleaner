import SwiftUI

struct ThumbnailView: View {
    let asset: PhotoLibraryAsset
    let service: PhotoLibraryServicing
    let sideLength: CGFloat

    @State private var image: UIImage?
    @State private var loadError: String?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.secondarySystemBackground))

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: sideLength, height: sideLength)
                    .clipped()
            } else if loadError != nil {
                Image(systemName: "exclamationmark.triangle")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            } else {
                ProgressView()
            }
        }
        .frame(width: sideLength, height: sideLength)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .task(id: asset.id) {
            await loadThumbnail()
        }
        .accessibilityLabel(loadError == nil ? "Photo thumbnail" : "Photo thumbnail failed to load")
    }

    private func loadThumbnail() async {
        do {
            image = try await service.thumbnail(for: asset, targetSize: CGSize(width: 220, height: 220))
            loadError = nil
        } catch {
            image = nil
            loadError = error.localizedDescription
        }
    }
}
