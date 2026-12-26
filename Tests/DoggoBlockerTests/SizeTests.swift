import XCTest
@testable import DoggoBlocker

final class SizeTests: XCTestCase {
    private let screen = CGSize(width: 1440, height: 900)
    private let breed = Breed(id: "test", directory: URL(fileURLWithPath: "/"), manifest: .init(name: "test"))

    private func doggo(_ behavior: DoggoBehavior, size: Double) -> DoggoObstruction {
        DoggoObstruction(behavior: behavior, breed: breed, screenSize: screen, size: size)
    }

    func testHeightFollowsSize() {
        XCTAssertEqual(doggo(.bark, size: 100).height, 130)
        XCTAssertEqual(doggo(.bark, size: 50).height, 65)
        XCTAssertEqual(doggo(.bark, size: 300).height, 390)
    }

    func testDogStaysInsideOrFullyOutsideScreen() {
        for size in [50.0, 100, 300] {
            for _ in 0..<50 {
                let walking = doggo(.walkAcross, size: size)
                let halfWidth = walking.height * 0.625
                XCTAssertTrue(walking.start.x + halfWidth <= 0 || walking.start.x - halfWidth >= screen.width)

                let sitting = doggo(.sitOnWork, size: size)
                XCTAssertGreaterThanOrEqual(sitting.start.x - halfWidth, 0)
                XCTAssertLessThanOrEqual(sitting.start.x + halfWidth, screen.width)
            }
        }
    }

    func testHugeCustomBreedOnSmallScreenDoesNotCrash() {
        let huge = Breed(id: "huge", directory: breed.directory, manifest: .init(name: "huge", scale: 4))
        let sitting = DoggoObstruction(
            behavior: .sitOnWork, breed: huge, screenSize: CGSize(width: 1024, height: 640), size: 300)
        XCTAssertEqual(sitting.start.x, 512)
    }
}
