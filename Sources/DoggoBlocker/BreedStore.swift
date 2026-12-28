import Foundation

/// 同梱フォルダとユーザーフォルダから犬種を読み込む。
@MainActor
final class BreedStore: ObservableObject {
    static let shared = BreedStore()

    @Published private(set) var breeds: [Breed] = []
    /// 読み込めなかった犬種の説明。設定画面に表示する。
    @Published private(set) var errors: [String] = []

    static let userDirectory = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("DoggoBlocker/Breeds", isDirectory: true)

    /// .app では Contents/Resources/Breeds、`swift build` の実行ファイルでは SwiftPM のバンドルを使う。
    static var bundledDirectory: URL {
        if let url = Bundle.main.resourceURL?.appendingPathComponent("Breeds", isDirectory: true),
           FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        #if SWIFT_PACKAGE
        return Bundle.module.bundleURL.resolvingBreedsDirectory()
        #else
        // Xcode のビルドには Bundle.module がない。必ず .app に同梱されるので通常ここには来ない
        return Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/Breeds", isDirectory: true)
        #endif
    }

    init() {
        reload()
    }

    func breed(id: String) -> Breed? {
        breeds.first { $0.id == id }
    }

    func reload() {
        let result = Self.load(from: [Self.bundledDirectory, Self.userDirectory])
        breeds = result.breeds
        errors = result.errors
    }

    /// 先頭を同梱フォルダ、以降を利用者のフォルダとして読む。
    /// 後のフォルダほど優先され、同じ id の犬種を上書きする。
    nonisolated static func load(from directories: [URL]) -> (breeds: [Breed], errors: [String]) {
        let fileManager = FileManager.default
        var found: [String: Breed] = [:]
        var errors: [String] = []

        for (index, root) in directories.enumerated() {
            let folders = (try? fileManager.contentsOfDirectory(
                at: root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
            for folder in folders.sorted(by: { $0.path < $1.path }) {
                let manifestURL = folder.appendingPathComponent("breed.json")
                guard fileManager.fileExists(atPath: manifestURL.path) else { continue }
                let id = folder.lastPathComponent
                do {
                    let manifest = try JSONDecoder().decode(
                        Breed.Manifest.self, from: Data(contentsOf: manifestURL))
                    let missing = Set((manifest.images ?? [:]).values.flatMap(\.files)).sorted().filter {
                        !fileManager.fileExists(atPath: folder.appendingPathComponent($0).path)
                    }
                    guard missing.isEmpty else {
                        errors.append("\(id): 画像がありません（\(missing.joined(separator: ", "))）")
                        continue
                    }
                    found[id] = Breed(id: id, directory: folder, manifest: manifest, isCustom: index > 0)
                } catch {
                    errors.append("\(id): breed.json を読み込めません")
                }
            }
        }
        return (found.values.sorted { ($0.order, $0.id) < ($1.order, $1.id) }, errors)
    }
}

#if SWIFT_PACKAGE
private extension URL {
    /// SwiftPM のバンドルは構成により直下か Contents/Resources にリソースを置く
    func resolvingBreedsDirectory() -> URL {
        let nested = appendingPathComponent("Contents/Resources/Breeds", isDirectory: true)
        return FileManager.default.fileExists(atPath: nested.path)
            ? nested : appendingPathComponent("Breeds", isDirectory: true)
    }
}
#endif
