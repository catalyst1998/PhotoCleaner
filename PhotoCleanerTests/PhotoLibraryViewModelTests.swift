import UIKit
import PhotosUI
import XCTest
@testable import PhotoCleaner

final class PhotoLibraryViewModelTests: XCTestCase {
    func testAuthorizationStatusAllowsOnlyAuthorizedAndLimitedToLoadAssets() {
        XCTAssertTrue(PhotoLibraryAuthorizationStatus.authorized.canLoadAssets)
        XCTAssertTrue(PhotoLibraryAuthorizationStatus.limited.canLoadAssets)
        XCTAssertFalse(PhotoLibraryAuthorizationStatus.notDetermined.canLoadAssets)
        XCTAssertFalse(PhotoLibraryAuthorizationStatus.denied.canLoadAssets)
        XCTAssertFalse(PhotoLibraryAuthorizationStatus.restricted.canLoadAssets)
        XCTAssertFalse(PhotoLibraryAuthorizationStatus.unknown.canLoadAssets)
    }

    @MainActor
    func testStartWithNotDeterminedShowsPermissionState() async {
        let service = FakePhotoLibraryService(status: .notDetermined)
        let viewModel = PhotoLibraryViewModel(service: service)

        viewModel.start()
        await Task.yield()

        XCTAssertEqual(viewModel.state, .needsPermission)
        XCTAssertTrue(viewModel.assets.isEmpty)
    }

    @MainActor
    func testRequestAccessGrantLoadsAssets() async {
        let asset = makeAsset()
        let service = FakePhotoLibraryService(status: .notDetermined, requestedStatus: .authorized, assets: [asset])
        let viewModel = PhotoLibraryViewModel(service: service)

        viewModel.requestAccess()
        await Task.yield()
        await Task.yield()

        XCTAssertEqual(viewModel.authorizationStatus, .authorized)
        XCTAssertEqual(viewModel.assets, [asset])
        XCTAssertEqual(viewModel.state, .loaded(.authorized))
    }

    @MainActor
    func testRequestAccessDenialDoesNotLoadAssets() async {
        let service = FakePhotoLibraryService(status: .notDetermined, requestedStatus: .denied)
        let viewModel = PhotoLibraryViewModel(service: service)

        viewModel.requestAccess()
        await Task.yield()
        await Task.yield()

        XCTAssertEqual(viewModel.authorizationStatus, .denied)
        XCTAssertEqual(viewModel.state, .denied)
        XCTAssertTrue(service.fetchAssetsCallCount == 0)
    }

    @MainActor
    func testLimitedAccessCanLoadOnlyAccessibleAssets() async {
        let asset = makeAsset(id: "limited-asset", pixelWidth: 100, pixelHeight: 100)
        let service = FakePhotoLibraryService(status: .limited, assets: [asset])
        let viewModel = PhotoLibraryViewModel(service: service)

        viewModel.start()
        await Task.yield()

        XCTAssertEqual(viewModel.authorizationStatus, .limited)
        XCTAssertEqual(viewModel.assets, [asset])
        XCTAssertEqual(viewModel.state, .loaded(.limited))
    }

    @MainActor
    func testEmptyFetchShowsEmptyState() async {
        let service = FakePhotoLibraryService(status: .authorized, assets: [])
        let viewModel = PhotoLibraryViewModel(service: service)

        viewModel.start()
        await Task.yield()

        XCTAssertEqual(viewModel.state, .empty(.authorized))
    }

    @MainActor
    func testFetchFailureShowsRecoverableError() async {
        let service = FakePhotoLibraryService(status: .authorized, fetchError: .fetchFailed("No library."))
        let viewModel = PhotoLibraryViewModel(service: service)

        viewModel.start()
        await Task.yield()

        if case .error(let message) = viewModel.state {
            XCTAssertTrue(message.contains("No library."))
        } else {
            XCTFail("Expected error state.")
        }
    }

    @MainActor
    func testDeletionSuccessRemovesAsset() async {
        let asset = makeAsset()
        let service = FakePhotoLibraryService(status: .authorized, assets: [asset])
        let viewModel = PhotoLibraryViewModel(service: service)

        viewModel.start()
        await Task.yield()
        viewModel.delete(asset)
        await Task.yield()

        XCTAssertTrue(viewModel.assets.isEmpty)
        XCTAssertEqual(viewModel.state, .empty(.authorized))
    }

    @MainActor
    func testDeletionCancellationKeepsAssetVisible() async {
        let asset = makeAsset()
        let service = FakePhotoLibraryService(status: .authorized, assets: [asset], deleteError: .deletionCancelled)
        let viewModel = PhotoLibraryViewModel(service: service)

        viewModel.start()
        await Task.yield()
        viewModel.delete(asset)
        await Task.yield()

        XCTAssertEqual(viewModel.assets, [asset])
        XCTAssertEqual(viewModel.state, .loaded(.authorized))
    }

    @MainActor
    func testDeletionFailureKeepsAssetVisible() async {
        let asset = makeAsset()
        let service = FakePhotoLibraryService(status: .authorized, assets: [asset], deleteError: .deletionFailed("Denied."))
        let viewModel = PhotoLibraryViewModel(service: service)

        viewModel.start()
        await Task.yield()
        viewModel.delete(asset)
        await Task.yield()

        XCTAssertEqual(viewModel.assets, [asset])
        XCTAssertEqual(viewModel.state, .loaded(.authorized))
        XCTAssertNotNil(viewModel.notice)
    }
}

private func makeAsset(
    id: String = "asset-1",
    pixelWidth: Int = 300,
    pixelHeight: Int = 200,
    isLivePhoto: Bool = false
) -> PhotoLibraryAsset {
    PhotoLibraryAsset(
        id: id,
        creationDate: nil,
        pixelWidth: pixelWidth,
        pixelHeight: pixelHeight,
        isLivePhoto: isLivePhoto
    )
}

private final class FakePhotoLibraryService: PhotoLibraryServicing {
    var status: PhotoLibraryAuthorizationStatus
    let requestedStatus: PhotoLibraryAuthorizationStatus
    let assets: [PhotoLibraryAsset]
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
        throw PhotoLibraryError.thumbnailFailed("Fake service does not render thumbnails.")
    }

    func analysisImage(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> UIImage {
        throw PhotoLibraryError.thumbnailFailed("Fake service does not render analysis images.")
    }

    func livePhoto(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> PHLivePhoto {
        throw PhotoLibraryError.livePhotoFailed("Fake service does not render Live Photos.")
    }

    func delete(_ asset: PhotoLibraryAsset) async throws {
        try await delete([asset])
    }

    func delete(_ assets: [PhotoLibraryAsset]) async throws {
        if let deleteError {
            throw deleteError
        }
    }
}
