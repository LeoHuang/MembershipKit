import Foundation

/// 参考价只负责营销展示；任何异常都返回 nil，绝不阻断主商品购买。
enum MembershipPriceCalculator {
    struct Result: Equatable {
        let localizedReferencePrice: String
        let referencePrice: Decimal
        let discountPercentage: Int
    }

    static func result(
        currentPrice: Decimal,
        currentCurrencyCode: String?,
        referencePrice: Decimal?,
        referenceCurrencyCode: String?,
        localizedReferencePrice: String?
    ) -> Result? {
        guard
            let currentCurrencyCode,
            let referencePrice,
            let referenceCurrencyCode,
            let localizedReferencePrice,
            currentCurrencyCode == referenceCurrencyCode,
            currentPrice > 0,
            referencePrice > currentPrice
        else {
            return nil
        }

        let percentage = (1 - currentPrice / referencePrice) * 100
        let rounded = NSDecimalNumber(decimal: percentage).rounding(
            accordingToBehavior: NSDecimalNumberHandler(
                roundingMode: .plain,
                scale: 0,
                raiseOnExactness: false,
                raiseOnOverflow: false,
                raiseOnUnderflow: false,
                raiseOnDivideByZero: false
            )
        ).intValue

        guard (1...99).contains(rounded) else { return nil }
        return Result(
            localizedReferencePrice: localizedReferencePrice,
            referencePrice: referencePrice,
            discountPercentage: rounded
        )
    }
}
