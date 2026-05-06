import UIKit

struct DuplicatePhotoDetector {
    typealias ImageLoader = (PhotoLibraryAsset) async throws -> UIImage

    let fingerprintSize: Int
    let nearDuplicateThreshold: Int
    let pixelDimensionTolerance: Int
    let creationDateTolerance: TimeInterval

    init(
        fingerprintSize: Int = 8,
        nearDuplicateThreshold: Int = 5,
        pixelDimensionTolerance: Int = 12,
        creationDateTolerance: TimeInterval = 10 * 60
    ) {
        self.fingerprintSize = fingerprintSize
        self.nearDuplicateThreshold = nearDuplicateThreshold
        self.pixelDimensionTolerance = pixelDimensionTolerance
        self.creationDateTolerance = creationDateTolerance
    }

    func detect(
        in assets: [PhotoLibraryAsset],
        imageLoader: ImageLoader
    ) async -> [DuplicatePhotoGroup] {
        let candidateAssets = metadataCandidateAssets(from: assets)
        guard !candidateAssets.isEmpty else { return [] }

        var fingerprints: [(asset: PhotoLibraryAsset, fingerprint: ImageFingerprint)] = []

        for asset in candidateAssets {
            guard let image = try? await imageLoader(asset),
                  let fingerprint = ImageFingerprint(image: image, sideLength: fingerprintSize) else {
                continue
            }
            fingerprints.append((asset, fingerprint))
        }

        let groups = groupFingerprintedAssets(fingerprints)
        return groups.sorted { lhs, rhs in
            lhs.assets.count == rhs.assets.count
                ? lhs.id < rhs.id
                : lhs.assets.count > rhs.assets.count
        }
    }

    private func metadataCandidateAssets(from assets: [PhotoLibraryAsset]) -> [PhotoLibraryAsset] {
        var candidateIDs = Set<String>()

        for lhsIndex in assets.indices {
            for rhsIndex in assets.indices where rhsIndex > lhsIndex {
                let lhs = assets[lhsIndex]
                let rhs = assets[rhsIndex]

                if metadataMatches(lhs, rhs) {
                    candidateIDs.insert(lhs.id)
                    candidateIDs.insert(rhs.id)
                }
            }
        }

        return assets.filter { candidateIDs.contains($0.id) }
    }

    private func groupFingerprintedAssets(
        _ fingerprints: [(asset: PhotoLibraryAsset, fingerprint: ImageFingerprint)]
    ) -> [DuplicatePhotoGroup] {
        var consumedAssetIDs = Set<String>()
        var groups: [DuplicatePhotoGroup] = []

        for item in fingerprints {
            guard !consumedAssetIDs.contains(item.asset.id) else { continue }

            var groupAssets = [item.asset]
            consumedAssetIDs.insert(item.asset.id)

            for candidate in fingerprints where !consumedAssetIDs.contains(candidate.asset.id) {
                guard metadataMatches(item.asset, candidate.asset) else { continue }

                let distance = item.fingerprint.distance(to: candidate.fingerprint)
                if distance <= nearDuplicateThreshold {
                    groupAssets.append(candidate.asset)
                    consumedAssetIDs.insert(candidate.asset.id)
                }
            }

            if groupAssets.count > 1 {
                groups.append(DuplicatePhotoGroup(assets: groupAssets))
            }
        }

        return groups
    }

    private func metadataMatches(_ lhs: PhotoLibraryAsset, _ rhs: PhotoLibraryAsset) -> Bool {
        guard lhs.isLivePhoto == rhs.isLivePhoto else { return false }

        let widthDelta = abs(lhs.pixelWidth - rhs.pixelWidth)
        let heightDelta = abs(lhs.pixelHeight - rhs.pixelHeight)
        guard widthDelta <= pixelDimensionTolerance,
              heightDelta <= pixelDimensionTolerance else {
            return false
        }

        if let lhsDate = lhs.creationDate, let rhsDate = rhs.creationDate {
            return abs(lhsDate.timeIntervalSince(rhsDate)) <= creationDateTolerance
        }

        return true
    }
}

struct ImageFingerprint: Equatable {
    let bits: [Bool]

    init?(image: UIImage, sideLength: Int) {
        guard sideLength > 1,
              let cgImage = image.normalizedCGImage(),
              let context = CGContext(
                data: nil,
                width: sideLength,
                height: sideLength,
                bitsPerComponent: 8,
                bytesPerRow: sideLength,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
              ) else {
            return nil
        }

        context.interpolationQuality = .low
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: sideLength, height: sideLength))

        guard let data = context.data else { return nil }

        let count = sideLength * sideLength
        let buffer = data.bindMemory(to: UInt8.self, capacity: count)
        let pixels = (0..<count).map { Int(buffer[$0]) }
        let average = pixels.reduce(0, +) / max(1, pixels.count)
        self.bits = pixels.map { $0 >= average }
    }

    func distance(to other: ImageFingerprint) -> Int {
        zip(bits, other.bits).reduce(0) { distance, pair in
            distance + (pair.0 == pair.1 ? 0 : 1)
        } + abs(bits.count - other.bits.count)
    }
}

private extension UIImage {
    func normalizedCGImage() -> CGImage? {
        if imageOrientation == .up, let cgImage {
            return cgImage
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }.cgImage
    }
}
