import Combine
import Foundation

/// 共享购买能力的唯一状态入口；自定义付费页也可直接使用它。
@MainActor
public final class MembershipController: ObservableObject {
    @Published public private(set) var accessState: MembershipAccessState
    @Published public private(set) var products: [MembershipProduct] = []
    @Published public private(set) var selectedPlan: MembershipProduct?
    @Published public private(set) var isLoadingProducts = false
    @Published public private(set) var productLoadFailed = false
    @Published public private(set) var purchasingPlanID: String?
    @Published public private(set) var isRestoring = false

    private let configuration: MembershipConfiguration
    private let client: any RevenueCatClient
    private var observationTask: Task<Void, Never>?
    private var productDetailsTask: Task<Void, Never>?
    private let requestTimeout: Duration

    public convenience init(configuration: MembershipConfiguration) {
        self.init(
            configuration: configuration,
            client: RevenueCatAdapter(configuration: configuration)
        )
    }

    init(configuration: MembershipConfiguration, client: any RevenueCatClient, requestTimeout: Duration = .seconds(30)) {
        self.configuration = configuration
        self.client = client
        self.requestTimeout = requestTimeout
        self.accessState = client.cachedAccessState ?? .unresolved
        startObservingAccessState()
    }

    public var hasAccess: Bool {
        if case .active = accessState { return true }
        return false
    }

    public var appUserID: String { client.appUserID }

    /// 宿主可附到反馈邮件；未知会员状态单独标记，避免误认为已经确认免费。
    public var diagnosticsSummary: String {
        let state: String
        switch accessState {
        case .unresolved: state = "unresolved"
        case .inactive: state = "inactive"
        case .active: state = "active"
        }
        return "access=\(state)\n\(MembershipDiagnostics.summary)"
    }

    /// 网络失败时保留缓存或 unresolved，避免把未知状态误判为免费用户。
    public func refreshAccessState() async {
        do {
            accessState = try await MembershipRequest.run("customerInfo", timeout: requestTimeout) { [client] in
                try await client.refreshAccessState()
            }
        } catch {
            // 保持当前可信状态。
        }
    }

    /// 优先发布实际售价；超时和失败可重试，附加营销信息不占用加载状态。
    public func loadProductsIfNeeded() async {
        guard products.isEmpty, !isLoadingProducts else { return }
        isLoadingProducts = true
        productLoadFailed = false
        defer { isLoadingProducts = false }

        do {
            let loadedProducts = try await MembershipRequest.run("offerings", timeout: requestTimeout) { [client] in
                try await client.loadProducts()
            }
            products = loadedProducts
            productLoadFailed = loadedProducts.isEmpty
            updateSelection(for: loadedProducts)
            if !loadedProducts.isEmpty { loadOptionalProductDetails() }
        } catch is CancellationError {
            // 页面关闭时允许下次进入重新加载，不弹错误提示。
        } catch {
            products = []
            selectedPlan = nil
            productLoadFailed = true
        }
    }

    public func selectPlan(id: String) {
        guard let product = products.first(where: { $0.id == id }) else { return }
        selectedPlan = product
    }

    public func purchase(planID: String) async -> PurchaseOutcome {
        guard purchasingPlanID == nil else { return .failed }
        guard products.contains(where: { $0.id == planID }) else { return .productUnavailable }

        purchasingPlanID = planID
        defer { purchasingPlanID = nil }
        do {
            let state = try await client.purchase(planID: planID)
            accessState = state
            guard case .active = state else { return .entitlementNotGranted }
            return .purchased
        } catch RevenueCatClientError.cancelled {
            return .cancelled
        } catch RevenueCatClientError.productUnavailable {
            return .productUnavailable
        } catch RevenueCatClientError.network {
            return .networkError
        } catch {
            return .failed
        }
    }

    /// 最多等待 requestTimeout；超时只结束界面等待，迟到权益仍由 SDK 状态流同步。
    public func restore() async -> RestoreOutcome {
        guard !isRestoring else { return .failed }
        isRestoring = true
        defer { isRestoring = false }
        do {
            let state = try await MembershipRequest.run("restore", timeout: requestTimeout) { [client] in
                try await client.restore()
            }
            accessState = state
            guard case .active = state else { return .noActiveEntitlement }
            return .restored
        } catch RevenueCatClientError.network {
            return .networkError
        } catch MembershipRequestError.timedOut {
            return .networkError
        } catch {
            return .failed
        }
    }

    func presentCodeRedemptionSheet() {
        client.presentCodeRedemptionSheet()
    }

    #if DEBUG
    /// 仅供宿主调试页切换到全新匿名用户；不会进入 Release 公共 API。
    public func resetAnonymousUserForDebug() async -> Bool {
        productDetailsTask?.cancel()
        do {
            accessState = try await client.resetAnonymousUserForDebug()
            products = []
            selectedPlan = nil
            productLoadFailed = false
            return true
        } catch {
            return false
        }
    }
    #endif

    /// 附加信息在后台加载，失败保留可购买的售价，也不改变用户已经选择的套餐。
    private func loadOptionalProductDetails() {
        productDetailsTask?.cancel()
        productDetailsTask = Task { @MainActor [weak self, client] in
            do {
                let detailedProducts = try await MembershipRequest.run("productDetails") {
                    try await client.loadProductDetails()
                }
                try Task.checkCancellation()
                guard let self, !detailedProducts.isEmpty else { return }
                self.products = detailedProducts
                self.updateSelection(for: detailedProducts)
            } catch {
                // 超时或失败时继续使用已加载的售价。
            }
        }
    }

    private func updateSelection(for loadedProducts: [MembershipProduct]) {
        if let selectedPlan,
           let refreshedSelection = loadedProducts.first(where: { $0.id == selectedPlan.id }) {
            self.selectedPlan = refreshedSelection
            return
        }
        selectedPlan = loadedProducts.first(where: { $0.id == configuration.defaultPlanID })
            ?? loadedProducts.first
    }

    private func startObservingAccessState() {
        observationTask?.cancel()
        let client = client
        observationTask = Task { @MainActor [weak self] in
            for await state in client.accessStateUpdates() {
                guard let self else { return }
                self.accessState = state
            }
        }
    }
}
