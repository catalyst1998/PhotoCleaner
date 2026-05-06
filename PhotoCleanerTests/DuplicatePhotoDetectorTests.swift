import UIKit
import XCTest
@testable import PhotoCleaner

final class DuplicatePhotoDetectorTests: XCTestCase {
    func testDetectsExactDuplicateFingerprintsInsideMetadataBucket() async {
        let date = Date()
        let assets = [
            makeDuplicateAsset(id: "a", creationDate: date),
            makeDuplicateAsset(id: "b", pixelWidth: 306, pixelHeight: 206, creationDate: date.addingTimeInterval(60)),
            makeDuplicateAsset(id: "c", pixelWidth: 500, pixelHeight: 500, creationDate: date)
        ]
        let detector = DuplicatePhotoDetector(nearDuplicateThreshold: 0)

        let groups = await detector.detect(in: assets) { asset in
            asset.id == "c" ? makeSolidImage(.blue) : makeSolidImage(.red)
        }

        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(Set(groups[0].assets.map(\.id)), ["a", "b"])
    }

    func testDoesNotGroupPhotosTakenFarApart() async {
        let date = Date()
        let assets = [
            makeDuplicateAsset(id: "a", creationDate: date),
            makeDuplicateAsset(id: "b", creationDate: date.addingTimeInterval(60 * 60))
        ]
        let detector = DuplicatePhotoDetector(nearDuplicateThreshold: 0)

        let groups = await detector.detect(in: assets) { _ in
            makeSolidImage(.red)
        }

        XCTAssertTrue(groups.isEmpty)
    }

    func testDoesNotGroupPhotosWithDistantPixelSizes() async {
        let assets = [
            makeDuplicateAsset(id: "a"),
            makeDuplicateAsset(id: "b", pixelWidth: 330, pixelHeight: 200)
        ]
        let detector = DuplicatePhotoDetector(nearDuplicateThreshold: 0)

        let groups = await detector.detect(in: assets) { _ in
            makeSolidImage(.red)
        }

        XCTAssertTrue(groups.isEmpty)
    }

    func testDoesNotGroupDifferentFingerprints() async {
        let assets = [
            makeDuplicateAsset(id: "a"),
            makeDuplicateAsset(id: "b")
        ]
        let detector = DuplicatePhotoDetector(nearDuplicateThreshold: 0)

        let groups = await detector.detect(in: assets) { asset in
            asset.id == "a" ? makeHalfImage(left: .black, right: .white) : makeHalfImage(left: .white, right: .black)
        }

        XCTAssertTrue(groups.isEmpty)
    }

    func testDuplicatePhotoGroupSelectionKeepsOneAssetOutOfDeleteCandidates() {
        var group = DuplicatePhotoGroup(assets: [
            makeDuplicateAsset(id: "a"),
            makeDuplicateAsset(id: "b"),
            makeDuplicateAsset(id: "c")
        ])

        group.selectKeepAsset("b")
        group.setDeleteSelection(false, for: "c")

        XCTAssertEqual(group.keepAssetID, "b")
        XCTAssertEqual(group.selectedDeleteAssetIDs, ["a"])
    }

    func testDuplicatePhotoGroupCanSelectEveryAssetForDeletion() {
        var group = DuplicatePhotoGroup(assets: [
            makeDuplicateAsset(id: "a"),
            makeDuplicateAsset(id: "b"),
            makeDuplicateAsset(id: "c")
        ])

        group.clearKeepSelection()

        XCTAssertNil(group.keepAssetID)
        XCTAssertEqual(group.selectedDeleteAssetIDs, ["a", "b", "c"])
    }

    func testDuplicatePhotoGroupCanClearDeletionSelection() {
        var group = DuplicatePhotoGroup(assets: [
            makeDuplicateAsset(id: "a"),
            makeDuplicateAsset(id: "b"),
            makeDuplicateAsset(id: "c")
        ])

        group.selectAllForDeletion()
        group.clearDeleteSelection()

        XCTAssertNil(group.keepAssetID)
        XCTAssertTrue(group.selectedDeleteAssetIDs.isEmpty)
    }
}

private func makeDuplicateAsset(
    id: String,
    pixelWidth: Int = 300,
    pixelHeight: Int = 200,
    creationDate: Date? = nil
) -> PhotoLibraryAsset {
    PhotoLibraryAsset(
        id: id,
        creationDate: creationDate,
        pixelWidth: pixelWidth,
        pixelHeight: pixelHeight,
        isLivePhoto: false
    )
}

private func makeSolidImage(_ color: UIColor) -> UIImage {
    let renderer = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 16))
    return renderer.image { context in
        color.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
    }
}

private func makeHalfImage(left: UIColor, right: UIColor) -> UIImage {
    let renderer = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 16))
    return renderer.image { context in
        left.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 8, height: 16))
        right.setFill()
        context.fill(CGRect(x: 8, y: 0, width: 8, height: 16))
    }
}
