import Foundation

enum PhotoLibraryAuthorizationStatus: Equatable {
    case notDetermined
    case authorized
    case limited
    case denied
    case restricted
    case unknown

    var canLoadAssets: Bool {
        switch self {
        case .authorized, .limited:
            return true
        case .notDetermined, .denied, .restricted, .unknown:
            return false
        }
    }
}

struct PhotoLibraryAsset: Identifiable, Equatable {
    let id: String
    let creationDate: Date?
    let pixelWidth: Int
    let pixelHeight: Int
    let isLivePhoto: Bool

    var pixelDescription: String {
        "\(pixelWidth)x\(pixelHeight)"
    }
}

enum PhotoLibraryError: LocalizedError, Equatable {
    case notAuthorized(PhotoLibraryAuthorizationStatus)
    case assetNotFound
    case fetchFailed(String)
    case thumbnailFailed(String)
    case livePhotoFailed(String)
    case deletionCancelled
    case deletionFailed(String)
    case changeObservationFailed(String)
    case unknown(String)

    var errorDescription: String? {
        switch self {
        case .notAuthorized(let status):
            return "Photo library access is \(status.displayName.lowercased())."
        case .assetNotFound:
            return "The photo is no longer available."
        case .fetchFailed(let message):
            return "Could not load photos. \(message)"
        case .thumbnailFailed(let message):
            return "Could not load a thumbnail. \(message)"
        case .livePhotoFailed(let message):
            return "Could not load the Live Photo. \(message)"
        case .deletionCancelled:
            return "Deletion was cancelled."
        case .deletionFailed(let message):
            return "Could not delete the photo. \(message)"
        case .changeObservationFailed(let message):
            return "Could not refresh photo changes. \(message)"
        case .unknown(let message):
            return message
        }
    }
}

extension PhotoLibraryAuthorizationStatus {
    var displayName: String {
        switch self {
        case .notDetermined:
            return "Not Determined"
        case .authorized:
            return "Authorized"
        case .limited:
            return "Limited"
        case .denied:
            return "Denied"
        case .restricted:
            return "Restricted"
        case .unknown:
            return "Unknown"
        }
    }
}
