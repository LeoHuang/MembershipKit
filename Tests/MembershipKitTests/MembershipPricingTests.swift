import Foundation
import Testing
@testable import MembershipKit

@Suite("价格与试用资格")
struct MembershipPricingTests {
    @Test("Decimal 折扣四舍五入")
    func decimalDiscount() {
        let result = MembershipPriceCalculator.result(
            currentPrice: Decimal(string: "29.99")!,
            currentCurrencyCode: "USD",
            referencePrice: Decimal(string: "49.99")!,
            referenceCurrencyCode: "USD",
            localizedReferencePrice: "$49.99"
        )
        #expect(result?.discountPercentage == 40)
    }

    @Test("参考商品缺失时隐藏营销价格")
    func missingReferenceProduct() {
        #expect(MembershipPriceCalculator.result(
            currentPrice: 29,
            currentCurrencyCode: "USD",
            referencePrice: nil,
            referenceCurrencyCode: nil,
            localizedReferencePrice: nil
        ) == nil)
    }

    @Test("币种缺失或不同、参考价不高于现价时隐藏折扣", arguments: [
        ("USD" as String?, "EUR" as String?, Decimal(49)),
        (nil, "USD" as String?, Decimal(49)),
        ("USD" as String?, nil, Decimal(49)),
        ("USD" as String?, "USD" as String?, Decimal(19))
    ])
    func invalidReferences(current: String?, reference: String?, referencePrice: Decimal) {
        #expect(MembershipPriceCalculator.result(
            currentPrice: 29,
            currentCurrencyCode: current,
            referencePrice: referencePrice,
            referenceCurrencyCode: reference,
            localizedReferencePrice: "--"
        ) == nil)
    }

    @Test("只有 eligible 免费试用才展示天数")
    func trialEligibility() {
        #expect(MembershipTrialCalculator.freeTrialDays(
            eligibility: .eligible,
            isFreeTrial: true,
            periodValue: 1,
            numberOfPeriods: 1,
            daysPerUnit: 7
        ) == 7)
        #expect(MembershipTrialCalculator.freeTrialDays(
            eligibility: .ineligible,
            isFreeTrial: true,
            periodValue: 1,
            numberOfPeriods: 1,
            daysPerUnit: 7
        ) == nil)
        #expect(MembershipTrialCalculator.freeTrialDays(
            eligibility: .unknown,
            isFreeTrial: true,
            periodValue: 1,
            numberOfPeriods: 1,
            daysPerUnit: 7
        ) == nil)
    }
}
