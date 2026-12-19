import Combine
import Foundation
import Security
import StoreKit

struct PurchaseDisk {
    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.hgsldswk.pinktone",
         kSecAttrAccount as String: "entitlement-v1"]
    }

    func load(clock: () -> Date = Date.init) throws -> Entitlement {
        var read = query
        read[kSecMatchLimit as String] = kSecMatchLimitOne
        read[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(read as CFDictionary, &result)
        if status == errSecItemNotFound {
            let now = clock()
            let value = Entitlement(firstOpen: now, proStartedAt: Launch.isFreePeriod ? nil : now)
            try save(value)
            return value
        }
        guard status == errSecSuccess, let data = result as? Data else { throw ToneError.storage }
        return try JSONDecoder().decode(Entitlement.self, from: data)
    }

    func save(_ value: Entitlement) throws {
        let data = try JSONEncoder().encode(value)
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var item = query
            item[kSecValueData as String] = data
            item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw ToneError.storage }
        } else if status != errSecSuccess {
            throw ToneError.storage
        }
    }
}

private extension StoreKit.Transaction {
    var isLegacyTrial: Bool {
        let prefix = String(Launch.proID.dropLast(3))
        return productType == .nonConsumable && productID.hasPrefix(prefix)
            && productID.dropFirst(prefix.count).lowercased().contains("trial")
    }
}

@MainActor
final class Purchases: ObservableObject {
    @Published private(set) var product: Product?
    @Published private(set) var busy = false
    @Published private(set) var notice: String?
    @Published private(set) var problem: String?
    private var listener: Task<Void, Never>?
    @Published private(set) var loading = false
    private var started = false

    func start(accept: @escaping (StoreKit.Transaction) throws -> Void) async {
        guard !Launch.isTesting, !Launch.hostedTests, !Launch.isFreePeriod, !started else { return }
        started = true
        listener = Task { [weak self] in
            for await update in StoreKit.Transaction.updates {
                guard let self else { return }
                guard case let .verified(transaction) = update, transaction.productID == Launch.proID else { continue }
                do {
                    try accept(transaction)
                    await transaction.finish()
                } catch { self.problem = L.t("error.storage") }
            }
        }
        do {
            if case let .verified(transaction)? = await StoreKit.Transaction.latest(for: Launch.proID) {
                try accept(transaction)
            }
        } catch { problem = L.t("error.storage") }
    }

    func loadProduct() async {
        guard !Launch.isTesting, !Launch.isFreePeriod, product == nil, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            product = try await Product.products(for: [Launch.proID]).first
            problem = product == nil ? L.t("error.store") : nil
        } catch { problem = L.t("error.store") }
    }

    func buy(accept: (StoreKit.Transaction) throws -> Void) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        problem = nil
        notice = nil
        if product == nil { await loadProduct() }
        guard let product else { problem = L.t("error.store"); return }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                try accept(transaction)
                await transaction.finish()
                notice = L.t("purchase.active")
            case .success(.unverified): throw ToneError.store
            case .pending: notice = L.t("purchase.pending")
            case .userCancelled: break
            @unknown default: throw ToneError.store
            }
        } catch { problem = (error as? ToneError ?? .store).localizedDescription }
    }

    func restore(accept: (StoreKit.Transaction) throws -> Void,
                 restoreLegacy: (Date) throws -> Bool) async {
        guard !busy else { return }
        busy = true
        problem = nil
        notice = nil
        defer { busy = false }
        do {
            try await AppStore.sync()
            if case let .verified(transaction)? = await StoreKit.Transaction.latest(for: Launch.proID) {
                try accept(transaction)
                if transaction.revocationDate == nil {
                    notice = L.t("purchase.restored")
                    return
                }
            }
            var legacyDate: Date?
            var sawLegacy = false
            for await result in StoreKit.Transaction.all {
                guard case let .verified(transaction) = result, transaction.isLegacyTrial else { continue }
                sawLegacy = true
                guard transaction.revocationDate == nil else { continue }
                let date = transaction.originalPurchaseDate
                legacyDate = min(legacyDate ?? date, date)
            }
            if let legacyDate, try restoreLegacy(legacyDate) {
                notice = L.t("purchase.restored")
            } else if sawLegacy {
                notice = L.t("purchase.noActiveAccess")
            } else {
                throw ToneError.noPurchase
            }
        } catch { problem = (error as? ToneError ?? .store).localizedDescription }
    }
}
