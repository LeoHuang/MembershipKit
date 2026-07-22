import SwiftUI

struct MembershipLegalFooter: View {
    let showsCodeRedemption: Bool
    let promotionTitle: String?
    let onRestore: () -> Void
    let onRedeemCode: () -> Void
    let onOpenTerms: () -> Void
    let onOpenPrivacy: () -> Void
    let onOpenPromotion: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            if let promotionTitle, !promotionTitle.isEmpty {
                Button(promotionTitle, action: onOpenPromotion)
                    .font(.subheadline.weight(.semibold))
            }

            HStack(spacing: 18) {
                Button(membershipString("membership.restore"), action: onRestore)
                if showsCodeRedemption {
                    Button(membershipString("membership.redeem"), action: onRedeemCode)
                }
            }

            HStack(spacing: 18) {
                Button(membershipString("membership.terms"), action: onOpenTerms)
                Button(membershipString("membership.privacy"), action: onOpenPrivacy)
            }
        }
        .buttonStyle(.plain)
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}
