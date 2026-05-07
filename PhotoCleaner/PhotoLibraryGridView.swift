import SwiftUI

struct PhotoLibraryGridView: View {
    @ObservedObject var viewModel: PhotoLibraryViewModel
    let service: PhotoLibraryServicing

    private let columns = [
        GridItem(.adaptive(minimum: 104), spacing: 10)
    ]

    var body: some View {
        Group {
            switch viewModel.state {
            case .checking, .loading:
                loadingView
            case .needsPermission:
                permissionView
            case .loaded:
                libraryGrid
            case .empty(let status):
                messageView(
                    systemImage: status == .limited ? "photo.badge.plus" : "photo",
                    title: status == .limited ? "No Selected Photos" : "No Photos Found",
                    message: status == .limited
                        ? "Your limited selection does not include accessible photos."
                        : "There are no accessible photos in your library.",
                    actionTitle: "Refresh"
                )
            case .denied:
                messageView(
                    systemImage: "lock.slash",
                    title: "Photo Access Denied",
                    message: "Enable photo access in Settings to clean your library.",
                    actionTitle: "Refresh"
                )
            case .restricted:
                messageView(
                    systemImage: "lock.shield",
                    title: "Photo Access Restricted",
                    message: "Photo access is restricted on this device.",
                    actionTitle: "Refresh"
                )
            case .error(let message):
                messageView(
                    systemImage: "exclamationmark.triangle",
                    title: "Photo Library Error",
                    message: message,
                    actionTitle: "Try Again"
                )
            }
        }
        .navigationTitle("Library")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    viewModel.refreshAuthorizationAndAssets()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .accessibilityLabel("Refresh photo library")
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let notice = viewModel.notice {
                Text(notice)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .background(.bar)
            }
        }
        .onAppear {
            viewModel.start()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            viewModel.refreshAuthorizationAndAssets()
        }
    }

    private var libraryGrid: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(viewModel.assets) { asset in
                    PhotoLibraryGridCell(
                        asset: asset,
                        service: service,
                        onDelete: {
                            viewModel.delete(asset)
                        }
                    )
                }
            }
            .padding(12)
        }
        .overlay(alignment: .topLeading) {
            Text("\(viewModel.assets.count) photos")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.thinMaterial, in: Capsule())
                .padding(12)
        }
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Loading photo library")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var permissionView: some View {
        VStack(spacing: 18) {
            Image(systemName: "photo.on.rectangle")
                .font(.system(size: 48))
                .foregroundStyle(.tint)

            VStack(spacing: 6) {
                Text("Photo Access Needed")
                    .font(.title2.bold())
                Text("PhotoCleaner needs photo access before it can show your library.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Button {
                viewModel.requestAccess()
            } label: {
                Label("Allow Photo Access", systemImage: "checkmark.circle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func messageView(
        systemImage: String,
        title: String,
        message: String,
        actionTitle: String
    ) -> some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.title3.bold())
            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                viewModel.refreshAuthorizationAndAssets()
            } label: {
                Label(actionTitle, systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct PhotoLibraryGridCell: View {
    let asset: PhotoLibraryAsset
    let service: PhotoLibraryServicing
    let onDelete: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ThumbnailView(asset: asset, service: service, sideLength: 112)

            Button(role: .destructive) {
                onDelete()
            } label: {
                Image(systemName: "trash")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .padding(8)
                    .background(Color.red.opacity(0.9), in: Circle())
            }
            .buttonStyle(.plain)
            .padding(6)
            .accessibilityLabel("Delete photo")
        }
        .frame(width: 112, height: 112)
    }
}
