import SwiftUI

struct MembershipPlanCard: View {
    let product: MembershipProduct
    let isSelected: Bool
    let accentColor: Color
    let badgeText: String?
    let referencePriceNoteFormat: String?
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(planTitle)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.primary)
                        Text(planSubtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    selectionIndicator
                }

                Spacer(minLength: 6)

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(product.localizedPrice)
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(.primary)
                    if let referencePrice = product.localizedReferencePrice {
                        Text(referencePrice)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .strikethrough()
                    }
                }

                if let days = product.eligibleFreeTrialDays {
                    Text(String(format: membershipString("membership.trial.days"), days))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accentColor)
                } else if let discount = product.discountPercentage {
                    Text(String(format: membershipString("membership.discount"), discount))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accentColor)
                }

                if
                    let referencePriceNoteFormat,
                    let referencePrice = product.localizedReferencePrice
                {
                    Text(String(format: referencePriceNoteFormat, referencePrice))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 142, alignment: .leading)
            .padding(16)
            .background(.background)
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isSelected ? accentColor : Color.secondary.opacity(0.18), lineWidth: isSelected ? 2 : 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(alignment: .topLeading) {
                if isSelected, let badgeText, !badgeText.isEmpty {
                    Text(badgeText)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(accentColor, in: Capsule())
                        .offset(x: 12, y: -12)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var selectionIndicator: some View {
        ZStack {
            Circle()
                .stroke(isSelected ? accentColor : Color.secondary.opacity(0.35), lineWidth: 2)
                .frame(width: 22, height: 22)
            if isSelected {
                Circle().fill(accentColor).frame(width: 12, height: 12)
            }
        }
    }

    private var planTitle: String {
        switch product.id {
        case "annual": membershipString("membership.plan.annual.title")
        case "lifetime": membershipString("membership.plan.lifetime.title")
        default: product.storeTitle
        }
    }

    private var planSubtitle: String {
        switch product.id {
        case "annual": membershipString("membership.plan.annual.subtitle")
        case "lifetime": membershipString("membership.plan.lifetime.subtitle")
        default: membershipString("membership.plan.default.subtitle")
        }
    }
}
