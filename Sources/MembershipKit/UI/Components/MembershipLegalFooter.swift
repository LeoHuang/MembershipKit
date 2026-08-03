import SwiftUI

/// 恢复购买、兑换码和法律入口保持原来的四行设置卡结构。
struct MembershipLegalFooter: View {
    let showsCodeRedemption: Bool
    let isRestoring: Bool
    let onRestore: () -> Void
    let onRedeemCode: () -> Void
    let onOpenTerms: () -> Void
    let onOpenPrivacy: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Button {
                MembershipHaptics.light()
                onRestore()
            } label: {
                MembershipActionRow(
                    systemName: "arrow.counterclockwise",
                    title: membershipString("membership.restore"),
                    isLoading: isRestoring,
                    showsDivider: true
                )
            }
            .buttonStyle(.plain)
            .disabled(isRestoring)

            if showsCodeRedemption {
                Button {
                    MembershipHaptics.light()
                    onRedeemCode()
                } label: {
                    MembershipActionRow(
                        systemName: "app.gift",
                        title: membershipString("membership.redeem"),
                        showsDivider: true
                    )
                }
                .buttonStyle(.plain)
            }

            Button {
                MembershipHaptics.light()
                onOpenTerms()
            } label: {
                MembershipActionRow(
                    systemName: "text.document",
                    title: membershipString("membership.terms"),
                    showsDivider: true
                )
            }
            .buttonStyle(.plain)

            Button {
                MembershipHaptics.light()
                onOpenPrivacy()
            } label: {
                MembershipActionRow(
                    systemName: "hand.raised",
                    title: membershipString("membership.privacy")
                )
            }
            .buttonStyle(.plain)
        }
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .padding(.horizontal, 16)
    }
}

private struct MembershipActionRow: View {
    let systemName: String
    let title: String
    var isLoading = false
    var showsDivider = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(MembershipPaywallStyle.ink.opacity(0.82))
                .frame(width: 24, height: 24)
                .frame(width: 36, height: 44, alignment: .leading)

            Text(title)
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(MembershipPaywallStyle.ink.opacity(0.82))

            Spacer(minLength: 12)

            if isLoading {
                ProgressView()
                    .controlSize(.small)
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(MembershipPaywallStyle.textFaint)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) {
            if showsDivider {
                Rectangle()
                    .fill(Color.membershipHex("#2F313B1A"))
                    .frame(height: 0.5)
                    .padding(.leading, 60)
            }
        }
    }
}
