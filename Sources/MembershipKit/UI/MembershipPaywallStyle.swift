import SwiftUI
import UIKit

/// 共享会员页的固定视觉基线。
/// 这些数值来自迁移前 Yumgo 页面，不开放给宿主逐项覆盖。
enum MembershipPaywallStyle {
    static let ink = Color.membershipHex("#221947")
    static let textMain = Color.membershipHex("#2F313B")
    static let textSub = Color.membershipHex("#2F313B").opacity(0.8)
    static let textHint = Color.membershipHex("#2F313B").opacity(0.6)
    static let textDisabled = Color.membershipHex("#2F313B").opacity(0.4)
    static let textFaint = Color.membershipHex("#2F313B").opacity(0.2)
    static let line = Color.black.opacity(0.1)
    static let promotion = Color.membershipHex("#FE6F1F")
    static let firstBenefitIcon = Color.membershipHex("#FFD836")
}

extension Color {
    static func membershipHex(_ value: String) -> Color {
        let cleaned = value.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var number: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&number)

        let red: UInt64
        let green: UInt64
        let blue: UInt64
        let alpha: UInt64
        switch cleaned.count {
        case 8:
            red = number >> 24
            green = number >> 16 & 0xFF
            blue = number >> 8 & 0xFF
            alpha = number & 0xFF
        default:
            red = number >> 16
            green = number >> 8 & 0xFF
            blue = number & 0xFF
            alpha = 0xFF
        }

        return Color(
            .sRGB,
            red: Double(red) / 255,
            green: Double(green) / 255,
            blue: Double(blue) / 255,
            opacity: Double(alpha) / 255
        )
    }
}

enum MembershipHaptics {
    @MainActor
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

extension View {
    /// iOS 26 沿用原页面的 Liquid Glass；旧系统保留实色胶囊与轻描边。
    @ViewBuilder
    func membershipPurchaseButtonSurface(tint: Color) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.tint(tint).interactive(), in: Capsule(style: .continuous))
        } else {
            overlay {
                Capsule(style: .continuous)
                    .stroke(tint.opacity(0.35), lineWidth: 1)
            }
        }
    }
}
