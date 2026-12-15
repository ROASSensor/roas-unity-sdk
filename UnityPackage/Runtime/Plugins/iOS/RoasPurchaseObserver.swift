// ROASSensor Unity SDK — automatic purchase reporting on iOS (`observePurchases`).
//
// The Unity twin of sdk-ios's PurchaseObserver.swift in the main roas-sensor-service repo, and it
// must keep the same rules, so a Unity-iOS build and a native one report purchases identically:
//
//  * Only a transaction StoreKit itself verified is reported (anything else would only ask the
//    server to confirm a forgery).
//  * Only purchases made at or after observation began on this install. StoreKit lists a person's
//    whole history on a reinstalled app, and an old sale reported against a fresh install's
//    visitor id would credit a campaign that never earned it.
//  * Never a refunded or revoked transaction (refunds arrive from the store's own notifications).
//  * One report per transaction id, across the listener and every sweep.
//  * Never `finish()` a transaction: finishing belongs to whoever sells the product (Unity IAP,
//    RevenueCat, the app), and an observer that finished it would hide the purchase from them.
//
// StoreKit 2 (`Transaction.updates`, `Transaction.all`) is a Swift-only API, which is why this
// lives in Swift and not in RoasNative.mm. It lists every transaction on the account whichever
// API made it, so Unity IAP's StoreKit 1 purchases and RevenueCat's are seen too.
//
// What leaves the device is only the transaction id: C# hands it to Roas.VerifyPurchase, and the
// server asks Apple for its own signed copy and books the amount Apple reports.
//
// iOS 15+. Below that `_roas_startPurchaseObserver` does nothing and VerifyPurchase stays the
// explicit route.
import Foundation
#if canImport(StoreKit)
import StoreKit
#endif
#if canImport(UIKit)
import UIKit
#endif

/// The C callback C# registers: called with one transaction id (a UTF-8 C string), on any thread.
public typealias RoasPurchaseCallback = @convention(c) (UnsafePointer<CChar>?) -> Void

private enum RoasPurchaseStore {
    // Separate keys from the native SDK's, so an app that somehow carries both never shares state.
    static let sinceKey = "com.roassensor.unity.purchase_observe_since"
    static let reportedKey = "com.roassensor.unity.reported_purchases"
    /// How many reported ids are remembered. A renewal is a new transaction id, so this only has
    /// to outlast the sweeps that could see the same one twice.
    static let maxReported = 200
    static let lock = NSLock()

    static var since: TimeInterval {
        get { UserDefaults.standard.double(forKey: sinceKey) }
        set { UserDefaults.standard.set(newValue, forKey: sinceKey) }
    }

    /// Check-and-add under one lock: the listener and a foreground sweep that both see one
    /// transaction cannot both report it.
    static func claim(_ id: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        var ids = UserDefaults.standard.stringArray(forKey: reportedKey) ?? []
        if ids.contains(id) { return false }
        ids.append(id)
        while ids.count > maxReported { ids.removeFirst() }
        UserDefaults.standard.set(ids, forKey: reportedKey)
        return true
    }

    static func isEligible(purchasedAt: Date, revokedAt: Date?) -> Bool {
        let start = since
        guard start > 0, revokedAt == nil else { return false }
        return purchasedAt.timeIntervalSince1970 >= start
    }
}

#if canImport(StoreKit)
@available(iOS 15.0, *)
private enum RoasPurchaseObserver {
    private static let lock = NSLock()
    private static var started = false
    private static var callback: RoasPurchaseCallback?

    static func start(_ report: @escaping RoasPurchaseCallback) {
        lock.lock()
        if started { lock.unlock(); return }
        started = true
        callback = report
        lock.unlock()

        // Fixed once, on the first start on this install; later launches keep it.
        if RoasPurchaseStore.since == 0 {
            RoasPurchaseStore.since = Date().timeIntervalSince1970
        }

        // Purchases that arrive outside a purchase() call: renewals, Ask-to-Buy approvals,
        // purchases made on another device, and whatever the app left unfinished.
        Task.detached(priority: .utility) {
            for await result in StoreKit.Transaction.updates { handle(result) }
        }
        // Whatever happened while the app was not running, and purchases that never reach
        // `updates` (a StoreKit 2 purchase() call answers its caller instead).
        sweep()
        #if canImport(UIKit)
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification, object: nil, queue: nil
        ) { _ in sweep() }
        #endif
    }

    private static func sweep() {
        Task.detached(priority: .utility) {
            for await result in StoreKit.Transaction.all { handle(result) }
        }
    }

    private static func handle(_ result: VerificationResult<StoreKit.Transaction>) {
        guard case .verified(let transaction) = result else { return }
        guard RoasPurchaseStore.isEligible(
            purchasedAt: transaction.purchaseDate, revokedAt: transaction.revocationDate
        ) else { return }
        let id = String(transaction.id)
        guard RoasPurchaseStore.claim(id) else { return }
        lock.lock(); let report = callback; lock.unlock()
        id.withCString { report?($0) }
    }
}
#endif

/// Start watching the App Store for this person's purchases. Idempotent; a no-op below iOS 15.
@_cdecl("_roas_startPurchaseObserver")
public func _roas_startPurchaseObserver(_ callback: RoasPurchaseCallback?) {
    guard let callback = callback else { return }
    #if canImport(StoreKit)
    if #available(iOS 15.0, *) {
        RoasPurchaseObserver.start(callback)
    }
    #endif
}
