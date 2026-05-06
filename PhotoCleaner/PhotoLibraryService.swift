import Photos
import PhotosUI
import SwiftUI

@MainActor
protocol PhotoLibraryServicing {
    func authorizationStatus() -> PhotoLibraryAuthorizationStatus
    func requestAuthorization() async -> PhotoLibraryAuthorizationStatus
    func fetchAssets() async throws -> [PhotoLibraryAsset]
    func thumbnail(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> UIImage
    func analysisImage(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> UIImage
    func livePhoto(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> PHLivePhoto
    func delete(_ asset: PhotoLibraryAsset) async throws
    func delete(_ assets: [PhotoLibraryAsset]) async throws
}

final class PhotoLibraryService: NSObject, PhotoLibraryServicing {
    private let imageManager: PHCachingImageManager
    private let photoLibrary: PHPhotoLibrary
    private var changeContinuation: AsyncStream<Void>.Continuation?

    override init() {
        self.imageManager = PHCachingImageManager()
        self.photoLibrary = .shared()
        super.init()
        photoLibrary.register(self)
    }

    deinit {
        changeContinuation?.finish()
    }

    func authorizationStatus() -> PhotoLibraryAuthorizationStatus {
        PhotoLibraryAuthorizationStatus(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    func requestAuthorization() async -> PhotoLibraryAuthorizationStatus {
        await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                continuation.resume(returning: PhotoLibraryAuthorizationStatus(status))
            }
        }
    }

    func fetchAssets() async throws -> [PhotoLibraryAsset] {
        let status = authorizationStatus()
        guard status.canLoadAssets else {
            throw PhotoLibraryError.notAuthorized(status)
        }

        let options = PHFetchOptions()
        options.sortDescriptors = [
            NSSortDescriptor(key: "creationDate", ascending: false)
        ]
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)

        let fetchResult = PHAsset.fetchAssets(with: .image, options: options)
        var assets: [PhotoLibraryAsset] = []
        assets.reserveCapacity(fetchResult.count)

        fetchResult.enumerateObjects { asset, _, _ in
            assets.append(PhotoLibraryAsset(asset))
        }

        return assets
    }

    func thumbnail(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> UIImage {
        guard authorizationStatus().canLoadAssets else {
            throw PhotoLibraryError.notAuthorized(authorizationStatus())
        }

        let phAsset = try resolveAsset(with: asset.id)
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true

        return try await withCheckedThrowingContinuation { continuation in
            var didResume = false
            imageManager.requestImage(
                for: phAsset,
                targetSize: targetSize,
                contentMode: .aspectFill,
                options: options
            ) { image, info in
                guard !didResume else { return }

                if let cancelled = info?[PHImageCancelledKey] as? Bool, cancelled {
                    didResume = true
                    continuation.resume(throwing: PhotoLibraryError.thumbnailFailed("The request was cancelled."))
                    return
                }

                if let error = info?[PHImageErrorKey] as? Error {
                    didResume = true
                    continuation.resume(throwing: PhotoLibraryError.thumbnailFailed(error.localizedDescription))
                    return
                }

                let isDegraded = info?[PHImageResultIsDegradedKey] as? Bool ?? false
                if let image, !isDegraded {
                    didResume = true
                    continuation.resume(returning: image)
                }
            }
        }
    }

    func analysisImage(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> UIImage {
        try await thumbnail(for: asset, targetSize: targetSize)
    }

    func livePhoto(for asset: PhotoLibraryAsset, targetSize: CGSize) async throws -> PHLivePhoto {
        guard asset.isLivePhoto else {
            throw PhotoLibraryError.livePhotoFailed("The asset is not a Live Photo.")
        }

        guard authorizationStatus().canLoadAssets else {
            throw PhotoLibraryError.notAuthorized(authorizationStatus())
        }

        let phAsset = try resolveAsset(with: asset.id)
        let options = PHLivePhotoRequestOptions()
        options.deliveryMode = .opportunistic
        options.isNetworkAccessAllowed = true

        return try await withCheckedThrowingContinuation { continuation in
            var didResume = false
            imageManager.requestLivePhoto(
                for: phAsset,
                targetSize: targetSize,
                contentMode: .aspectFit,
                options: options
            ) { livePhoto, info in
                guard !didResume else { return }

                if let cancelled = info?[PHImageCancelledKey] as? Bool, cancelled {
                    didResume = true
                    continuation.resume(throwing: PhotoLibraryError.livePhotoFailed("The request was cancelled."))
                    return
                }

                if let error = info?[PHImageErrorKey] as? Error {
                    didResume = true
                    continuation.resume(throwing: PhotoLibraryError.livePhotoFailed(error.localizedDescription))
                    return
                }

                let isDegraded = info?[PHImageResultIsDegradedKey] as? Bool ?? false
                if let livePhoto, !isDegraded {
                    didResume = true
                    continuation.resume(returning: livePhoto)
                }
            }
        }
    }

    func delete(_ asset: PhotoLibraryAsset) async throws {
        try await delete([asset])
    }

    func delete(_ assets: [PhotoLibraryAsset]) async throws {
        guard !assets.isEmpty else { return }

        guard authorizationStatus().canLoadAssets else {
            throw PhotoLibraryError.notAuthorized(authorizationStatus())
        }

        let phAssets = try assets.map { try resolveAsset(with: $0.id) }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(phAssets as NSArray)
            } completionHandler: { success, error in
                if success {
                    continuation.resume()
                } else if let error {
                    let nsError = error as NSError
                    if nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError {
                        continuation.resume(throwing: PhotoLibraryError.deletionCancelled)
                    } else {
                        continuation.resume(throwing: PhotoLibraryError.deletionFailed(error.localizedDescription))
                    }
                } else {
                    continuation.resume(throwing: PhotoLibraryError.deletionCancelled)
                }
            }
        }
    }

    func libraryChanges() -> AsyncStream<Void> {
        AsyncStream { continuation in
            self.changeContinuation = continuation
        }
    }

    private func resolveAsset(with identifier: String) throws -> PHAsset {
        let result = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil)
        guard let asset = result.firstObject else {
            throw PhotoLibraryError.assetNotFound
        }
        return asset
    }
}

extension PhotoLibraryService: PHPhotoLibraryChangeObserver {
    func photoLibraryDidChange(_ changeInstance: PHChange) {
        changeContinuation?.yield(())
    }
}

extension PhotoLibraryAuthorizationStatus {
    init(_ status: PHAuthorizationStatus) {
        switch status {
        case .notDetermined:
            self = .notDetermined
        case .restricted:
            self = .restricted
        case .denied:
            self = .denied
        case .authorized:
            self = .authorized
        case .limited:
            self = .limited
        @unknown default:
            self = .unknown
        }
    }
}

private extension PhotoLibraryAsset {
    init(_ asset: PHAsset) {
        self.init(
            id: asset.localIdentifier,
            creationDate: asset.creationDate,
            pixelWidth: asset.pixelWidth,
            pixelHeight: asset.pixelHeight,
            isLivePhoto: asset.mediaSubtypes.contains(.photoLive)
        )
    }
}
