import Combine
import Foundation
import SwiftUI

@MainActor
final class DuplicatePhotoReviewViewModel: ObservableObject {
    enum ViewState: Equatable {
        case checking
        case needsPermission
        case scanning
        case ready
        case empty(PhotoLibraryAuthorizationStatus)
        case noDuplicates
        case denied
        case restricted
        case deleting
        case stale
        case error(String)
    }

    enum DeletionResult: Equatable {
        case deleted
        case cancelled
        case failed
        case nothingSelected
    }

    @Published private(set) var state: ViewState = .checking
    @Published private(set) var authorizationStatus: PhotoLibraryAuthorizationStatus = .notDetermined
    @Published private(set) var groups: [DuplicatePhotoGroup] = []
    @Published private(set) var accessibleAssetCount = 0
    @Published var notice: String?

    private let service: PhotoLibraryServicing
    private let detector: DuplicatePhotoDetector
    private let changeStream: AsyncStream<Void>?
    private var changeTask: Task<Void, Never>?
    private var scanTask: Task<Void, Never>?
    private var pendingInternalDeletionChangeCount = 0
    private var ignoreLibraryChangesUntil: Date?

    convenience init() {
        self.init(service: PhotoLibraryService(), detector: DuplicatePhotoDetector())
    }

    convenience init(service: PhotoLibraryServicing) {
        self.init(service: service, detector: DuplicatePhotoDetector())
    }

    init(
        service: PhotoLibraryServicing,
        detector: DuplicatePhotoDetector,
        changeStream: AsyncStream<Void>? = nil
    ) {
        self.service = service
        self.detector = detector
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
        scanTask?.cancel()
    }

    func start() {
        refreshAuthorization()
        observeLibraryChanges()
    }

    func requestAccess() {
        Task {
            authorizationStatus = await service.requestAuthorization()
            scan()
        }
    }

    func scan() {
        scanTask?.cancel()
        notice = nil
        authorizationStatus = service.authorizationStatus()

        switch authorizationStatus {
        case .notDetermined:
            resetResults()
            state = .needsPermission
        case .denied:
            resetResults()
            state = .denied
        case .restricted:
            resetResults()
            state = .restricted
        case .authorized, .limited:
            state = .scanning
            scanTask = Task { [weak self] in
                await self?.loadDuplicateGroups()
            }
        case .unknown:
            resetResults()
            state = .error("Photo library access is unavailable.")
        }
    }

    func refreshAuthorization() {
        authorizationStatus = service.authorizationStatus()
        switch authorizationStatus {
        case .notDetermined:
            resetResults()
            state = .needsPermission
        case .denied:
            resetResults()
            state = .denied
        case .restricted:
            resetResults()
            state = .restricted
        case .authorized, .limited:
            if groups.isEmpty, accessibleAssetCount == 0 {
                state = .checking
            }
        case .unknown:
            resetResults()
            state = .error("Photo library access is unavailable.")
        }
    }

    func selectKeepAsset(_ assetID: String, in groupID: String) {
        guard let index = groups.firstIndex(where: { $0.id == groupID }) else { return }
        groups[index].selectKeepAsset(assetID)
    }

    func clearKeepSelection(in groupID: String) {
        guard let index = groups.firstIndex(where: { $0.id == groupID }) else { return }
        groups[index].clearKeepSelection()
    }

    func setDeleteSelection(_ isSelected: Bool, for assetID: String, in groupID: String) {
        guard let index = groups.firstIndex(where: { $0.id == groupID }) else { return }
        groups[index].setDeleteSelection(isSelected, for: assetID)
    }

    func selectAllForDeletion(in groupID: String) {
        guard let index = groups.firstIndex(where: { $0.id == groupID }) else { return }
        groups[index].selectAllForDeletion()
    }

    func clearDeleteSelection(in groupID: String) {
        guard let index = groups.firstIndex(where: { $0.id == groupID }) else { return }
        groups[index].clearDeleteSelection()
    }

    func selectAllForDeletion() {
        for index in groups.indices {
            groups[index].selectAllForDeletion()
        }
    }

    func clearDeleteSelection() {
        for index in groups.indices {
            groups[index].clearDeleteSelection()
        }
    }

    func deleteSelectedAssets() {
        Task {
            _ = await deleteSelectedAssetsAndWait()
        }
    }

    func deleteSelectedAssetsAndWait() async -> DeletionResult {
        await deleteAssetsAndWait(selectedDeleteAssets)
    }

    func deleteSelectedAssets(in groupID: String) {
        Task {
            _ = await deleteSelectedAssetsAndWait(in: groupID)
        }
    }

    func deleteSelectedAssetsAndWait(in groupID: String) async -> DeletionResult {
        guard let group = groups.first(where: { $0.id == groupID }) else {
            notice = "This duplicate group is no longer available."
            return .failed
        }

        return await deleteAssetsAndWait(group.deleteCandidates)
    }

    private func deleteAssetsAndWait(_ assetsToDelete: [PhotoLibraryAsset]) async -> DeletionResult {
        guard !assetsToDelete.isEmpty else {
            notice = "Select duplicate photos to delete."
            return .nothingSelected
        }

        state = .deleting
        notice = nil

        do {
            try await service.delete(assetsToDelete)
            pendingInternalDeletionChangeCount += 1
            ignoreLibraryChangesUntil = Date().addingTimeInterval(3)
            removeDeletedAssets(Set(assetsToDelete.map(\.id)))
            notice = assetsToDelete.count == 1 ? "Photo deleted." : "\(assetsToDelete.count) photos deleted."
            return .deleted
        } catch PhotoLibraryError.deletionCancelled {
            state = groups.isEmpty ? .noDuplicates : .ready
            notice = PhotoLibraryError.deletionCancelled.localizedDescription
            return .cancelled
        } catch let error as PhotoLibraryError {
            state = groups.isEmpty ? .noDuplicates : .ready
            notice = error.localizedDescription
            return .failed
        } catch {
            state = groups.isEmpty ? .noDuplicates : .ready
            notice = PhotoLibraryError.deletionFailed(error.localizedDescription).localizedDescription
            return .failed
        }
    }

    var selectedDeleteAssets: [PhotoLibraryAsset] {
        groups.flatMap(\.deleteCandidates)
    }

    var selectedDeleteCount: Int {
        selectedDeleteAssets.count
    }

    private func loadDuplicateGroups() async {
        do {
            let assets = try await service.fetchAssets()
            accessibleAssetCount = assets.count

            guard !assets.isEmpty else {
                groups = []
                state = .empty(authorizationStatus)
                return
            }

            let targetSize = CGSize(width: 96, height: 96)
            let detectedGroups = await detector.detect(in: assets) { [service] asset in
                try await service.analysisImage(for: asset, targetSize: targetSize)
            }

            guard !Task.isCancelled else { return }
            groups = detectedGroups
            state = groups.isEmpty ? .noDuplicates : .ready
        } catch let error as PhotoLibraryError {
            resetResults()
            state = .error(error.localizedDescription)
        } catch {
            resetResults()
            state = .error(PhotoLibraryError.fetchFailed(error.localizedDescription).localizedDescription)
        }
    }

    private func removeDeletedAssets(_ deletedIDs: Set<String>) {
        groups = groups.compactMap { group in
            var group = group
            group.removeAssets(withIDs: deletedIDs)
            return group.assets.count > 1 ? group : nil
        }
        accessibleAssetCount = max(0, accessibleAssetCount - deletedIDs.count)
        state = groups.isEmpty ? .noDuplicates : .ready
    }

    private func resetResults() {
        groups = []
        accessibleAssetCount = 0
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

        if let ignoreLibraryChangesUntil, Date() < ignoreLibraryChangesUntil {
            return
        }

        if pendingInternalDeletionChangeCount > 0 {
            pendingInternalDeletionChangeCount -= 1
            return
        }

        if authorizationStatus.canLoadAssets, !groups.isEmpty {
            state = .stale
            notice = "Photo library changed. Scan again before deleting duplicates."
        } else {
            scan()
        }
    }
}
