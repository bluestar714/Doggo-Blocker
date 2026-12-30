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
    /// 犬種を選んでいる犬（0 が1匹目）
    @State private var editingSlot = 0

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
                HStack {
                    Text("犬の種類")
                        .font(.subheadline)
                    Spacer()
                    if slotCount > 1 {
                        Picker("種類を選ぶ犬", selection: Binding(get: { slot }, set: { editingSlot = $0 })) {
                            ForEach(0..<slotCount, id: \.self) { Text("\($0 + 1)匹目").tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .fixedSize()
                    }
                }
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 8) {
                        if slot > 0 { randomButton }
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
        let selectedID = slot == 0 ? manager.selectedBreed?.id : manager.companionIDs[slot - 1]
        let isLocked = !manager.canUse(breed)
        return cell(breed.name, isSelected: selectedID == breed.id, isLocked: isLocked) {
            if slot == 0 {
                manager.breedID = breed.id
            } else {
                manager.companionIDs[slot - 1] = breed.id
            }
        } image: {
            BreedImageView(breed: breed, height: 52)
                .opacity(isLocked ? 0.4 : 1)
        }
    }

    private var slotCount: Int {
        DoggoManager.effectivePackSize(manager.packSize, isUnlocked: packStore.isUnlocked)
    }

    /// 犬の数を減らしたら、残っている犬を選んでいることにする
    private var slot: Int { min(editingSlot, slotCount - 1) }

    private var randomButton: some View {
        cell("おまかせ", isSelected: manager.companionIDs[slot - 1] == nil, isLocked: false) {
            manager.companionIDs[slot - 1] = nil
        } image: {
            Image(systemName: "dice")
                .font(.system(size: 30))
                .foregroundStyle(.secondary)
                .frame(height: 52)
        }
        .help("毎回ランダムな犬種が来ます")
    }

    private func cell(
        _ name: String, isSelected: Bool, isLocked: Bool, action: @escaping () -> Void,
        @ViewBuilder image: () -> some View
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                image()
                Text(name)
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
