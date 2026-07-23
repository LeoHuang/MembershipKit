import SwiftUI

/// 底部购买栏复刻原 Yumgo 的胶囊按钮、说明文案和渐变遮罩。
struct MembershipPurchaseBar: View {
    let product: MembershipProduct?
    let accentColor: Color
    let isPurchasing: Bool
    let isDisabled: Bool
    let onPurchase: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Button {
                MembershipHaptics.light()
                onPurchase()
            } label: {
                HStack(spacing: 8) {
                    if isPurchasing {
                        ProgressView()
                            .controlSize(.small)
                            .tint(MembershipPaywallStyle.textSub)
                    }

                    Text(buttonTitle)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                }
                .foregroundStyle(MembershipPaywallStyle.textSub)
                .frame(height: 56)
                .frame(maxWidth: .infinity)
                .background(Capsule(style: .continuous).fill(buttonBackground))
                .membershipPurchaseButtonSurface(tint: buttonBackground)
            }
            .buttonStyle(.plain)
            .allowsHitTesting(!isDisabled)

            Text(caption)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(MembershipPaywallStyle.ink.opacity(0.52))
        }
        .padding(.horizontal, 24)
        .padding(.top, 30)
        .padding(.bottom, -8)
        .background {
            LinearGradient(
                colors: [
                    MembershipPaywallStyle.bottomBackground.opacity(0),
                    MembershipPaywallStyle.bottomBackground.opacity(0.8),
                    MembershipPaywallStyle.bottomBackground
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }

    private var buttonBackground: Color {
        product == nil ? MembershipPaywallStyle.ink.opacity(0.25) : accentColor
    }

    private var buttonTitle: String {
        guard let product else {
            return membershipString("membership.loading")
        }
        if product.id == "annual", let days = product.eligibleFreeTrialDays {
            return String.localizedStringWithFormat(
                membershipString("membership.purchase.trial"),
                days
            )
        }
        return membershipString("membership.purchase.continue")
    }

    private var caption: String {
        guard let product else {
            return membershipString("membership.loading")
        }
        return product.id == "lifetime"
            ? membershipString("membership.purchase.payOnce")
            : membershipString("membership.purchase.cancelAnytime")
    }
}
