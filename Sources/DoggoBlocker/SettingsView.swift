import SwiftUI
import AppKit

struct SettingsView: View {
    static let windowID = "settings"

    private static let privacyPolicyURL = URL(
        string: "https://github.com/bluestar714/Doggo-Blocker/blob/main/PRIVACY.md")!

    @ObservedObject private var manager = DoggoManager.shared
    @ObservedObject private var store = BreedStore.shared
    @ObservedObject private var packStore = PackStore.shared
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var folderError: String?

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 8)]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Doggo Blocker 設定")
                .font(.headline)
                .frame(maxWidth: .infinity)

            timingSection

            sizeSection

            packSection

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
                    Spacer()
                    Link("プライバシーポリシー", destination: Self.privacyPolicyURL)
                        .font(.caption)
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
        .frame(width: 460, height: 780)
    }

    private var timingSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("タイミング")
                Spacer()
                Text(manager.statusText)
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)

            Picker("タイミング", selection: $manager.timing.mode) {
                ForEach(TimingMode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Group {
                switch manager.timing.mode {
                case .mischief:
                    let seconds = Int(TimingSettings.mischiefInterval(forFrequency: manager.timing.frequency))
                    Text("妨害頻度: \(Int(manager.timing.frequency))%（約\(seconds)秒ごと）")
                    Slider(value: $manager.timing.frequency, in: TimingSettings.frequencyRange)
                case .interval:
                    Stepper(
                        "\(manager.timing.intervalMinutes)分ごと",
                        value: $manager.timing.intervalMinutes, in: TimingSettings.intervalRange)
                case .pomodoro:
                    HStack(spacing: 24) {
                        Stepper(
                            "作業 \(manager.timing.workMinutes)分",
                            value: $manager.timing.workMinutes, in: TimingSettings.workRange, step: 5)
                        Stepper(
                            "休憩 \(manager.timing.breakMinutes)分",
                            value: $manager.timing.breakMinutes, in: TimingSettings.breakRange)
                    }
                    Text("休憩中も作業を続けていると、犬が邪魔をしに来ます")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 20, alignment: .leading)

            Toggle("離席中は犬を出さない", isOn: $manager.timing.skipWhenAway)
            Toggle("会議中・動画再生中は延期する", isOn: $manager.timing.deferWhenBusy)
        }
    }

    private var sizeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("犬のサイズ: \(Int(manager.dogSize))%")
                .font(.subheadline)
            HStack {
                // step を渡すと目盛りが並ぶので、10% 単位への丸めは自分で行う
                Slider(
                    value: Binding(
                        get: { manager.dogSize },
                        set: { manager.dogSize = ($0 / 10).rounded() * 10 }),
                    in: DoggoObstruction.sizeRange
                ) { Text("犬のサイズ") }
                    .labelsHidden()
                Button("試す") { manager.preview() }
                    .controlSize(.small)
            }
        }
    }

    private var packSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(packStore.isUnlocked ? "いっしょに来る犬の数" : "なかまパック")
                .font(.subheadline)
            if packStore.isUnlocked {
                Picker("いっしょに来る犬の数", selection: $manager.packSize) {
                    ForEach(DoggoManager.packRange, id: \.self) { Text("\($0)匹").tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            } else {
                HStack {
                    Text("すべての犬種を選べて、最大3匹いっしょに現れます（買い切り）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let product = packStore.product {
                        Button("\(product.displayPrice)で購入") { Task { await packStore.purchase() } }
                    }
                    Button("購入を復元") { Task { await packStore.restore() } }
                }
                .controlSize(.small)
                .disabled(packStore.isBusy)
                .task { await packStore.loadProduct() }
                if let message = packStore.message {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func breedButton(_ breed: Breed) -> some View {
        let isSelected = manager.selectedBreed?.id == breed.id
        let isLocked = !manager.canUse(breed)
        return Button {
            manager.breedID = breed.id
        } label: {
            VStack(spacing: 4) {
                BreedImageView(breed: breed, height: 52)
                    .opacity(isLocked ? 0.4 : 1)
                Text(breed.name)
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(6)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.accentColor.opacity(0.25) : Color.gray.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(alignment: .topTrailing) {
                if isLocked {
                    Image(systemName: "lock.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(6)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .help(isLocked ? "なかまパックで選べるようになります" : "")
        .accessibilityHint(isLocked ? "なかまパックで選べるようになります" : "")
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
