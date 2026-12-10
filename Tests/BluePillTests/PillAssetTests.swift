import XCTest
@testable import BluePill

final class PillAssetTests: XCTestCase {
    func testPillImageGenerationAcrossSizes() {
        for size in [18, 24, 32] as [CGFloat] {
            let activeImg = PillAsset.createPillImage(size: size, isActive: true)
            XCTAssertEqual(activeImg.size.width, size)
            XCTAssertEqual(activeImg.size.height, size)
            XCTAssertFalse(activeImg.isTemplate)
            XCTAssertNotNil(activeImg.tiffRepresentation)

            let inactiveImg = PillAsset.createPillImage(size: size, isActive: false)
            XCTAssertEqual(inactiveImg.size.width, size)
            XCTAssertEqual(inactiveImg.size.height, size)
            XCTAssertFalse(inactiveImg.isTemplate)
            XCTAssertNotNil(inactiveImg.tiffRepresentation)

            XCTAssertNotEqual(
                activeImg.tiffRepresentation,
                inactiveImg.tiffRepresentation,
                "Active and inactive pill images at size \(size) should produce distinct image data"
            )
        }
    }

    func testMenuBarIconActiveAndInactive() {
        let activeIcon = PillAsset.menuBarIcon(isActive: true)
        XCTAssertEqual(activeIcon.size.width, 18)
        XCTAssertEqual(activeIcon.size.height, 18)
        XCTAssertFalse(activeIcon.isTemplate)

        let inactiveIcon = PillAsset.menuBarIcon(isActive: false)
        XCTAssertEqual(inactiveIcon.size.width, 18)
        XCTAssertEqual(inactiveIcon.size.height, 18)
        XCTAssertFalse(inactiveIcon.isTemplate)

        let activeData = activeIcon.tiffRepresentation
        let inactiveData = inactiveIcon.tiffRepresentation
        XCTAssertNotNil(activeData)
        XCTAssertNotNil(inactiveData)
        XCTAssertNotEqual(
            activeData,
            inactiveData,
            "Active and inactive menu bar icons should produce distinct image data"
        )
    }
}
