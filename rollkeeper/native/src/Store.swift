// StoreKit 2 purchases and the App Tracking Transparency question for Rollkeeper.
// Commands: start <product id>, buy, restore, tracking. Answers are JSON events, see src/autoload/purchases.gd.
import Foundation
import StoreKit
import AppTrackingTransparency

private func emit(_ event: String, _ values: [String: Any] = [:]) {
    var payload = values
    payload["event"] = event
    if let data = try? JSONSerialization.data(withJSONObject: payload), let text = String(data: data, encoding: .utf8) {
        rk_emit(text)
    }
}

@MainActor
private final class ProStore {
    static let shared = ProStore()
    private var productID = ""
    private var product: Product?
    private var updates: Task<Void, Never>?

    func start(_ id: String) async {
        productID = id
        if updates == nil {
            // Purchases approved later (Ask to Buy), made on another device, or refunded.
            updates = Task {
                for await result in Transaction.updates {
                    if case .verified(let transaction) = result { await transaction.finish() }
                    await self.report()
                }
            }
        }
        await report()
        await loadProduct()
    }

    private func loadProduct() async {
        product = try? await Product.products(for: [productID]).first
        if let product { emit("product", ["price": product.displayPrice]) }
    }

    private func owned() async -> Bool {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.productID == productID, transaction.revocationDate == nil {
                return true
            }
        }
        return false
    }

    private func report() async {
        emit("ownership", ["owned": await owned()])
    }

    func buy() async {
        if product == nil { await loadProduct() }
        guard let product else { return emit("purchase", ["result": "unavailable"]) }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                await report()
                emit("purchase", ["result": "success"])
            case .success(.unverified): emit("purchase", ["result": "failed"])
            case .pending: emit("purchase", ["result": "pending"])
            case .userCancelled: emit("purchase", ["result": "cancelled"])
            @unknown default: emit("purchase", ["result": "failed"])
            }
        } catch {
            emit("purchase", ["result": "failed"])
        }
    }

    func restore() async {
        do {
            try await AppStore.sync()
            let found = await owned()
            emit("ownership", ["owned": found])
            emit("restore", ["result": found ? "success" : "nothing"])
        } catch StoreKitError.userCancelled {
            emit("restore", ["result": "cancelled"])
        } catch {
            emit("restore", ["result": "failed"])
        }
    }
}

private func requestTracking() {
    // Does nothing but answer when the person has already chosen.
    ATTrackingManager.requestTrackingAuthorization { status in
        emit("tracking", ["authorized": status == .authorized])
    }
}

@_cdecl("rk_command")
public func rkCommand(_ name: UnsafePointer<CChar>, _ argument: UnsafePointer<CChar>) {
    let command = String(cString: name), value = String(cString: argument)
    Task { @MainActor in
        switch command {
        case "start": await ProStore.shared.start(value)
        case "buy": await ProStore.shared.buy()
        case "restore": await ProStore.shared.restore()
        case "tracking": requestTracking()
        default: break
        }
    }
}
