import SwiftUI

/// 套餐横向卡片，尺寸、层级和选中样式保持迁移前 Yumgo 页面不变。
struct MembershipPlanCard: View {
    let product: MembershipProduct
    let isSelected: Bool
    let isLoading: Bool
    let accentColor: Color
    let accentForegroundColor: Color
    let badgeText: String?
    let onSelect: () -> Void

    var body: some View {
        Button {
            MembershipHaptics.light()
            onSelect()
        } label: {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(planTitle)
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundStyle(MembershipPaywallStyle.ink.opacity(0.82))

                        Text(planSubtitle)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(MembershipPaywallStyle.ink.opacity(0.52))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 8)

                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(
                            isSelected
                                ? accentColor
                                : MembershipPaywallStyle.ink.opacity(0.18)
                        )
                }

                HStack(spacing: 8) {
                    Text(isLoading ? "--" : product.localizedPrice)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(MembershipPaywallStyle.ink.opacity(0.82))

                    if !isLoading, let referencePrice = product.localizedReferencePrice {
                        Text(referencePrice)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(MembershipPaywallStyle.ink.opacity(0.2))
                            .strikethrough()
                    }
                }
            }
            .padding(16)
            .frame(width: 260, alignment: .topLeading)
            .frame(minHeight: 110, alignment: .topLeading)
            .background(.white)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(
                color: MembershipPaywallStyle.ink.opacity(0.05),
                radius: 4,
                x: 0,
                y: 4
            )
            .overlay {
                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(MembershipPaywallStyle.line, lineWidth: 1)

                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(isSelected ? accentColor : .clear, lineWidth: 2)
                }
            }
            .overlay(alignment: .topLeading) {
                if product.id == "lifetime", let badgeText, !badgeText.isEmpty {
                    Text(badgeText)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(accentForegroundColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(accentColor)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .offset(x: 16, y: -10)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var planTitle: String {
        switch product.id {
        case "lifetime":
            membershipString("membership.plan.lifetime.title")
        case "annual":
            membershipString("membership.plan.annual.title")
        default:
            product.storeTitle
        }
    }

    private var planSubtitle: String {
        switch product.id {
        case "lifetime":
            membershipString("membership.plan.lifetime.subtitle")
        case "annual":
            if let days = product.eligibleFreeTrialDays {
                String.localizedStringWithFormat(
                    membershipString("membership.plan.annual.trialSubtitle"),
                    days
                )
            } else {
                membershipString("membership.plan.annual.subtitle")
            }
        default:
            membershipString("membership.plan.default.subtitle")
        }
    }
}

extension MembershipProduct {
    /// 商品尚未返回时维持原页面的双卡布局与 “--” 价格占位。
    static func paywallPlaceholder(id: String) -> MembershipProduct {
        MembershipProduct(
            id: id,
            productIdentifier: "placeholder.\(id)",
            storeTitle: id,
            localizedPrice: "--",
            price: 0,
            currencyCode: nil
        )
    }
}
