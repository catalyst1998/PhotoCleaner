import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = RandomPhotoReviewViewModel()
    private let service = PhotoLibraryService()

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.state {
                case .checking, .loading:
                    loadingView
                case .needsPermission:
                    permissionView
                case .ready:
                    RandomPhotoReviewDeckView(viewModel: viewModel, service: service)
                case .empty(let status):
                    emptyView(status: status)
                case .complete:
                    messageView(
                        systemImage: "checkmark.circle",
                        title: "Review Complete",
                        message: "You finished this random batch."
                    )
                case .denied:
                    messageView(
                        systemImage: "lock.slash",
                        title: "Photo Access Denied",
                        message: "Enable photo access in Settings to start cleaning your library."
                    )
                case .restricted:
                    messageView(
                        systemImage: "lock.shield",
                        title: "Photo Access Restricted",
                        message: "Photo access is restricted on this device."
                    )
                case .error(let message):
                    messageView(
                        systemImage: "exclamationmark.triangle",
                        title: "Photo Library Error",
                        message: message
                    )
                }
            }
            .navigationTitle("PhotoCleaner")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.startNewSession()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Start a new random review")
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
        }
        .onAppear {
            viewModel.start()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            viewModel.refreshCurrentSession()
        }
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Preparing random review")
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
                Text("Review Your Photos")
                    .font(.title2.bold())
                Text("PhotoCleaner needs photo access before it can build a random review deck.")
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

    private func emptyView(status: PhotoLibraryAuthorizationStatus) -> some View {
        messageView(
            systemImage: status == .limited ? "photo.badge.plus" : "photo",
            title: status == .limited ? "No Selected Photos" : "No Photos Found",
            message: status == .limited
                ? "Your limited selection does not include accessible photos."
                : "There are no accessible photos in your library."
        )
    }

    private func messageView(systemImage: String, title: String, message: String) -> some View {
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
                viewModel.startNewSession()
            } label: {
                Label("New Random Batch", systemImage: "shuffle")
            }
            .buttonStyle(.bordered)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
