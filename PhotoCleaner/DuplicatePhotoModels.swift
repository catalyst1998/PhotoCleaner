import Foundation

struct DuplicatePhotoGroup: Identifiable, Equatable {
    let id: String
    var assets: [PhotoLibraryAsset]
    var keepAssetID: String?
    var selectedDeleteAssetIDs: Set<String>

    init(assets: [PhotoLibraryAsset]) {
        let orderedAssets = assets.sorted { lhs, rhs in
            switch (lhs.creationDate, rhs.creationDate) {
            case let (lhsDate?, rhsDate?):
                return lhsDate > rhsDate
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            case (nil, nil):
                return lhs.id < rhs.id
            }
        }

        self.assets = orderedAssets
        self.id = orderedAssets.map(\.id).joined(separator: "|")
        self.keepAssetID = orderedAssets.first?.id
        self.selectedDeleteAssetIDs = Set(orderedAssets.dropFirst().map(\.id))
    }

    var deleteCandidates: [PhotoLibraryAsset] {
        assets.filter { selectedDeleteAssetIDs.contains($0.id) }
    }

    mutating func selectKeepAsset(_ assetID: String) {
        guard assets.contains(where: { $0.id == assetID }) else { return }

        keepAssetID = assetID
        selectedDeleteAssetIDs = Set(assets.map(\.id))
        selectedDeleteAssetIDs.remove(assetID)
    }

    mutating func setDeleteSelection(_ isSelected: Bool, for assetID: String) {
        guard assets.contains(where: { $0.id == assetID }) else { return }

        if isSelected {
            selectedDeleteAssetIDs.insert(assetID)
            if keepAssetID == assetID {
                keepAssetID = nil
            }
        } else {
            selectedDeleteAssetIDs.remove(assetID)
        }
    }

    mutating func clearKeepSelection() {
        if let keepAssetID {
            selectedDeleteAssetIDs.insert(keepAssetID)
        }
        keepAssetID = nil
    }

    mutating func selectAllForDeletion() {
        keepAssetID = nil
        selectedDeleteAssetIDs = Set(assets.map(\.id))
    }

    mutating func clearDeleteSelection() {
        keepAssetID = nil
        selectedDeleteAssetIDs = []
    }

    mutating func removeAssets(withIDs removedIDs: Set<String>) {
        assets.removeAll { removedIDs.contains($0.id) }
        selectedDeleteAssetIDs.subtract(removedIDs)

        if let currentKeepAssetID = keepAssetID,
           !assets.contains(where: { $0.id == currentKeepAssetID }) {
            keepAssetID = assets.first?.id
        }

        selectedDeleteAssetIDs = selectedDeleteAssetIDs.intersection(Set(assets.map(\.id)))
        if let currentKeepAssetID = keepAssetID {
            selectedDeleteAssetIDs.remove(currentKeepAssetID)
        }
    }
}
