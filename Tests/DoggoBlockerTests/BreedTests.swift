import AppKit
import XCTest
@testable import DoggoBlocker

final class BreedTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: root)
    }

    private func addBreed(_ path: String, json: String) throws {
        let folder = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(json.utf8).write(to: folder.appendingPathComponent("breed.json"))
    }

    /// 同梱の犬種を追加したときの設定ミスを検出する
    @MainActor
    func testBundledBreedsAreValid() throws {
        let directory = BreedStore.bundledDirectory
        let result = BreedStore.load(from: [directory])
        let folders = try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)

        XCTAssertEqual(result.errors, [])
        XCTAssertEqual(result.breeds.count, folders.count)
        XCTAssertTrue(result.breeds.contains { $0.id == DoggoManager.defaultBreedID })

        let behaviors = Set(DoggoBehavior.allCases.map(\.rawValue) + [Breed.defaultImageKey])
        for breed in result.breeds {
            let images = breed.manifest.images ?? [:]
            XCTAssertTrue(Set(images.keys).isSubset(of: behaviors), breed.id)
            XCTAssertFalse(images.isEmpty && breed.manifest.emoji == nil, breed.id)
            for file in images.values {
                XCTAssertNotNil(NSImage(contentsOf: breed.directory.appendingPathComponent(file)), "\(breed.id)/\(file)")
            }
        }
    }

    func testLaterDirectoryOverridesAndSorts() throws {
        try addBreed("a/x", json: #"{"name":"old","order":2}"#)
        try addBreed("a/y", json: #"{"name":"y","order":1}"#)
        try addBreed("b/x", json: #"{"name":"new","order":2}"#)
        let result = BreedStore.load(from: [root.appendingPathComponent("a"), root.appendingPathComponent("b")])
        XCTAssertEqual(result.breeds.map(\.name), ["y", "new"])
    }

    func testInvalidBreedsAreReportedWithoutBlockingOthers() throws {
        try addBreed("broken", json: "{")
        try addBreed("noimage", json: #"{"name":"n","images":{"default":"none.png"}}"#)
        try addBreed("ok", json: #"{"name":"ok"}"#)
        let result = BreedStore.load(from: [root])
        XCTAssertEqual(result.breeds.map(\.id), ["ok"])
        XCTAssertEqual(result.errors.count, 2)
    }

    func testImageFallsBackToDefault() {
        let breed = Breed(id: "x", directory: root, manifest: .init(
            name: "x", images: ["default": "a.png", "sitOnWork": "b.png"]))
        XCTAssertEqual(breed.imageURL(for: .bark)?.lastPathComponent, "a.png")
        XCTAssertEqual(breed.imageURL(for: .sitOnWork)?.lastPathComponent, "b.png")
    }

    func testIntervalAlwaysExceedsLongestObstruction() {
        let longest = DoggoBehavior.allCases.map(\.duration).max()!
        XCTAssertGreaterThan(DoggoManager.interval(forFrequency: 90), longest)
        XCTAssertGreaterThan(DoggoManager.interval(forFrequency: 55), DoggoManager.interval(forFrequency: 90))
    }
}
