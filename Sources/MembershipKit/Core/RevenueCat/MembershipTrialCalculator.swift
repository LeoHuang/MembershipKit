import Foundation

enum MembershipTrialEligibility {
    case eligible
    case ineligible
    case unknown
}

/// 将 RevenueCat 的试用资格与周期收敛为 UI 所需的天数。
enum MembershipTrialCalculator {
    static func freeTrialDays(
        eligibility: MembershipTrialEligibility,
        isFreeTrial: Bool,
        periodValue: Int,
        numberOfPeriods: Int,
        daysPerUnit: Int?
    ) -> Int? {
        guard
            eligibility == .eligible,
            isFreeTrial,
            periodValue > 0,
            numberOfPeriods > 0,
            let daysPerUnit
        else { return nil }

        return periodValue * numberOfPeriods * daysPerUnit
    }
}
