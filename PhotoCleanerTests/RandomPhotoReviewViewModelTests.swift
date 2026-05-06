import UIKit
import PhotosUI
import XCTest
@testable import PhotoCleaner

final class RandomPhotoReviewViewModelTests: XCTestCase {
    func testRandomBatchSelectionWithZeroAssets() {
        let selector = RandomPhotoBatchSelector()

        XCTAssertTrue(selector.select(from: []).isEmpty)
    }

    func testRandomBatchSelectionWithFewerThanTenAssets() {
        let assets = makeAssets(count: 4)
        let selector = RandomPhotoBatchSelector(shuffle: { $0 })

        XCTAssertEqual(selector.select(from: assets), assets)
    }

    func testRandomBatchSelectionWithExactlyTenAssets() {
        let assets = makeAssets(count: 10)
        let selector = RandomPhotoBatchSelector(shuffle: { $0 })

        XCTAssertEqual(selector.select(from: assets).count, 10)
    }

    func testRandomBatchSelectionWithMoreThanTenAssets() {
        let assets = makeAssets(count: 14)
        let selector = RandomPhotoBatchSelector(shuffle: { $0 })

        XCTAssertEqual(selector.select(from: assets), Array(assets.prefix(10)))
    }

    @MainActor
    func testDragClassification() {
        XCTAssertEqual(RandomPhotoReviewViewModel.classifyDrag(CGSize(width: -120, height: 10)), .next)
        XCTAssertEqual(RandomPhotoReviewViewModel.classifyDrag(CGSize(width: 120, height: 10)), .previous)
        XCTAssertEqual(RandomPhotoReviewViewModel.classifyDrag(CGSize(width: 5, height: -140)), .delete)
        XCTAssertEqual(RandomPhotoReviewViewModel.classifyDrag(CGSize(width: 30, height: -30)), .none)
    }

    @MainActor
    func testStartCreatesDeckWithAtMostTenAssets() async {
        let service = FakeDeckPhotoLibraryService(status: .authorized, assets: makeAssets(count: 12))
        let selector = RandomPhotoBatchSelector(shuffle: { $0 })
        let viewModel = RandomPhotoReviewViewModel(service: service, selector: selector)

        viewModel.start()
        await Task.yield()

        XCTAssertEqual(viewModel.state, .ready)
        XCTAssertEqual(viewModel.deckAssets.count, 10)
        XCTAssertEqual(viewModel.progressText, "1/12")
        XCTAssertEqual(viewModel.windowAssets.count, 10)
    }

    @MainActor
    func testStartWithLimitedFewerThanTenAssetsCreatesSmallerDeck() async {
        let service = FakeDeckPhotoLibraryService(status: .limited, assets: makeAssets(count: 3))
        let selector = RandomPhotoBatchSelector(shuffle: { $0 })
        let viewModel = RandomPhotoReviewViewModel(service: service, selector: selector)

        viewModel.start()
        await Task.yield()

        XCTAssertEqual(viewModel.authorizationStatus, .limited)
        XCTAssertEqual(viewModel.state, .ready)
        XCTAssertEqual(viewModel.deckAssets.count, 3)
        XCTAssertEqual(viewModel.windowAssets.count, 3)
    }

    @MainActor
    func testStartWithEmptyLibraryShowsEmptyState() async {
        let service = FakeDeckPhotoLibraryService(status: .authorized, assets: [])
        let viewModel = RandomPhotoReviewViewModel(service: service)

        viewModel.start()
        await Task.yield()

        XCTAssertEqual(viewModel.state, .empty(.authorized))
    }

    @MainActor
    func testPermissionStatesDoNotFetchAssets() async {
        let deniedService = FakeDeckPhotoLibraryService(status: .denied)
        let deniedViewModel = RandomPhotoReviewViewModel(service: deniedService)

        deniedViewModel.start()
        await Task.yield()

        XCTAssertEqual(deniedViewModel.state, .denied)
        XCTAssertEqual(deniedService.fetchAssetsCallCount, 0)

        let restrictedService = FakeDeckPhotoLibraryService(status: .restricted)
        let restrictedViewModel = RandomPhotoReviewViewModel(service: restrictedService)

        restrictedViewModel.start()
        await Task.yield()

        XCTAssertEqual(restrictedViewModel.state, .restricted)
        XCTAssertEqual(restrictedService.fetchAssetsCallCount, 0)
    }

    @MainActor
    func testNotDeterminedRequestsPermissionThenLoads() async {
        let service = FakeDeckPhotoLibraryService(
            status: .notDetermined,
            requestedStatus: .authorized,
            assets: makeAssets(count: 2)
        )
        let viewModel = RandomPhotoReviewViewModel(service: service, selector: RandomPhotoBatchSelector(shuffle: { $0 }))

        viewModel.requestAccess()
        await Task.yield()
        await Task.yield()

        XCTAssertEqual(viewModel.authorizationStatus, .authorized)
        XCTAssertEqual(viewModel.state, .ready)
        XCTAssertEqual(viewModel.deckAssets.count, 2)
    }

    @MainActor
    func testNavigationReplenishesWindowWithoutWrappingPastLibrary() async {
        let assets = makeAssets(count: 12)
        let service = FakeDeckPhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = RandomPhotoReviewViewModel(service: service, selector: RandomPhotoBatchSelector(shuffle: { $0 }))

        viewModel.start()
        await Task.yield()

        viewModel.movePrevious()
        XCTAssertEqual(viewModel.currentIndex, 0)
        XCTAssertEqual(viewModel.windowAssets, Array(assets.prefix(10)))

        viewModel.moveNext()
        XCTAssertEqual(viewModel.currentIndex, 1)
        XCTAssertEqual(viewModel.windowAssets, Array(assets[1...10]))

        viewModel.moveNext()
        XCTAssertEqual(viewModel.currentIndex, 2)
        XCTAssertEqual(viewModel.windowAssets, Array(assets[2...11]))

        for _ in 0..<20 {
            viewModel.moveNext()
        }

        XCTAssertEqual(viewModel.currentIndex, 11)
        XCTAssertFalse(viewModel.canMoveNext)
    }

    @MainActor
    func testDeletionSuccessReplenishesWindowWhenUnseenAssetsRemain() async {
        let assets = makeAssets(count: 12)
        let service = FakeDeckPhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = RandomPhotoReviewViewModel(service: service, selector: RandomPhotoBatchSelector(shuffle: { $0 }))

        viewModel.start()
        await Task.yield()
        let result = await viewModel.deleteCurrentAssetAndWait()

        XCTAssertEqual(result, .deleted)
        XCTAssertEqual(viewModel.deckAssets.count, 10)
        XCTAssertEqual(viewModel.windowAssets.count, 10)
        XCTAssertEqual(viewModel.windowAssets.first, assets[1])
        XCTAssertEqual(viewModel.windowAssets.last, assets[10])
        XCTAssertEqual(viewModel.accessibleAssetCount, 11)
        XCTAssertEqual(viewModel.state, .ready)
        XCTAssertEqual(viewModel.currentIndex, 0)
    }

    @MainActor
    func testDeletionSuccessShrinksWindowWhenNoUnseenAssetsRemain() async {
        let assets = makeAssets(count: 3)
        let service = FakeDeckPhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = RandomPhotoReviewViewModel(service: service, selector: RandomPhotoBatchSelector(shuffle: { $0 }))

        viewModel.start()
        await Task.yield()
        let result = await viewModel.deleteCurrentAssetAndWait()

        XCTAssertEqual(result, .deleted)
        XCTAssertEqual(viewModel.deckAssets, Array(assets.dropFirst()))
        XCTAssertEqual(viewModel.windowAssets, Array(assets.dropFirst()))
        XCTAssertEqual(viewModel.accessibleAssetCount, 2)
        XCTAssertEqual(viewModel.state, .ready)
    }

    @MainActor
    func testStagedDeletionRemovesCardAndConfirmKeepsReplacement() async throws {
        let assets = makeAssets(count: 12)
        let service = FakeDeckPhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = RandomPhotoReviewViewModel(service: service, selector: RandomPhotoBatchSelector(shuffle: { $0 }))

        viewModel.start()
        await Task.yield()
        let pendingDeletion = try XCTUnwrap(viewModel.stageCurrentAssetForDeletion())

        XCTAssertEqual(pendingDeletion.asset, assets[0])
        XCTAssertEqual(viewModel.windowAssets.count, 10)
        XCTAssertEqual(viewModel.windowAssets.first, assets[1])
        XCTAssertEqual(viewModel.windowAssets.last, assets[10])

        let result = await viewModel.deleteStagedAssetAndWait(pendingDeletion)

        XCTAssertEqual(result, .deleted)
        XCTAssertEqual(viewModel.accessibleAssetCount, 11)
        XCTAssertEqual(viewModel.windowAssets.first, assets[1])
        XCTAssertFalse(viewModel.deckAssets.contains(assets[0]))
    }

    @MainActor
    func testStagedDeletionCancellationRestoresCard() async throws {
        let assets = makeAssets(count: 12)
        let service = FakeDeckPhotoLibraryService(status: .authorized, assets: assets, deleteError: .deletionCancelled)
        let viewModel = RandomPhotoReviewViewModel(service: service, selector: RandomPhotoBatchSelector(shuffle: { $0 }))

        viewModel.start()
        await Task.yield()
        let pendingDeletion = try XCTUnwrap(viewModel.stageCurrentAssetForDeletion())

        XCTAssertEqual(viewModel.windowAssets.first, assets[1])

        let result = await viewModel.deleteStagedAssetAndWait(pendingDeletion)

        XCTAssertEqual(result, .cancelled)
        XCTAssertEqual(viewModel.accessibleAssetCount, 12)
        XCTAssertEqual(viewModel.currentIndex, 0)
        XCTAssertEqual(viewModel.windowAssets.first, assets[0])
        XCTAssertTrue(viewModel.deckAssets.contains(assets[10]))
        XCTAssertEqual(viewModel.state, .ready)
    }

    @MainActor
    func testDeletionCancellationKeepsCurrentCard() async {
        let assets = makeAssets(count: 2)
        let service = FakeDeckPhotoLibraryService(status: .authorized, assets: assets, deleteError: .deletionCancelled)
        let viewModel = RandomPhotoReviewViewModel(service: service, selector: RandomPhotoBatchSelector(shuffle: { $0 }))

        viewModel.start()
        await Task.yield()
        let result = await viewModel.deleteCurrentAssetAndWait()

        XCTAssertEqual(result, .cancelled)
        XCTAssertEqual(viewModel.deckAssets, assets)
        XCTAssertEqual(viewModel.state, .ready)
    }

    @MainActor
    func testDeletionFailureKeepsCurrentCard() async {
        let assets = makeAssets(count: 2)
        let service = FakeDeckPhotoLibraryService(status: .authorized, assets: assets, deleteError: .deletionFailed("Nope."))
        let viewModel = RandomPhotoReviewViewModel(service: service, selector: RandomPhotoBatchSelector(shuffle: { $0 }))

        viewModel.start()
        await Task.yield()
        let result = await viewModel.deleteCurrentAssetAndWait()

        XCTAssertEqual(result, .failed)
        XCTAssertEqual(viewModel.deckAssets, assets)
        XCTAssertEqual(viewModel.state, .ready)
        XCTAssertNotNil(viewModel.notice)
    }

    @MainActor
    func testDeletingLastCardCompletesReview() async {
        let service = FakeDeckPhotoLibraryService(status: .authorized, assets: makeAssets(count: 1))
        let viewModel = RandomPhotoReviewViewModel(service: service, selector: RandomPhotoBatchSelector(shuffle: { $0 }))

        viewModel.start()
        await Task.yield()
        let result = await viewModel.deleteCurrentAssetAndWait()

        XCTAssertEqual(result, .deleted)
        XCTAssertTrue(viewModel.deckAssets.isEmpty)
        XCTAssertEqual(viewModel.state, .complete)
    }

    @MainActor
    func testRefreshRemovesInaccessibleDeckCardsAndClampsIndex() async {
        let assets = makeAssets(count: 3)
        let service = FakeDeckPhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = RandomPhotoReviewViewModel(service: service, selector: RandomPhotoBatchSelector(shuffle: { $0 }))

        viewModel.start()
        await Task.yield()
        viewModel.moveNext()
        viewModel.moveNext()
        service.assets = [assets[0]]
        viewModel.refreshCurrentSession()
        await Task.yield()

        XCTAssertEqual(viewModel.deckAssets, [assets[0]])
        XCTAssertEqual(viewModel.currentIndex, 0)
        XCTAssertEqual(viewModel.state, .ready)
    }
}

private func makeAssets(count: Int) -> [PhotoLibraryAsset] {
    (0..<count).map {
        PhotoLibraryAsset(
            id: "asset-\($0)",
            creationDate: nil,
            pixelWidth: 300 + $0,
            pixelHeight: 200 + $0,
            isLivePhoto: false
        )
    }
}

private final class FakeDeckPhotoLibraryService: PhotoLibraryServicing {
    var status: PhotoLibraryAuthorizationStatus
    let requestedStatus: PhotoLibraryAuthorizationStatus
    var assets: [PhotoLibraryAsset]
    let fetchError: PhotoLibraryError?
    let deleteError: PhotoLibraryError?
    private(set) var fetchAssetsCallCount = 0

    init(
        status: PhotoLibraryAuthorizationStatus,
        requestedStatus: PhotoLibraryAuthorizationStatus? = nil,
        assets: [PhotoLibraryAsset] = [],
        fetchError: PhotoLibraryError? = nil,
        deleteError: PhotoLibraryError? = nil
    ) {
        self.status = status
        self.requestedStatus = requestedStatus ?? status
        self.assets = assets
        self.fetchError = fetchError
        self.deleteError = deleteError
    }

    func authorizationStatus() -> PhotoLibraryAuthorizationStatus {
        status
    }

    func requestAuthorization() async -> PhotoLibraryAuthorizationStatus {
        status = requestedStatus
        return requestedStatus
    }

    func fetchAssets() async throws -> [PhotoLibraryAsset] {
        fetchAssetsCallCount += 1
        if let fetchError {
            throw fetchError
        }
        return assets
    }

    func thumbnail(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> UIImage {
        UIImage()
    }

    func analysisImage(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> UIImage {
        UIImage()
    }

    func livePhoto(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> PHLivePhoto {
        throw PhotoLibraryError.livePhotoFailed("Fake service does not render Live Photos.")
    }

    func delete(_ asset: PhotoLibraryAsset) async throws {
        try await delete([asset])
    }

    func delete(_ assetsToDelete: [PhotoLibraryAsset]) async throws {
        if let deleteError {
            throw deleteError
        }
        let assetIDs = Set(assetsToDelete.map(\.id))
        assets.removeAll { assetIDs.contains($0.id) }
    }
}
