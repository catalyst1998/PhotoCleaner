import SwiftUI

struct DuplicatePhotoReviewView: View {
    @ObservedObject var viewModel: DuplicatePhotoReviewViewModel
    let service: PhotoLibraryServicing

    var body: some View {
        Group {
            switch viewModel.state {
            case .checking:
                landingView
            case .needsPermission:
                permissionView
            case .scanning:
                scanningView
            case .ready, .deleting:
                duplicateGroupsView
            case .empty(let status):
                messageView(
                    systemImage: status == .limited ? "photo.badge.plus" : "photo",
                    title: status == .limited ? "No Selected Photos" : "No Photos Found",
                    message: status == .limited
                        ? "Your limited selection does not include accessible photos."
                        : "There are no accessible photos in your library.",
                    actionTitle: "Scan Again"
                )
            case .noDuplicates:
                messageView(
                    systemImage: "checkmark.seal",
                    title: "No Duplicates Found",
                    message: "No exact or near-exact duplicate photos were found in the accessible library.",
                    actionTitle: "Scan Again"
                )
            case .denied:
                messageView(
                    systemImage: "lock.slash",
                    title: "Photo Access Denied",
                    message: "Enable photo access in Settings to scan for duplicate photos.",
                    actionTitle: "Refresh"
                )
            case .restricted:
                messageView(
                    systemImage: "lock.shield",
                    title: "Photo Access Restricted",
                    message: "Photo access is restricted on this device.",
                    actionTitle: "Refresh"
                )
            case .stale:
                messageView(
                    systemImage: "arrow.triangle.2.circlepath",
                    title: "Scan Needs Refresh",
                    message: "Your photo library changed. Scan again before deleting duplicates.",
                    actionTitle: "Scan Again"
                )
            case .error(let message):
                messageView(
                    systemImage: "exclamationmark.triangle",
                    title: "Duplicate Scan Error",
                    message: message,
                    actionTitle: "Try Again"
                )
            }
        }
        .navigationTitle("Duplicates")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    viewModel.scan()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .accessibilityLabel("Scan for duplicates")
            }
        }
        .safeAreaInset(edge: .bottom) {
            bottomNotice
        }
        .onAppear {
            viewModel.start()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            viewModel.refreshAuthorization()
        }
    }

    private var landingView: some View {
        VStack(spacing: 18) {
            Image(systemName: "rectangle.stack.badge.person.crop")
                .font(.system(size: 48))
                .foregroundStyle(.tint)
            VStack(spacing: 6) {
                Text("Find Duplicate Photos")
                    .font(.title2.bold())
                Text("Scan accessible photos for exact or near-exact duplicate groups.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button {
                viewModel.scan()
            } label: {
                Label("Scan Duplicates", systemImage: "magnifyingglass")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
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
                Text("PhotoCleaner needs photo access before it can scan duplicate groups.")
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

    private var scanningView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Scanning duplicates")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var duplicateGroupsView: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("\(viewModel.groups.count) groups", systemImage: "square.stack.3d.up")
                        Spacer()
                        Text("\(viewModel.selectedDeleteCount) selected")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    HStack(spacing: 10) {
                        Button {
                            viewModel.selectAllForDeletion()
                        } label: {
                            Label("All", systemImage: "checkmark.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.selectedDeleteCount == viewModel.groups.reduce(0) { $0 + $1.assets.count })
                        .accessibilityLabel("Select all duplicate photos for deletion")

                        Button {
                            viewModel.clearDeleteSelection()
                        } label: {
                            Label("None", systemImage: "circle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.selectedDeleteCount == 0)
                        .accessibilityLabel("Clear all duplicate deletion selections")
                    }
                    .font(.caption)

                    if viewModel.authorizationStatus == .limited {
                        Text("Limited access is active. Results only include selected photos.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline)
            }

            ForEach(viewModel.groups) { group in
                DuplicatePhotoGroupSection(
                    group: group,
                    service: service,
                    onToggleDeleteSelection: { assetID in
                        let isSelected = group.selectedDeleteAssetIDs.contains(assetID)
                        viewModel.setDeleteSelection(!isSelected, for: assetID, in: group.id)
                    },
                    onSelectAll: {
                        viewModel.selectAllForDeletion(in: group.id)
                    },
                    onSelectNone: {
                        viewModel.clearDeleteSelection(in: group.id)
                    },
                    onDeleteSelected: {
                        viewModel.deleteSelectedAssets(in: group.id)
                    }
                )
            }
        }
    }

    private var bottomNotice: some View {
        VStack(spacing: 0) {
            if viewModel.state == .ready || viewModel.state == .deleting {
                Button(role: .destructive) {
                    viewModel.deleteSelectedAssets()
                } label: {
                    if viewModel.state == .deleting {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else {
                        Label("Delete \(viewModel.selectedDeleteCount) Selected", systemImage: "trash")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.selectedDeleteCount == 0 || viewModel.state == .deleting)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
            }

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
                viewModel.scan()
            } label: {
                Label(actionTitle, systemImage: "magnifyingglass")
            }
            .buttonStyle(.bordered)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct DuplicatePhotoGroupSection: View {
    let group: DuplicatePhotoGroup
    let service: PhotoLibraryServicing
    let onToggleDeleteSelection: (String) -> Void
    let onSelectAll: () -> Void
    let onSelectNone: () -> Void
    let onDeleteSelected: () -> Void

    var body: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(group.assets) { asset in
                        DuplicateCandidateCell(
                            asset: asset,
                            service: service,
                            isKeep: group.keepAssetID == asset.id,
                            isDeleteSelected: group.selectedDeleteAssetIDs.contains(asset.id),
                            onToggleDeleteSelection: {
                                onToggleDeleteSelection(asset.id)
                            }
                        )
                    }
                }
                .padding(.vertical, 4)
            }

            HStack(spacing: 10) {
                Button {
                    onSelectAll()
                } label: {
                    Label("All", systemImage: "checkmark.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(group.selectedDeleteAssetIDs.count == group.assets.count)
                .accessibilityLabel("Select all photos in this group for deletion")

                Button {
                    onSelectNone()
                } label: {
                    Label("None", systemImage: "circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(group.selectedDeleteAssetIDs.isEmpty)
                .accessibilityLabel("Clear deletion selection in this group")
            }
            .font(.caption)
        } header: {
            HStack {
                Text("\(group.assets.count) similar photos")
                Spacer()
                Button(role: .destructive) {
                    onDeleteSelected()
                } label: {
                    Image(systemName: "trash")
                }
                .disabled(group.selectedDeleteAssetIDs.isEmpty)
                .accessibilityLabel("Delete selected photos in this group")
            }
        }
    }
}

private struct DuplicateCandidateCell: View {
    let asset: PhotoLibraryAsset
    let service: PhotoLibraryServicing
    let isKeep: Bool
    let isDeleteSelected: Bool
    let onToggleDeleteSelection: () -> Void

    var body: some View {
        Button {
            onToggleDeleteSelection()
        } label: {
            ZStack(alignment: .topTrailing) {
                ThumbnailView(asset: asset, service: service, sideLength: 112)
                badge
                    .padding(6)
            }
        }
        .buttonStyle(.plain)
        .frame(width: 112)
        .accessibilityLabel(isDeleteSelected ? "Selected for deletion" : "Not selected for deletion")
    }

    @ViewBuilder
    private var badge: some View {
        if isKeep {
            Image(systemName: "checkmark")
                .font(.caption.bold())
                .foregroundStyle(.white)
                .padding(6)
                .background(Color.green, in: Circle())
        } else if isDeleteSelected {
            Image(systemName: "trash")
                .font(.caption.bold())
                .foregroundStyle(.white)
                .padding(6)
                .background(Color.red, in: Circle())
        }
    }
}
