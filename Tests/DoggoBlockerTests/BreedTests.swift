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
            XCTAssertTrue(Set((breed.manifest.fps ?? [:]).keys).isSubset(of: behaviors), breed.id)
            for file in images.values.flatMap(\.files) {
                XCTAssertNotNil(NSImage(contentsOf: breed.directory.appendingPathComponent(file)), "\(breed.id)/\(file)")
            }
        }
    }

    /// 用を足す絵が、アプリ側で描く小物やセリフとずれず、消える前に最初のコマへ戻らないこと
    @MainActor
    func testBundledToiletFramesMatchTiming() {
        let breeds = BreedStore.load(from: [BreedStore.bundledDirectory]).breeds.filter { $0.manifest.images != nil }
        XCTAssertFalse(breeds.isEmpty)
        for breed in breeds {
            XCTAssertNotNil(breed.manifest.images?[DoggoBehavior.eat.rawValue], breed.id)
            for (behavior, prefix) in [(DoggoBehavior.marking, "mark"), (.poop, "poop")] {
                let files = breed.imageURLs(for: behavior).map(\.lastPathComponent)
                let fps = breed.framesPerSecond(for: behavior)
                XCTAssertEqual(
                    Double(files.prefix { $0.hasPrefix(prefix) }.count), DoggoBehavior.toiletDuration * fps, breed.id)
                XCTAssertGreaterThan(Double(files.count), behavior.duration * fps, breed.id)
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
            name: "x", images: ["default": ["a.png"], "sitOnWork": ["b.png"]]))
        XCTAssertEqual(breed.imageURLs(for: .bark).map(\.lastPathComponent), ["a.png"])
        XCTAssertEqual(breed.imageURLs(for: .sitOnWork).map(\.lastPathComponent), ["b.png"])
    }

    func testImagesAcceptSingleFileOrFrames() throws {
        let json = #"{"name":"x","images":{"default":"a.png","walkAcross":["1.png","2.png"]},"fps":{"walkAcross":12}}"#
        let breed = Breed(id: "x", directory: root, manifest: try JSONDecoder().decode(
            Breed.Manifest.self, from: Data(json.utf8)))
        XCTAssertEqual(breed.imageURLs().map(\.lastPathComponent), ["a.png"])
        XCTAssertEqual(breed.imageURLs(for: .walkAcross).map(\.lastPathComponent), ["1.png", "2.png"])
        XCTAssertEqual(breed.framesPerSecond(for: .walkAcross), 12)
        XCTAssertEqual(breed.framesPerSecond(for: .bark), 8)
    }

    func testFrameIndexAdvancesAndLoops() {
        let fps = 16.0
        let indices = (0..<20).map {
            AnimatedBreedView.frameIndex(elapsed: Double($0) / fps, framesPerSecond: fps, count: 8)
        }
        XCTAssertEqual(indices, (0..<20).map { $0 % 8 })
    }
}
