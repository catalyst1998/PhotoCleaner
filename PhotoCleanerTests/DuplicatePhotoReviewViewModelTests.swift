import UIKit
import PhotosUI
import XCTest
@testable import PhotoCleaner

final class DuplicatePhotoReviewViewModelTests: XCTestCase {
    @MainActor
    func testScanFindsDuplicateGroups() async {
        let assets = [
            makeReviewAsset(id: "a"),
            makeReviewAsset(id: "b"),
            makeReviewAsset(id: "c", pixelWidth: 500, pixelHeight: 500)
        ]
        let service = FakeDuplicatePhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = DuplicatePhotoReviewViewModel(
            service: service,
            detector: DuplicatePhotoDetector(nearDuplicateThreshold: 0)
        )

        viewModel.scan()
        await Task.yield()
        await Task.yield()

        XCTAssertEqual(viewModel.state, .ready)
        XCTAssertEqual(viewModel.groups.count, 1)
        XCTAssertEqual(viewModel.selectedDeleteCount, 1)
    }

    @MainActor
    func testScanWithLimitedEmptyLibraryShowsEmptyState() async {
        let service = FakeDuplicatePhotoLibraryService(status: .limited, assets: [])
        let viewModel = DuplicatePhotoReviewViewModel(service: service)

        viewModel.scan()
        await Task.yield()

        XCTAssertEqual(viewModel.authorizationStatus, .limited)
        XCTAssertEqual(viewModel.state, .empty(.limited))
    }

    @MainActor
    func testPermissionStatesDoNotFetchAssets() async {
        let service = FakeDuplicatePhotoLibraryService(status: .denied)
        let viewModel = DuplicatePhotoReviewViewModel(service: service)

        viewModel.scan()
        await Task.yield()

        XCTAssertEqual(viewModel.state, .denied)
        XCTAssertEqual(service.fetchAssetsCallCount, 0)
    }

    @MainActor
    func testDeleteSelectedAssetsRemovesDeletedCandidatesAfterSuccess() async {
        let assets = [
            makeReviewAsset(id: "a"),
            makeReviewAsset(id: "b")
        ]
        let service = FakeDuplicatePhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = DuplicatePhotoReviewViewModel(
            service: service,
            detector: DuplicatePhotoDetector(nearDuplicateThreshold: 0)
        )

        viewModel.scan()
        await Task.yield()
        await Task.yield()
        let result = await viewModel.deleteSelectedAssetsAndWait()

        XCTAssertEqual(result, .deleted)
        XCTAssertEqual(viewModel.state, .noDuplicates)
        XCTAssertEqual(service.deletedAssetIDs, ["b"])
    }

    @MainActor
    func testDeletionCancellationKeepsGroupsVisible() async {
        let assets = [
            makeReviewAsset(id: "a"),
            makeReviewAsset(id: "b")
        ]
        let service = FakeDuplicatePhotoLibraryService(
            status: .authorized,
            assets: assets,
            deleteError: .deletionCancelled
        )
        let viewModel = DuplicatePhotoReviewViewModel(
            service: service,
            detector: DuplicatePhotoDetector(nearDuplicateThreshold: 0)
        )

        viewModel.scan()
        await Task.yield()
        await Task.yield()
        let result = await viewModel.deleteSelectedAssetsAndWait()

        XCTAssertEqual(result, .cancelled)
        XCTAssertEqual(viewModel.state, .ready)
        XCTAssertEqual(viewModel.groups.count, 1)
        XCTAssertEqual(viewModel.selectedDeleteCount, 1)
    }

    @MainActor
    func testNoDeleteCandidatesDoesNotRequestDeletion() async {
        let assets = [
            makeReviewAsset(id: "a"),
            makeReviewAsset(id: "b")
        ]
        let service = FakeDuplicatePhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = DuplicatePhotoReviewViewModel(
            service: service,
            detector: DuplicatePhotoDetector(nearDuplicateThreshold: 0)
        )

        viewModel.scan()
        await Task.yield()
        await Task.yield()
        let group = try! XCTUnwrap(viewModel.groups.first)
        viewModel.setDeleteSelection(false, for: "b", in: group.id)

        let result = await viewModel.deleteSelectedAssetsAndWait()

        XCTAssertEqual(result, .nothingSelected)
        XCTAssertTrue(service.deletedAssetIDs.isEmpty)
    }

    @MainActor
    func testCanSelectAllAndNoneForOneDuplicateGroup() async {
        let assets = [
            makeReviewAsset(id: "a"),
            makeReviewAsset(id: "b"),
            makeReviewAsset(id: "c")
        ]
        let service = FakeDuplicatePhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = DuplicatePhotoReviewViewModel(
            service: service,
            detector: DuplicatePhotoDetector(nearDuplicateThreshold: 0)
        )

        viewModel.scan()
        await Task.yield()
        await Task.yield()
        let group = try! XCTUnwrap(viewModel.groups.first)

        viewModel.selectAllForDeletion(in: group.id)
        XCTAssertEqual(viewModel.selectedDeleteCount, 3)

        viewModel.clearDeleteSelection(in: group.id)
        XCTAssertEqual(viewModel.selectedDeleteCount, 0)
        XCTAssertNil(viewModel.groups.first?.keepAssetID)
    }

    @MainActor
    func testCanSelectAllAndNoneAcrossDuplicateGroups() async {
        let assets = [
            makeReviewAsset(id: "a"),
            makeReviewAsset(id: "b"),
            makeReviewAsset(id: "c", pixelWidth: 500, pixelHeight: 500),
            makeReviewAsset(id: "d", pixelWidth: 500, pixelHeight: 500)
        ]
        let service = FakeDuplicatePhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = DuplicatePhotoReviewViewModel(
            service: service,
            detector: DuplicatePhotoDetector(nearDuplicateThreshold: 0)
        )

        viewModel.scan()
        await Task.yield()
        await Task.yield()

        viewModel.selectAllForDeletion()
        XCTAssertEqual(viewModel.selectedDeleteCount, 4)
        XCTAssertTrue(viewModel.groups.allSatisfy { $0.keepAssetID == nil })

        viewModel.clearDeleteSelection()
        XCTAssertEqual(viewModel.selectedDeleteCount, 0)
        XCTAssertTrue(viewModel.groups.allSatisfy { $0.keepAssetID == nil })
    }


    @MainActor
    func testCanDeleteAllAssetsInOneDuplicateGroup() async {
        let assets = [
            makeReviewAsset(id: "a"),
            makeReviewAsset(id: "b"),
            makeReviewAsset(id: "c")
        ]
        let service = FakeDuplicatePhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = DuplicatePhotoReviewViewModel(
            service: service,
            detector: DuplicatePhotoDetector(nearDuplicateThreshold: 0)
        )

        viewModel.scan()
        await Task.yield()
        await Task.yield()
        let group = try! XCTUnwrap(viewModel.groups.first)
        viewModel.clearKeepSelection(in: group.id)

        let result = await viewModel.deleteSelectedAssetsAndWait(in: group.id)

        XCTAssertEqual(result, .deleted)
        XCTAssertEqual(service.deletedAssetIDs, ["a", "b", "c"])
        XCTAssertEqual(service.deleteCallCount, 1)
        XCTAssertEqual(viewModel.state, .noDuplicates)
    }

    @MainActor
    func testGroupDeleteOnlyDeletesSelectedAssetsInThatGroup() async {
        let assets = [
            makeReviewAsset(id: "a"),
            makeReviewAsset(id: "b"),
            makeReviewAsset(id: "c", pixelWidth: 500, pixelHeight: 500),
            makeReviewAsset(id: "d", pixelWidth: 500, pixelHeight: 500)
        ]
        let service = FakeDuplicatePhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = DuplicatePhotoReviewViewModel(
            service: service,
            detector: DuplicatePhotoDetector(nearDuplicateThreshold: 0)
        )

        viewModel.scan()
        await Task.yield()
        await Task.yield()
        let group = try! XCTUnwrap(viewModel.groups.first { Set($0.assets.map(\.id)) == ["a", "b"] })

        let result = await viewModel.deleteSelectedAssetsAndWait(in: group.id)

        XCTAssertEqual(result, .deleted)
        XCTAssertEqual(service.deletedAssetIDs, ["b"])
        XCTAssertEqual(service.deleteCallCount, 1)
        XCTAssertEqual(viewModel.groups.count, 1)
    }

    @MainActor
    func testInternalDeletionLibraryChangeDoesNotStaleCurrentList() async {
        let assets = [
            makeReviewAsset(id: "a"),
            makeReviewAsset(id: "b"),
            makeReviewAsset(id: "c", pixelWidth: 500, pixelHeight: 500),
            makeReviewAsset(id: "d", pixelWidth: 500, pixelHeight: 500)
        ]
        let stream = AsyncStream<Void>.makeStream()
        let service = FakeDuplicatePhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = DuplicatePhotoReviewViewModel(
            service: service,
            detector: DuplicatePhotoDetector(nearDuplicateThreshold: 0),
            changeStream: stream.stream
        )

        viewModel.start()
        viewModel.scan()
        await Task.yield()
        await Task.yield()
        let group = try! XCTUnwrap(viewModel.groups.first { Set($0.assets.map(\.id)) == ["a", "b"] })

        let result = await viewModel.deleteSelectedAssetsAndWait(in: group.id)
        stream.continuation.yield(())
        stream.continuation.yield(())
        stream.continuation.yield(())
        await Task.yield()
        await Task.yield()

        XCTAssertEqual(result, .deleted)
        XCTAssertEqual(viewModel.state, .ready)
        XCTAssertEqual(viewModel.groups.count, 1)
    }

    @MainActor
    func testExternalLibraryChangeMarksDuplicateResultsStale() async {
        let assets = [
            makeReviewAsset(id: "a"),
            makeReviewAsset(id: "b")
        ]
        let stream = AsyncStream<Void>.makeStream()
        let service = FakeDuplicatePhotoLibraryService(status: .authorized, assets: assets)
        let viewModel = DuplicatePhotoReviewViewModel(
            service: service,
            detector: DuplicatePhotoDetector(nearDuplicateThreshold: 0),
            changeStream: stream.stream
        )

        viewModel.start()
        viewModel.scan()
        await Task.yield()
        await Task.yield()
        stream.continuation.yield(())
        await Task.yield()

        XCTAssertEqual(viewModel.state, .stale)
    }
}

private func makeReviewAsset(
    id: String,
    pixelWidth: Int = 300,
    pixelHeight: Int = 200
) -> PhotoLibraryAsset {
    PhotoLibraryAsset(
        id: id,
        creationDate: nil,
        pixelWidth: pixelWidth,
        pixelHeight: pixelHeight,
        isLivePhoto: false
    )
}

private final class FakeDuplicatePhotoLibraryService: PhotoLibraryServicing {
    var status: PhotoLibraryAuthorizationStatus
    let requestedStatus: PhotoLibraryAuthorizationStatus
    var assets: [PhotoLibraryAsset]
    let deleteError: PhotoLibraryError?
    private(set) var fetchAssetsCallCount = 0
    private(set) var deleteCallCount = 0
    private(set) var deletedAssetIDs: [String] = []

    init(
        status: PhotoLibraryAuthorizationStatus,
        requestedStatus: PhotoLibraryAuthorizationStatus? = nil,
        assets: [PhotoLibraryAsset] = [],
        deleteError: PhotoLibraryError? = nil
    ) {
        self.status = status
        self.requestedStatus = requestedStatus ?? status
        self.assets = assets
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
        return assets
    }

    func thumbnail(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> UIImage {
        makeReviewImage(for: asset)
    }

    func analysisImage(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> UIImage {
        makeReviewImage(for: asset)
    }

    func livePhoto(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> PHLivePhoto {
        throw PhotoLibraryError.livePhotoFailed("Fake service does not render Live Photos.")
    }

    func delete(_ asset: PhotoLibraryAsset) async throws {
        try await delete([asset])
    }

    func delete(_ assetsToDelete: [PhotoLibraryAsset]) async throws {
        deleteCallCount += 1
        if let deleteError {
            throw deleteError
        }
        let assetIDs = Set(assetsToDelete.map(\.id))
        deletedAssetIDs.append(contentsOf: assetsToDelete.map(\.id))
        assets.removeAll { assetIDs.contains($0.id) }
    }

    private func makeReviewImage(for asset: PhotoLibraryAsset) -> UIImage {
        let color: UIColor = asset.pixelWidth == 500 ? .blue : .red
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 16))
        return renderer.image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
        }
    }
}
