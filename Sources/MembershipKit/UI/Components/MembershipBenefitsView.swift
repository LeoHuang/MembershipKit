import SwiftUI

/// 会员权益区使用原 Yumgo 的标题、六色图标节奏与白色圆角卡片。
struct MembershipBenefitsView: View {
    let title: String
    let benefits: [MembershipBenefit]

    private var colors: [Color] {
        [
            // 第一项权益始终使用共享黄色，不跟随各 App 的强调色变化。
            MembershipPaywallStyle.firstBenefitIcon,
            Color.membershipHex("#BCB0EB"),
            Color.membershipHex("#92A4E3"),
            Color.membershipHex("#9BA6F2"),
            Color.membershipHex("#75B8D6"),
            Color.membershipHex("#72BDC2")
        ]
    }

    var body: some View {
        VStack(spacing: 22) {
            Text(title)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(MembershipPaywallStyle.ink.opacity(0.82))

            VStack(alignment: .leading, spacing: 24) {
                ForEach(Array(benefits.enumerated()), id: \.element.id) { index, benefit in
                    HStack(spacing: 16) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(colors[index % colors.count])

                        Text(benefit.text)
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(MembershipPaywallStyle.ink.opacity(0.82))
                            .lineSpacing(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 20)
                }
            }
            .padding(.vertical, 28)
            .background(.white)
            .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
            .padding(.horizontal, 16)
        }
    }
}
