import Foundation

/// 一个宿主内稳定的套餐标识，以及它在 RevenueCat Offering 中的映射。
public struct MembershipPlanConfiguration: Identifiable, Equatable, Sendable {
    public let id: String
    public let packageIdentifier: String
    public let referenceProductIdentifier: String?

    public init(
        id: String,
        packageIdentifier: String,
        referenceProductIdentifier: String? = nil
    ) {
        self.id = id
        self.packageIdentifier = packageIdentifier
        self.referenceProductIdentifier = referenceProductIdentifier
    }
}
