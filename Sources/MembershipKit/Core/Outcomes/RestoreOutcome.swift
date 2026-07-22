import Foundation

public enum RestoreOutcome: Equatable, Sendable {
    case restored
    case noActiveEntitlement
    case networkError
    case failed
}
