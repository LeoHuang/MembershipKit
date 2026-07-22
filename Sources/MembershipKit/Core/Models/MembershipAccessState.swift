import Foundation

/// 会员权益真值。只有 RevenueCat 明确返回无权益时才是 `inactive`。
public enum MembershipAccessState: Equatable, Sendable {
    case unresolved
    case inactive
    case active(productID: String?, memberSince: Date?)
}
