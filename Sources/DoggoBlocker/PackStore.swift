import StoreKit

/// 買い切りの「なかまパック」の購入状態。判定は StoreKit の署名済みの取引だけを使う。
@MainActor
final class PackStore: ObservableObject {
    static let shared = PackStore()

    nonisolated static let productID = "com.ichiro.doggoblocker.dogpack"

    @Published private(set) var isUnlocked = false
    @Published private(set) var product: Product?
    @Published private(set) var isBusy = false
    /// 設定画面に出すお知らせ
    @Published private(set) var message: String?

    private var updatesTask: Task<Void, Never>?

    /// 起動時に呼ぶ。購入済みかを調べ、以後の購入・返金・承認を待ち受ける。
    func start() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            await self?.refresh()
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await self?.refresh()
            }
        }
    }

    func loadProduct() async {
        guard product == nil else { return }
        product = try? await Product.products(for: [Self.productID]).first
        message = product == nil ? "App Store から商品情報を取得できません" : nil
    }

    func purchase() async {
        guard let product else { return }
        await run {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                await self.refresh()
            case .success(.unverified):
                self.message = "購入を確認できませんでした"
            case .pending:
                self.message = "承認を待っています"
            case .userCancelled:
                break
            @unknown default:
                break
            }
        }
    }

    func restore() async {
        await run {
            try await AppStore.sync()
            await self.refresh()
            if !self.isUnlocked { self.message = "購入の記録が見つかりません" }
        }
    }

    private func run(_ operation: () async throws -> Void) async {
        guard !isBusy else { return }
        isBusy = true
        message = nil
        defer { isBusy = false }
        do {
            try await operation()
        } catch StoreKitError.userCancelled {
            // 利用者が自分でやめたので何も出さない
        } catch {
            message = "App Store に接続できません: \(error.localizedDescription)"
        }
    }

    private func refresh() async {
        var unlocked = false
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let transaction) = entitlement,
               transaction.productID == Self.productID, transaction.revocationDate == nil {
                unlocked = true
            }
        }
        isUnlocked = unlocked
    }
}
