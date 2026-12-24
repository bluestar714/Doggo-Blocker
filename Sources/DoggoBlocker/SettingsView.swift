import SwiftUI
import AppKit

struct SettingsView: View {
    static let windowID = "settings"

    @ObservedObject private var manager = DoggoManager.shared
    @ObservedObject private var store = BreedStore.shared
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var folderError: String?

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 8)]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Doggo Blocker 設定")
                .font(.headline)
                .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 8) {
                Text("妨害頻度: \(Int(manager.frequency))%（約\(Int(DoggoManager.interval(forFrequency: manager.frequency)))秒ごと）")
                    .font(.subheadline)
                Slider(value: $manager.frequency, in: DoggoManager.frequencyRange)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("犬の種類")
                    .font(.subheadline)
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(store.breeds) { breedButton($0) }
                    }
                }
                HStack {
                    Button("犬種フォルダを開く", action: openUserFolder)
                    Button("再読み込み") { store.reload() }
                }
                .controlSize(.small)
                ForEach(store.errors + [folderError].compactMap { $0 }, id: \.self) { message in
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Button("閉じる") { dismissWindow(id: Self.windowID) }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
        }
        .padding()
        .frame(width: 460, height: 520)
    }

    private func breedButton(_ breed: Breed) -> some View {
        let isSelected = manager.selectedBreed?.id == breed.id
        return Button {
            manager.breedID = breed.id
        } label: {
            VStack(spacing: 4) {
                BreedImageView(breed: breed, height: 52)
                Text(breed.name)
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(6)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.accentColor.opacity(0.25) : Color.gray.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func openUserFolder() {
        do {
            try FileManager.default.createDirectory(
                at: BreedStore.userDirectory, withIntermediateDirectories: true)
            folderError = nil
            NSWorkspace.shared.open(BreedStore.userDirectory)
        } catch {
            folderError = "犬種フォルダを作成できません: \(error.localizedDescription)"
        }
    }
}
