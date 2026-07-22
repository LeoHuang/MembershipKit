import Foundation

public enum PurchaseOutcome: Equatable, Sendable {
    case purchased
    case cancelled
    case entitlementNotGranted
    case productUnavailable
    case networkError
    case failed
}
