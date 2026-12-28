import XCTest
@testable import DoggoBlocker

final class PackTests: XCTestCase {
    private let screen = CGSize(width: 1440, height: 900)
    private let breeds = ["a", "b", "c", "d"].map {
        Breed(id: $0, directory: URL(fileURLWithPath: "/"), manifest: .init(name: $0))
    }

    func testPackRequiresPurchase() {
        XCTAssertEqual(DoggoManager.effectivePackSize(3, isUnlocked: false), 1)
        XCTAssertEqual(DoggoManager.effectivePackSize(3, isUnlocked: true), 3)
    }

    func testFreeBreeds() throws {
        let bundled = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/DoggoBlocker/Resources/Breeds")
        let breeds = BreedStore.load(from: [bundled]).breeds
        XCTAssertEqual(Set(breeds.filter(\.isFree).map(\.id)), Breed.freeIDs)
        XCTAssertTrue(Breed.freeIDs.contains(DoggoManager.defaultBreedID))

        // 利用者のフォルダから読んだ犬種は、購入しなくても選べる
        let custom = BreedStore.load(from: [URL(fileURLWithPath: "/nonexistent"), bundled]).breeds
        XCTAssertFalse(custom.isEmpty)
        XCTAssertTrue(custom.allSatisfy(\.isFree))
    }

    func testPackHasLeaderAndDistinctCompanions() {
        for size in 1...3 {
            let ids = DoggoManager.pack(leader: breeds[0], others: breeds, size: size).map(\.id)
            XCTAssertEqual(ids.count, size)
            XCTAssertEqual(Set(ids).count, size)
            XCTAssertTrue(ids.contains("a"))
        }
        // 犬種が足りなければ、いるだけで出る
        XCTAssertEqual(DoggoManager.pack(leader: breeds[0], others: [breeds[0]], size: 3).count, 1)
    }

    func testDogsKeepApart() {
        for _ in 0..<50 {
            for behavior in DoggoBehavior.allCases {
                let dogs = (0..<3).map {
                    DoggoObstruction(behavior: behavior, breed: breeds[$0], screenSize: screen, slot: $0, count: 3)
                }
                let axis = dogs.map { behavior == .walkAcross ? $0.start.y : $0.start.x }
                XCTAssertEqual(axis, axis.sorted())
                for step in dogs[0].zoomPoints.indices {
                    let targets = dogs.map { "\($0.zoomPoints[step])" }
                    XCTAssertEqual(Set(targets).count, 3)
                }
            }
        }
    }

    /// Xcode で試す仮の商品とアプリの製品IDがずれていないこと
    func testStoreKitConfigurationMatchesProductID() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let config = try String(contentsOf: root.appendingPathComponent("AppStore/DoggoBlocker.storekit"), encoding: .utf8)
        XCTAssertTrue(config.contains("\"\(PackStore.productID)\""))
    }
}
