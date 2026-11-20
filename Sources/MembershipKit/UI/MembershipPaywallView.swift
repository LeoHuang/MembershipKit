import SafariServices
import StoreKit
import SwiftUI
import UIKit

/// 固定结构的共享会员页；视觉基线完整沿用迁移前 Yumgo 页面。
public struct MembershipPaywallView<Header: View>: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var controller: MembershipController

    private let configuration: MembershipPaywallConfiguration
    private let onPurchaseCompleted: () -> Void
    private let onRestoreCompleted: () -> Void
    private let header: Header

    @State private var showsCloseButton = false
    @State private var selectedPlanID = "lifetime"
    @State private var showsCodeRedemption = false
    @State private var alert: PaywallAlert?
    @State private var browserDestination: BrowserDestination?

    public init(
        controller: MembershipController,
        configuration: MembershipPaywallConfiguration,
        onPurchaseCompleted: @escaping () -> Void = {},
        onRestoreCompleted: @escaping () -> Void = {},
        @ViewBuilder header: () -> Header
    ) {
        _controller = ObservedObject(wrappedValue: controller)
        self.configuration = configuration
        self.onPurchaseCompleted = onPurchaseCompleted
        self.onRestoreCompleted = onRestoreCompleted
        self.header = header()
    }

    public var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    header
                        .padding(.top, controller.hasAccess ? 22 : 2)
                        .padding(.horizontal, controller.hasAccess ? 16 : 0)

                    if !controller.hasAccess {
                        productsSection
                            .padding(.top, 24)
                    }

                    MembershipBenefitsView(
                        title: configuration.benefitsTitle,
                        benefits: configuration.benefits
                    )
                    .padding(.top, 22)

                    MembershipLegalFooter(
                        showsCodeRedemption: configuration.showsCodeRedemption,
                        isRestoring: controller.isRestoring,
                        onRestore: restore,
                        onRedeemCode: {
                            MembershipDiagnostics.record("redeem", "requested")
                            showsCodeRedemption = true
                        },
                        onOpenTerms: {
                            browserDestination = BrowserDestination(url: configuration.termsURL)
                        },
                        onOpenPrivacy: {
                            browserDestination = BrowserDestination(url: configuration.privacyURL)
                        }
                    )
                    .padding(.top, 22)
                }
                .padding(.bottom, controller.hasAccess ? 44 : 150)
            }
            .background(pageBackground.ignoresSafeArea())
            .navigationTitle(" ")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar(.hidden, for: .tabBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(" ").accessibilityHidden(true)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !controller.hasAccess {
                    MembershipPurchaseBar(
                        product: selectedDisplayProduct,
                        accentColor: configuration.accentColor,
                        accentForegroundColor: configuration.accentForegroundColor,
                        backgroundColor: configuration.purchaseBarBackgroundColor,
                        isPurchasing: controller.purchasingPlanID == selectedPlanID,
                        isDisabled: controller.isLoadingProducts
                            || controller.purchasingPlanID != nil
                            || controller.isRestoring,
                        onPurchase: purchaseSelectedPlan
                    )
                }
            }
        }
        .overlay(alignment: .topLeading) {
            GeometryReader { proxy in
                MembershipCloseButton(isVisible: showsCloseButton) {
                    MembershipHaptics.light()
                    dismiss()
                }
                .padding(.leading, 0)
                .padding(.top, max(0, proxy.safeAreaInsets.top + 40))
            }
            .ignoresSafeArea(.container, edges: .top)
        }
        .onAppear {
            showsCloseButton = false
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1_500))
                showsCloseButton = true
            }
        }
        .task {
            await controller.loadProductsIfNeeded()
            if controller.products.contains(where: { $0.id == selectedPlanID }) {
                controller.selectPlan(id: selectedPlanID)
            } else if let selectedID = controller.selectedPlan?.id {
                selectedPlanID = selectedID
            }
        }
        .task {
            // 权益刷新与价格加载独立结束，避免刷新卡住时连加载失败提示也被拖住。
            await controller.refreshAccessState()
        }
        .onChange(of: controller.productLoadFailed) { _, failed in
            if failed {
                alert = .loadFailed
            }
        }
        .onChange(of: controller.selectedPlan?.id) { _, selectedID in
            if let selectedID, !controller.isLoadingProducts {
                selectedPlanID = selectedID
            }
        }
        .alert(item: $alert) { alert in
            if alert == .loadFailed {
                Alert(
                    title: Text(alert.title),
                    message: Text(alert.message(configuration: configuration)),
                    primaryButton: .default(Text(membershipString("membership.retry"))) {
                        Task { await controller.loadProductsIfNeeded() }
                    },
                    secondaryButton: .cancel(Text(membershipString("membership.done")))
                )
            } else {
                Alert(
                    title: Text(alert.title),
                    message: Text(alert.message(configuration: configuration)),
                    dismissButton: .default(Text(membershipString("membership.done")))
                )
            }
        }
        // 由当前 SwiftUI 页面定位窗口；失败必须反馈，不能静默吞掉 StoreKit 错误。
        .offerCodeRedemption(isPresented: $showsCodeRedemption) { result in
            switch result {
            case .success:
                MembershipDiagnostics.record("redeem", "presentationCompleted")
                Task { await controller.refreshAccessState() }
            case .failure(let error):
                showsCodeRedemption = false
                MembershipDiagnostics.record("redeem", "failed", error: error)
                if case StoreKitError.userCancelled = error { return }
                alert = .redeemFailed
            }
        }
        .sheet(item: $browserDestination) { destination in
            MembershipSafariView(url: destination.url)
                .ignoresSafeArea()
        }
        .preferredColorScheme(.light)
    }

    private var productsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(displayProducts) { product in
                        MembershipPlanCard(
                            product: product,
                            isSelected: product.id == selectedPlanID,
                            isLoading: controller.isLoadingProducts,
                            accentColor: configuration.accentColor,
                            accentForegroundColor: configuration.accentForegroundColor,
                            badgeText: product.id == "lifetime"
                                ? configuration.featuredPlanBadgeText
                                : nil,
                            onSelect: {
                                selectedPlanID = product.id
                                controller.selectPlan(id: product.id)
                            }
                        )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
            }

            if let lifetimeProduct = displayProducts.first(where: { $0.id == "lifetime" }) {
                if let noteFormat = configuration.referencePriceNoteFormat {
                    MembershipLifetimePriceNote(
                        text: String.localizedStringWithFormat(
                            noteFormat,
                            controller.isLoadingProducts
                                ? membershipString("membership.lifetime.referenceFallback")
                                : lifetimeProduct.localizedReferencePrice
                                    ?? membershipString("membership.lifetime.referenceFallback")
                        )
                    )
                    .padding(.horizontal, 16)
                }

                if
                    let promotionTitle = configuration.promotionTitle,
                    let promotionURL = configuration.promotionURL
                {
                    Button {
                        MembershipHaptics.light()
                        browserDestination = BrowserDestination(url: promotionURL)
                    } label: {
                        MembershipPromotionLink(title: promotionTitle)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16)
                    .padding(.top, 2)
                }
            }
        }
    }

    private var displayProducts: [MembershipProduct] {
        if !controller.products.isEmpty {
            return controller.products
        }
        return [
            .paywallPlaceholder(id: "lifetime"),
            .paywallPlaceholder(id: "annual")
        ]
    }

    private var pageBackground: LinearGradient {
        LinearGradient(
            colors: configuration.pageBackgroundColors,
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var selectedDisplayProduct: MembershipProduct? {
        displayProducts.first(where: { $0.id == selectedPlanID })
            ?? displayProducts.first
    }

    private func purchaseSelectedPlan() {
        Task {
            switch await controller.purchase(planID: selectedPlanID) {
            case .purchased:
                onPurchaseCompleted()
                alert = .purchaseSuccess
            case .cancelled:
                break
            case .productUnavailable:
                alert = .productUnavailable
            case .entitlementNotGranted, .networkError, .failed:
                alert = .purchaseFailed
            }
        }
    }

    private func restore() {
        guard !controller.isRestoring else { return }
        Task {
            switch await controller.restore() {
            case .restored:
                onRestoreCompleted()
                alert = .restoreSuccess
            case .noActiveEntitlement:
                alert = .restoreEmpty
            case .networkError, .failed:
                alert = .restoreFailed
            }
        }
    }
}

private struct MembershipCloseButton: View {
    let isVisible: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Color.membershipHex("#A6ACC9"))
                .frame(width: 72, height: 72)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isVisible ? 1 : 0)
        .allowsHitTesting(isVisible)
        .animation(.easeInOut(duration: 0.28), value: isVisible)
        .accessibilityLabel(Text(membershipString("membership.close")))
    }
}

private struct MembershipLifetimePriceNote: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "checkmark.seal")
                .font(.system(size: 14, weight: .semibold))

            Text(text)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .lineSpacing(4)
                .multilineTextAlignment(.leading)
        }
        .foregroundStyle(MembershipPaywallStyle.textHint)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MembershipPromotionLink: View {
    let title: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "app.gift")
                .font(.system(size: 15, weight: .semibold))

            Text(title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
        }
        .foregroundStyle(MembershipPaywallStyle.promotion)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct BrowserDestination: Identifiable {
    let id = UUID()
    let url: URL
}

private struct MembershipSafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.dismissButtonStyle = .close
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

private enum PaywallAlert: String, Identifiable {
    case loadFailed
    case purchaseSuccess
    case productUnavailable
    case purchaseFailed
    case restoreSuccess
    case restoreEmpty
    case restoreFailed
    case redeemFailed

    var id: String { rawValue }

    var title: String {
        membershipString("membership.alert.\(rawValue).title")
    }

    func message(configuration: MembershipPaywallConfiguration) -> String {
        if self == .restoreEmpty {
            return String.localizedStringWithFormat(
                membershipString("membership.alert.restoreEmpty.message"),
                configuration.membershipName
            )
        }
        return membershipString("membership.alert.\(rawValue).message")
    }
}
