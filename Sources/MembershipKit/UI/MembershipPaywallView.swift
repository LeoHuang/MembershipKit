import SafariServices
import SwiftUI

/// 可直接复用的固定会员页。宿主只注入头部和少量真实差异。
public struct MembershipPaywallView<Header: View>: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var controller: MembershipController

    private let configuration: MembershipPaywallConfiguration
    private let onPurchaseCompleted: () -> Void
    private let header: Header

    @State private var showsCloseButton = false
    @State private var alert: PaywallAlert?
    @State private var browserDestination: BrowserDestination?

    public init(
        controller: MembershipController,
        configuration: MembershipPaywallConfiguration,
        onPurchaseCompleted: @escaping () -> Void = {},
        @ViewBuilder header: () -> Header
    ) {
        _controller = ObservedObject(wrappedValue: controller)
        self.configuration = configuration
        self.onPurchaseCompleted = onPurchaseCompleted
        self.header = header()
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    header

                    if controller.hasAccess {
                        activeMembershipCard
                    } else {
                        productsSection
                    }

                    MembershipBenefitsView(
                        title: configuration.benefitsTitle,
                        benefits: configuration.benefits,
                        accentColor: configuration.accentColor
                    )

                    MembershipLegalFooter(
                        showsCodeRedemption: configuration.showsCodeRedemption,
                        promotionTitle: configuration.promotionTitle,
                        onRestore: restore,
                        onRedeemCode: controller.presentCodeRedemptionSheet,
                        onOpenTerms: { browserDestination = .init(url: configuration.termsURL) },
                        onOpenPrivacy: { browserDestination = .init(url: configuration.privacyURL) },
                        onOpenPromotion: openPromotion
                    )
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, controller.hasAccess ? 24 : 110)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if showsCloseButton {
                        Button(action: { dismiss() }) {
                            Image(systemName: "xmark")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.primary)
                                .frame(width: 34, height: 34)
                                .background(.thinMaterial, in: Circle())
                        }
                        .accessibilityLabel(membershipString("membership.close"))
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !controller.hasAccess {
                    MembershipPurchaseBar(
                        product: controller.selectedPlan,
                        accentColor: configuration.accentColor,
                        isPurchasing: controller.purchasingPlanID != nil,
                        isDisabled: controller.selectedPlan == nil || controller.productLoadFailed,
                        onPurchase: purchaseSelectedPlan
                    )
                }
            }
        }
        .tint(configuration.accentColor)
        .task {
            async let refresh: Void = controller.refreshAccessState()
            async let load: Void = controller.loadProductsIfNeeded()
            _ = await (refresh, load)
        }
        .task {
            try? await Task.sleep(for: .milliseconds(1_500))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { showsCloseButton = true }
        }
        .alert(item: $alert) { alert in
            Alert(
                title: Text(alert.title),
                message: Text(alert.message),
                dismissButton: .default(Text(membershipString("membership.ok")))
            )
        }
        .sheet(item: $browserDestination) { destination in
            SafariView(url: destination.url).ignoresSafeArea()
        }
    }

    @ViewBuilder
    private var productsSection: some View {
        if controller.isLoadingProducts, controller.products.isEmpty {
            VStack(spacing: 12) {
                ProgressView()
                Text(membershipString("membership.loading"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 170)
        } else if controller.productLoadFailed || controller.products.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                Text(membershipString("membership.products.empty"))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button(membershipString("membership.retry")) {
                    Task { await controller.loadProductsIfNeeded() }
                }
                .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity, minHeight: 170)
        } else {
            HStack(alignment: .top, spacing: 12) {
                ForEach(controller.products) { product in
                    MembershipPlanCard(
                        product: product,
                        isSelected: controller.selectedPlan?.id == product.id,
                        accentColor: configuration.accentColor,
                        badgeText: product.id == "lifetime"
                            ? configuration.featuredPlanBadgeText
                            : nil,
                        referencePriceNoteFormat: product.id == "lifetime"
                            ? configuration.referencePriceNoteFormat
                            : nil,
                        onSelect: { controller.selectPlan(id: product.id) }
                    )
                }
            }
        }
    }

    private var activeMembershipCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.title2)
                .foregroundStyle(configuration.accentColor)
            VStack(alignment: .leading, spacing: 3) {
                Text(membershipString("membership.active.title"))
                    .font(.headline.weight(.bold))
                Text(membershipString("membership.active.subtitle"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func purchaseSelectedPlan() {
        guard let planID = controller.selectedPlan?.id else { return }
        Task {
            switch await controller.purchase(planID: planID) {
            case .purchased:
                onPurchaseCompleted()
                alert = .purchaseSuccess
            case .cancelled:
                break
            case .entitlementNotGranted:
                alert = .entitlementNotGranted
            case .productUnavailable:
                alert = .productUnavailable
            case .networkError:
                alert = .network
            case .failed:
                alert = .purchaseFailed
            }
        }
    }

    private func restore() {
        guard !controller.isRestoring else { return }
        Task {
            switch await controller.restore() {
            case .restored:
                alert = .restoreSuccess
            case .noActiveEntitlement:
                alert = .restoreEmpty
            case .networkError:
                alert = .network
            case .failed:
                alert = .restoreFailed
            }
        }
    }

    private func openPromotion() {
        guard let url = configuration.promotionURL else { return }
        browserDestination = BrowserDestination(url: url)
    }
}

private struct BrowserDestination: Identifiable {
    let id = UUID()
    let url: URL
}

private struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

private enum PaywallAlert: String, Identifiable {
    case purchaseSuccess
    case entitlementNotGranted
    case productUnavailable
    case network
    case purchaseFailed
    case restoreSuccess
    case restoreEmpty
    case restoreFailed

    var id: String { rawValue }

    var title: String {
        membershipString("membership.alert.\(rawValue).title")
    }

    var message: String {
        membershipString("membership.alert.\(rawValue).message")
    }
}
