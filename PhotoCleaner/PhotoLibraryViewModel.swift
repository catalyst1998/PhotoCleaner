import Combine
import Foundation
import Photos
import SwiftUI

@MainActor
final class PhotoLibraryViewModel: ObservableObject {
    enum ViewState: Equatable {
        case checking
        case needsPermission
        case loading(PhotoLibraryAuthorizationStatus)
        case loaded(PhotoLibraryAuthorizationStatus)
        case empty(PhotoLibraryAuthorizationStatus)
        case denied
        case restricted
        case error(String)
    }

    @Published private(set) var state: ViewState = .checking
    @Published private(set) var authorizationStatus: PhotoLibraryAuthorizationStatus = .notDetermined
    @Published private(set) var assets: [PhotoLibraryAsset] = []
    @Published var notice: String?

    private let service: PhotoLibraryServicing
    private let changeStream: AsyncStream<Void>?
    private var changeTask: Task<Void, Never>?

    convenience init() {
        self.init(service: PhotoLibraryService())
    }

    init(
        service: PhotoLibraryServicing,
        changeStream: AsyncStream<Void>? = nil
    ) {
        self.service = service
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
        refreshAuthorizationAndAssets()
        observeLibraryChanges()
    }

    func requestAccess() {
        Task {
            authorizationStatus = await service.requestAuthorization()
            await loadAssetsForCurrentStatus()
        }
    }

    func refreshAuthorizationAndAssets() {
        authorizationStatus = service.authorizationStatus()
        Task {
            await loadAssetsForCurrentStatus()
        }
    }

    func delete(_ asset: PhotoLibraryAsset) {
        Task {
            do {
                try await service.delete(asset)
                assets.removeAll { $0.id == asset.id }
                notice = "Photo deleted."
                state = assets.isEmpty ? .empty(authorizationStatus) : .loaded(authorizationStatus)
            } catch PhotoLibraryError.deletionCancelled {
                notice = PhotoLibraryError.deletionCancelled.localizedDescription
            } catch let error as PhotoLibraryError {
                notice = error.localizedDescription
            } catch {
                notice = PhotoLibraryError.deletionFailed(error.localizedDescription).localizedDescription
            }
        }
    }

    private func loadAssetsForCurrentStatus() async {
        notice = nil

        switch authorizationStatus {
        case .notDetermined:
            assets = []
            state = .needsPermission
        case .denied:
            assets = []
            state = .denied
        case .restricted:
            assets = []
            state = .restricted
        case .authorized, .limited:
            state = .loading(authorizationStatus)
            do {
                assets = try await service.fetchAssets()
                state = assets.isEmpty ? .empty(authorizationStatus) : .loaded(authorizationStatus)
            } catch let error as PhotoLibraryError {
                assets = []
                state = .error(error.localizedDescription)
            } catch {
                assets = []
                state = .error(PhotoLibraryError.fetchFailed(error.localizedDescription).localizedDescription)
            }
        case .unknown:
            assets = []
            state = .error("Photo library access is unavailable.")
        }
    }

    private func observeLibraryChanges() {
        guard changeTask == nil, let changeStream else { return }

        changeTask = Task { [weak self] in
            for await _ in changeStream {
                guard !Task.isCancelled else { return }
                await self?.handleLibraryChange()
            }
        }
    }

    private func handleLibraryChange() async {
        authorizationStatus = service.authorizationStatus()
        await loadAssetsForCurrentStatus()
    }
}
