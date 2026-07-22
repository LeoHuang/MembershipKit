import Foundation

/// 与 RevenueCat 类型解耦的会员商品展示模型。
public struct MembershipProduct: Identifiable, Equatable, Sendable {
    public let id: String
    public let productIdentifier: String
    public let storeTitle: String
    public let localizedPrice: String
    public let price: Decimal
    public let currencyCode: String?
    public let localizedReferencePrice: String?
    public let referencePrice: Decimal?
    public let discountPercentage: Int?
    public let eligibleFreeTrialDays: Int?

    public init(
        id: String,
        productIdentifier: String,
        storeTitle: String,
        localizedPrice: String,
        price: Decimal,
        currencyCode: String?,
        localizedReferencePrice: String? = nil,
        referencePrice: Decimal? = nil,
        discountPercentage: Int? = nil,
        eligibleFreeTrialDays: Int? = nil
    ) {
        self.id = id
        self.productIdentifier = productIdentifier
        self.storeTitle = storeTitle
        self.localizedPrice = localizedPrice
        self.price = price
        self.currencyCode = currencyCode
        self.localizedReferencePrice = localizedReferencePrice
        self.referencePrice = referencePrice
        self.discountPercentage = discountPercentage
        self.eligibleFreeTrialDays = eligibleFreeTrialDays
    }
}
