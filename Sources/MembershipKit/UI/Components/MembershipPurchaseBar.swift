import SwiftUI

struct MembershipPurchaseBar: View {
    let product: MembershipProduct?
    let accentColor: Color
    let isPurchasing: Bool
    let isDisabled: Bool
    let onPurchase: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Button(action: onPurchase) {
                ZStack {
                    Text(buttonTitle)
                        .font(.headline.weight(.bold))
                        .opacity(isPurchasing ? 0 : 1)
                    if isPurchasing {
                        ProgressView().tint(.white)
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(accentColor, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(isDisabled || isPurchasing)
            .opacity(isDisabled ? 0.45 : 1)

            Text(membershipString("membership.purchase.disclaimer"))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
    }

    private var buttonTitle: String {
        guard let product else { return membershipString("membership.purchase.unavailable") }
        if let days = product.eligibleFreeTrialDays {
            return String(format: membershipString("membership.purchase.trial"), days)
        }
        return String(format: membershipString("membership.purchase.buy"), product.localizedPrice)
    }
}
