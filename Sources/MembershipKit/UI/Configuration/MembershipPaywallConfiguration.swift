import SwiftUI

/// 宿主页面差异配置。布局、字体、圆角和间距由 MembershipKit 统一维护。
public struct MembershipPaywallConfiguration {
    public let accentColor: Color
    public let accentForegroundColor: Color
    public let pageBackgroundColors: [Color]
    public let purchaseBarBackgroundColor: Color
    public let membershipName: String
    public let benefitsTitle: String
    public let benefits: [MembershipBenefit]
    public let termsURL: URL
    public let privacyURL: URL
    public let showsCodeRedemption: Bool
    public let featuredPlanBadgeText: String?
    public let referencePriceNoteFormat: String?
    public let promotionTitle: String?
    public let promotionURL: URL?

    public init(
        accentColor: Color,
        accentForegroundColor: Color,
        pageBackgroundColors: [Color],
        purchaseBarBackgroundColor: Color,
        membershipName: String,
        benefitsTitle: String,
        benefits: [MembershipBenefit],
        termsURL: URL,
        privacyURL: URL,
        showsCodeRedemption: Bool = true,
        featuredPlanBadgeText: String? = nil,
        referencePriceNoteFormat: String? = nil,
        promotionTitle: String? = nil,
        promotionURL: URL? = nil
    ) {
        precondition(!pageBackgroundColors.isEmpty, "会员页背景渐变至少需要一种颜色")

        self.accentColor = accentColor
        self.accentForegroundColor = accentForegroundColor
        self.pageBackgroundColors = pageBackgroundColors
        self.purchaseBarBackgroundColor = purchaseBarBackgroundColor
        self.membershipName = membershipName
        self.benefitsTitle = benefitsTitle
        self.benefits = benefits
        self.termsURL = termsURL
        self.privacyURL = privacyURL
        self.showsCodeRedemption = showsCodeRedemption
        self.featuredPlanBadgeText = featuredPlanBadgeText
        self.referencePriceNoteFormat = referencePriceNoteFormat
        self.promotionTitle = promotionTitle
        self.promotionURL = promotionURL
    }
}
