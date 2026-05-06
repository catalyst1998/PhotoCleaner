import Foundation

struct RandomPhotoBatchSelector {
    let limit: Int
    private let shuffle: ([PhotoLibraryAsset]) -> [PhotoLibraryAsset]

    init(
        limit: Int = 10,
        shuffle: @escaping ([PhotoLibraryAsset]) -> [PhotoLibraryAsset] = { $0.shuffled() }
    ) {
        self.limit = limit
        self.shuffle = shuffle
    }

    func select(from assets: [PhotoLibraryAsset]) -> [PhotoLibraryAsset] {
        Array(shuffle(assets).prefix(max(0, limit)))
    }

    func order(_ assets: [PhotoLibraryAsset]) -> [PhotoLibraryAsset] {
        shuffle(assets)
    }
}
