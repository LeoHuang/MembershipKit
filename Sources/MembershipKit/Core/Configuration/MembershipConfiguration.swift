import Foundation

/// 购买系统配置。这里不放任何页面文案或样式。
public struct MembershipConfiguration: Equatable, Sendable {
    public let publicSDKKey: String
    public let entitlementIdentifier: String
    public let offeringIdentifier: String?
    public let plans: [MembershipPlanConfiguration]
    public let defaultPlanID: String

    public init(
        publicSDKKey: String,
        entitlementIdentifier: String,
        offeringIdentifier: String? = nil,
        plans: [MembershipPlanConfiguration],
        defaultPlanID: String
    ) {
        precondition(!publicSDKKey.isEmpty, "RevenueCat Public SDK Key 不能为空")
        precondition(!entitlementIdentifier.isEmpty, "RevenueCat entitlement ID 不能为空")
        precondition(!plans.isEmpty, "至少需要配置一个会员套餐")
        precondition(Set(plans.map(\.id)).count == plans.count, "会员 plan ID 不能重复")

        self.publicSDKKey = publicSDKKey
        self.entitlementIdentifier = entitlementIdentifier
        self.offeringIdentifier = offeringIdentifier
        self.plans = plans
        self.defaultPlanID = defaultPlanID
    }
}
