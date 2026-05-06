import PhotosUI
import SwiftUI

struct RandomPhotoReviewDeckView: View {
    @ObservedObject var viewModel: RandomPhotoReviewViewModel
    let service: PhotoLibraryServicing

    @State private var dragOffset: CGSize = .zero
    @State private var draggedAssetID: String?

    var body: some View {
        VStack(spacing: 18) {
            header

            GeometryReader { proxy in
                let cardWidth = min(proxy.size.width - 32, 420)
                let cardHeight = min(proxy.size.height, cardWidth * 1.35)

                ZStack {
                    ForEach(visibleCards.reversed(), id: \.asset.id) { item in
                        let style = cardStyle(for: item)
                        ReviewCardView(
                            asset: item.asset,
                            service: service,
                            size: CGSize(width: cardWidth, height: cardHeight)
                        )
                        .scaleEffect(style.scale)
                        .offset(y: style.yOffset)
                        .opacity(item.depth > 2 ? 0 : 1)
                        .zIndex(Double(10 - item.depth))
                        .offset(item.asset.id == draggedAssetID ? dragOffset : .zero)
                        .rotationEffect(.degrees(item.asset.id == draggedAssetID ? Double(dragOffset.width / 18) : 0))
                        .allowsHitTesting(item.depth == 0)
                        .gesture(dragGesture)
                        .animation(.spring(response: 0.28, dampingFraction: 0.84), value: dragOffset)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            footer
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 18)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(viewModel.authorizationStatus.displayName, systemImage: "photo.badge.checkmark")
                Spacer()
                Text(viewModel.progressText)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .font(.subheadline)

            if viewModel.authorizationStatus == .limited {
                Text("Limited access is active. This deck only uses selected photos.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 16) {
            Button {
                viewModel.movePrevious()
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.bordered)
            .disabled(!viewModel.canMovePrevious)
            .accessibilityLabel("Previous photo")

            Button(role: .destructive) {
                viewModel.deleteCurrentAsset()
            } label: {
                if viewModel.isDeletingCurrentAsset {
                    ProgressView()
                        .frame(width: 44, height: 44)
                } else {
                    Image(systemName: "trash")
                        .frame(width: 44, height: 44)
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.currentAsset == nil || viewModel.isDeletingCurrentAsset)
            .accessibilityLabel("Delete current photo")

            Button {
                viewModel.moveNext()
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.bordered)
            .disabled(!viewModel.canMoveNext)
            .accessibilityLabel("Next photo")
        }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                if draggedAssetID == nil {
                    draggedAssetID = viewModel.currentAsset?.id
                }
                dragOffset = value.translation
            }
            .onEnded { value in
                let action = resolvedDragAction(for: value.translation)
                withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                    switch action {
                    case .next:
                        dragOffset = CGSize(width: -500, height: 0)
                    case .previous:
                        dragOffset = CGSize(width: 500, height: 0)
                    case .delete:
                        dragOffset = CGSize(width: 0, height: -700)
                    case .none:
                        dragOffset = .zero
                    }
                }

                let completionDelay = action == .none ? 0.12 : 0.24
                DispatchQueue.main.asyncAfter(deadline: .now() + completionDelay) {
                    if action == .delete {
                        handleSwipeDeleteCommit()
                        return
                    }

                    var transaction = Transaction()
                    transaction.animation = nil
                    withTransaction(transaction) {
                        if action == .previous {
                            handleResolvedDragAction(action)
                        }
                        dragOffset = .zero
                        draggedAssetID = nil
                        if action != .previous {
                            handleResolvedDragAction(action)
                        }
                    }
                }
            }
    }

    private func handleSwipeDeleteCommit() {
        guard let pendingDeletion = viewModel.stageCurrentAssetForDeletion() else {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                dragOffset = .zero
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                draggedAssetID = nil
            }
            return
        }

        var transaction = Transaction()
        transaction.animation = nil
        withTransaction(transaction) {
            dragOffset = .zero
            draggedAssetID = nil
        }

        Task {
            let result = await viewModel.deleteStagedAssetAndWait(pendingDeletion)

            switch result {
            case .deleted:
                break
            case .cancelled, .failed:
                break
            }
        }
    }

    private var visibleCards: [(asset: PhotoLibraryAsset, depth: Int)] {
        guard let currentAsset = viewModel.currentAsset else { return [] }

        if draggedAssetID == currentAsset.id, dragOffset.width > 0, viewModel.canMovePrevious {
            var cards: [(asset: PhotoLibraryAsset, depth: Int)] = [
                (currentAsset, 0),
                (viewModel.deckAssets[viewModel.currentIndex - 1], 1)
            ]

            if viewModel.deckAssets.indices.contains(viewModel.currentIndex + 1) {
                cards.append((viewModel.deckAssets[viewModel.currentIndex + 1], 2))
            }

            return cards
        }

        return Array(viewModel.windowAssets.enumerated())
            .prefix(3)
            .map { index, asset in (asset, index) }
    }

    private func cardStyle(for item: (asset: PhotoLibraryAsset, depth: Int)) -> (scale: CGFloat, yOffset: CGFloat) {
        guard item.depth > 0 else {
            return (1, 0)
        }

        let progress = swipeProgress
        let adjustedDepth = max(0, CGFloat(item.depth) - progress)
        return (
            1 - adjustedDepth * 0.045,
            adjustedDepth * 14
        )
    }

    private var swipeProgress: CGFloat {
        let horizontalProgress = min(abs(dragOffset.width) / 160, 1)
        let deleteProgress = min(max(-dragOffset.height, 0) / 180, 1)
        return max(horizontalProgress, deleteProgress)
    }

    private func resolvedDragAction(for translation: CGSize) -> RandomPhotoReviewViewModel.DragAction {
        let action = RandomPhotoReviewViewModel.classifyDrag(translation)

        switch action {
        case .previous:
            return viewModel.canMovePrevious ? .previous : .none
        case .next:
            return viewModel.canMoveNext ? .next : .none
        case .delete:
            return viewModel.currentAsset == nil || viewModel.isDeletingCurrentAsset ? .none : .delete
        case .none:
            return .none
        }
    }

    private func handleResolvedDragAction(_ action: RandomPhotoReviewViewModel.DragAction) {
        switch action {
        case .previous:
            viewModel.movePrevious()
        case .next:
            viewModel.moveNext()
        case .delete:
            viewModel.deleteCurrentAsset()
        case .none:
            break
        }
    }
}

struct ReviewCardView: View {
    let asset: PhotoLibraryAsset
    let service: PhotoLibraryServicing
    let size: CGSize

    @State private var image: UIImage?
    @State private var livePhoto: PHLivePhoto?
    @State private var isPlayingLivePhoto = false
    @State private var isLoadingLivePhoto = false
    @State private var loadError: String?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.secondarySystemBackground))

            if let livePhoto, isPlayingLivePhoto {
                LivePhotoPlayerView(livePhoto: livePhoto, isPlaying: isPlayingLivePhoto)
                    .frame(width: size.width, height: size.height)
            } else if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.width, height: size.height)
            } else if loadError != nil {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.title2)
                    Text("Could not load photo")
                        .font(.footnote)
                }
                .foregroundStyle(.secondary)
            } else {
                ProgressView()
            }

            if asset.isLivePhoto {
                VStack {
                    HStack {
                        Image(systemName: "livephoto")
                            .font(.headline)
                            .padding(8)
                            .background(.ultraThinMaterial, in: Circle())
                        Spacer()
                    }
                    Spacer()
                }
                .padding(12)
            }

            if isLoadingLivePhoto {
                ProgressView()
                    .padding(12)
                    .background(.ultraThinMaterial, in: Circle())
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.2), radius: 16, x: 0, y: 10)
        .simultaneousGesture(livePhotoPressGesture)
        .task(id: asset.id) {
            await loadImage()
        }
        .accessibilityLabel("Review photo")
    }

    private func loadImage() async {
        do {
            image = try await service.thumbnail(
                for: asset,
                targetSize: CGSize(width: size.width * 2, height: size.height * 2)
            )
            livePhoto = nil
            isPlayingLivePhoto = false
            loadError = nil
        } catch {
            image = nil
            livePhoto = nil
            isPlayingLivePhoto = false
            loadError = error.localizedDescription
        }
    }

    private var livePhotoPressGesture: some Gesture {
        LongPressGesture(minimumDuration: 0.28)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                guard asset.isLivePhoto else { return }

                if case .second(true, _) = value {
                    startLivePhotoPlayback()
                }
            }
            .onEnded { _ in
                guard asset.isLivePhoto else { return }
                isPlayingLivePhoto = false
            }
    }

    private func startLivePhotoPlayback() {
        if livePhoto != nil {
            isPlayingLivePhoto = true
            return
        }

        guard !isLoadingLivePhoto else { return }
        isLoadingLivePhoto = true

        Task {
            do {
                livePhoto = try await service.livePhoto(
                    for: asset,
                    targetSize: CGSize(width: size.width * 2, height: size.height * 2)
                )
                isPlayingLivePhoto = true
            } catch {
                loadError = error.localizedDescription
            }

            isLoadingLivePhoto = false
        }
    }
}

struct LivePhotoPlayerView: UIViewRepresentable {
    let livePhoto: PHLivePhoto
    let isPlaying: Bool

    func makeUIView(context: Context) -> PHLivePhotoView {
        let view = PHLivePhotoView()
        view.contentMode = .scaleAspectFit
        view.clipsToBounds = true
        return view
    }

    func updateUIView(_ view: PHLivePhotoView, context: Context) {
        view.livePhoto = livePhoto

        if isPlaying {
            view.startPlayback(with: .full)
        } else {
            view.stopPlayback()
        }
    }
}
