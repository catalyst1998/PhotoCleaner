import Combine
import Foundation
import SwiftUI

@MainActor
final class RandomPhotoReviewViewModel: ObservableObject {
    enum ViewState: Equatable {
        case checking
        case needsPermission
        case loading
        case ready
        case empty(PhotoLibraryAuthorizationStatus)
        case complete
        case denied
        case restricted
        case error(String)
    }

    enum DragAction: Equatable {
        case previous
        case next
        case delete
        case none
    }

    enum DeletionResult: Equatable {
        case deleted
        case cancelled
        case failed
    }

    struct PendingDeletion {
        let asset: PhotoLibraryAsset
        let deckIndex: Int
    }

    @Published private(set) var state: ViewState = .checking
    @Published private(set) var authorizationStatus: PhotoLibraryAuthorizationStatus = .notDetermined
    @Published private(set) var accessibleAssetCount = 0
    @Published private(set) var deckAssets: [PhotoLibraryAsset] = []
    @Published private(set) var currentIndex = 0
    @Published private(set) var isDeletingCurrentAsset = false
    @Published var notice: String?

    private let windowSize: Int
    private let service: PhotoLibraryServicing
    private let selector: RandomPhotoBatchSelector
    private let changeStream: AsyncStream<Void>?
    private var remainingAssets: [PhotoLibraryAsset] = []
    private var changeTask: Task<Void, Never>?

    var currentAsset: PhotoLibraryAsset? {
        guard deckAssets.indices.contains(currentIndex) else { return nil }
        return deckAssets[currentIndex]
    }

    var progressText: String {
        guard !deckAssets.isEmpty else { return "0/0" }
        return "\(currentIndex + 1)/\(accessibleAssetCount)"
    }

    var windowAssets: [PhotoLibraryAsset] {
        guard deckAssets.indices.contains(currentIndex) else { return [] }
        return Array(deckAssets[currentIndex..<deckAssets.count].prefix(windowSize))
    }

    var canMovePrevious: Bool {
        currentIndex > 0
    }

    var canMoveNext: Bool {
        currentIndex < deckAssets.count - 1
    }

    convenience init() {
        self.init(service: PhotoLibraryService())
    }

    init(
        service: PhotoLibraryServicing,
        selector: RandomPhotoBatchSelector = RandomPhotoBatchSelector(),
        changeStream: AsyncStream<Void>? = nil
    ) {
        self.windowSize = max(0, selector.limit)
        self.service = service
        self.selector = selector
        if let changeStream {
            self.changeStream = changeStream
        } else if let photoService = service as? PhotoLibraryService {
            self.changeStream = photoService.libraryChanges()
        } else {
            self.changeStream = nil
        }
    }

    deinit {
        changeTask?.cancel()
    }

    func start() {
        startNewSession()
        observeLibraryChanges()
    }

    func preloadIfNeeded() {
        switch state {
        case .checking, .needsPermission, .empty, .denied, .restricted, .error:
            startNewSession()
            observeLibraryChanges()
        case .loading, .ready, .complete:
            observeLibraryChanges()
        }
    }

    func requestAccess() {
        Task {
            authorizationStatus = await service.requestAuthorization()
            await loadNewSession()
        }
    }

    func startNewSession() {
        authorizationStatus = service.authorizationStatus()
        Task {
            await loadNewSession()
        }
    }

    func refreshCurrentSession() {
        Task {
            await refreshExistingSession()
        }
    }

    func moveNext() {
        guard canMoveNext else { return }
        currentIndex += 1
        replenishWindow()
    }

    func movePrevious() {
        guard canMovePrevious else { return }
        currentIndex -= 1
    }

    func handleDragEnd(_ translation: CGSize) {
        switch Self.classifyDrag(translation) {
        case .previous:
            movePrevious()
        case .next:
            moveNext()
        case .delete:
            deleteCurrentAsset()
        case .none:
            break
        }
    }

    func deleteCurrentAsset() {
        Task {
            _ = await deleteCurrentAssetAndWait()
        }
    }

    func deleteCurrentAssetAndWait() async -> DeletionResult {
        guard let asset = currentAsset, !isDeletingCurrentAsset else { return .failed }

        isDeletingCurrentAsset = true
        notice = nil

        do {
            try await service.delete(asset)
            removeDeletedAsset(asset)
            notice = "Photo deleted."
            isDeletingCurrentAsset = false
            return .deleted
        } catch PhotoLibraryError.deletionCancelled {
            notice = PhotoLibraryError.deletionCancelled.localizedDescription
            isDeletingCurrentAsset = false
            return .cancelled
        } catch let error as PhotoLibraryError {
            notice = error.localizedDescription
            isDeletingCurrentAsset = false
            return .failed
        } catch {
            notice = PhotoLibraryError.deletionFailed(error.localizedDescription).localizedDescription
            isDeletingCurrentAsset = false
            return .failed
        }
    }

    func stageCurrentAssetForDeletion() -> PendingDeletion? {
        guard let asset = currentAsset, !isDeletingCurrentAsset else { return nil }

        let pendingDeletion = PendingDeletion(asset: asset, deckIndex: currentIndex)
        deckAssets.remove(at: currentIndex)
        clampCurrentIndex()
        replenishWindow()
        state = deckAssets.isEmpty ? .complete : .ready
        return pendingDeletion
    }

    func deleteStagedAssetAndWait(_ pendingDeletion: PendingDeletion) async -> DeletionResult {
        guard !isDeletingCurrentAsset else { return .failed }

        isDeletingCurrentAsset = true
        notice = nil

        do {
            try await service.delete(pendingDeletion.asset)
            accessibleAssetCount = max(0, accessibleAssetCount - 1)
            remainingAssets.removeAll { $0.id == pendingDeletion.asset.id }
            notice = "Photo deleted."
            isDeletingCurrentAsset = false
            state = deckAssets.isEmpty ? .complete : .ready
            return .deleted
        } catch PhotoLibraryError.deletionCancelled {
            restoreStagedAsset(pendingDeletion)
            notice = PhotoLibraryError.deletionCancelled.localizedDescription
            isDeletingCurrentAsset = false
            return .cancelled
        } catch let error as PhotoLibraryError {
            restoreStagedAsset(pendingDeletion)
            notice = error.localizedDescription
            isDeletingCurrentAsset = false
            return .failed
        } catch {
            restoreStagedAsset(pendingDeletion)
            notice = PhotoLibraryError.deletionFailed(error.localizedDescription).localizedDescription
            isDeletingCurrentAsset = false
            return .failed
        }
    }

    static func classifyDrag(
        _ translation: CGSize,
        horizontalThreshold: CGFloat = 80,
        upwardThreshold: CGFloat = 110
    ) -> DragAction {
        let horizontal = translation.width
        let vertical = translation.height

        if vertical < -upwardThreshold && abs(vertical) > abs(horizontal) {
            return .delete
        }

        if abs(horizontal) > horizontalThreshold && abs(horizontal) > abs(vertical) {
            return horizontal < 0 ? .next : .previous
        }

        return .none
    }

    private func loadNewSession() async {
        notice = nil

        switch authorizationStatus {
        case .notDetermined:
            resetDeck()
            state = .needsPermission
        case .denied:
            resetDeck()
            state = .denied
        case .restricted:
            resetDeck()
            state = .restricted
        case .authorized, .limited:
            state = .loading
            do {
                let assets = try await service.fetchAssets()
                accessibleAssetCount = assets.count
                let orderedAssets = selector.order(assets)
                deckAssets = Array(orderedAssets.prefix(windowSize))
                remainingAssets = Array(orderedAssets.dropFirst(windowSize))
                currentIndex = 0
                state = deckAssets.isEmpty ? .empty(authorizationStatus) : .ready
            } catch let error as PhotoLibraryError {
                resetDeck()
                state = .error(error.localizedDescription)
            } catch {
                resetDeck()
                state = .error(PhotoLibraryError.fetchFailed(error.localizedDescription).localizedDescription)
            }
        case .unknown:
            resetDeck()
            state = .error("Photo library access is unavailable.")
        }
    }

    private func refreshExistingSession() async {
        authorizationStatus = service.authorizationStatus()

        guard authorizationStatus.canLoadAssets else {
            await loadNewSession()
            return
        }

        do {
            let assets = try await service.fetchAssets()
            accessibleAssetCount = assets.count
            let accessibleIds = Set(assets.map(\.id))
            deckAssets.removeAll { !accessibleIds.contains($0.id) }
            remainingAssets.removeAll { !accessibleIds.contains($0.id) }
            clampCurrentIndex()
            replenishWindow()

            if deckAssets.isEmpty {
                state = assets.isEmpty ? .empty(authorizationStatus) : .complete
            } else {
                state = .ready
            }
        } catch let error as PhotoLibraryError {
            state = .error(error.localizedDescription)
        } catch {
            state = .error(PhotoLibraryError.fetchFailed(error.localizedDescription).localizedDescription)
        }
    }

    private func removeDeletedAsset(_ asset: PhotoLibraryAsset) {
        accessibleAssetCount = max(0, accessibleAssetCount - 1)
        deckAssets.removeAll { $0.id == asset.id }
        remainingAssets.removeAll { $0.id == asset.id }
        clampCurrentIndex()
        replenishWindow()
        state = deckAssets.isEmpty ? .complete : .ready
    }

    private func replenishWindow() {
        guard windowSize > 0 else { return }

        while deckAssets.count - currentIndex < windowSize, !remainingAssets.isEmpty {
            deckAssets.append(remainingAssets.removeFirst())
        }
    }

    private func restoreStagedAsset(_ pendingDeletion: PendingDeletion) {
        deckAssets.removeAll { $0.id == pendingDeletion.asset.id }
        remainingAssets.removeAll { $0.id == pendingDeletion.asset.id }

        let restoredIndex = min(pendingDeletion.deckIndex, deckAssets.count)
        deckAssets.insert(pendingDeletion.asset, at: restoredIndex)
        currentIndex = restoredIndex
        state = .ready
    }

    private func clampCurrentIndex() {
        if deckAssets.isEmpty {
            currentIndex = 0
        } else {
            currentIndex = min(currentIndex, deckAssets.count - 1)
        }
    }

    private func resetDeck() {
        accessibleAssetCount = 0
        deckAssets = []
        remainingAssets = []
        currentIndex = 0
    }

    private func observeLibraryChanges() {
        guard changeTask == nil, let changeStream else { return }

        changeTask = Task { [weak self] in
            for await _ in changeStream {
                guard !Task.isCancelled else { return }
                await self?.refreshExistingSession()
            }
        }
    }
}
