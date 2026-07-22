import Foundation
import Testing
@testable import MembershipKit

@Suite("MembershipController", .serialized)
@MainActor
struct MembershipControllerTests {
    private let configuration = MembershipConfiguration(
        publicSDKKey: "test_key",
        entitlementIdentifier: "pro",
        offeringIdentifier: "default",
        plans: [
            MembershipPlanConfiguration(id: "annual", packageIdentifier: "$rc_annual"),
            MembershipPlanConfiguration(id: "lifetime", packageIdentifier: "$rc_lifetime")
        ],
        defaultPlanID: "lifetime"
    )

    @Test("缓存状态直接成为初始真值")
    func cachedStates() {
        let active = FakeRevenueCatClient(cachedAccessState: .active(productID: "life", memberSince: nil))
        let inactive = FakeRevenueCatClient(cachedAccessState: .inactive)
        let firstLaunch = FakeRevenueCatClient(cachedAccessState: nil)

        #expect(MembershipController(configuration: configuration, client: active).hasAccess)
        #expect(MembershipController(configuration: configuration, client: inactive).accessState == .inactive)
        #expect(MembershipController(configuration: configuration, client: firstLaunch).accessState == .unresolved)
    }

    @Test("离线失败保留缓存状态或 unresolved")
    func offlineKeepsReliableState() async {
        let activeClient = FakeRevenueCatClient(
            cachedAccessState: .active(productID: "annual", memberSince: nil),
            refreshResult: .failure(.network)
        )
        let activeController = MembershipController(configuration: configuration, client: activeClient)
        await activeController.refreshAccessState()
        #expect(activeController.hasAccess)

        let firstLaunchClient = FakeRevenueCatClient(
            cachedAccessState: nil,
            refreshResult: .failure(.network)
        )
        let firstLaunchController = MembershipController(configuration: configuration, client: firstLaunchClient)
        await firstLaunchController.refreshAccessState()
        #expect(firstLaunchController.accessState == .unresolved)
    }

    @Test("明确的服务端状态会更新 active / inactive")
    func refreshedStateMapping() async {
        let client = FakeRevenueCatClient(refreshResult: .success(.inactive))
        let controller = MembershipController(configuration: configuration, client: client)
        await controller.refreshAccessState()
        #expect(controller.accessState == .inactive)

        client.refreshResult = .success(.active(productID: "annual", memberSince: nil))
        await controller.refreshAccessState()
        #expect(controller.hasAccess)
    }

    @Test("购买只使用返回权益，不额外刷新")
    func purchaseOutcomes() async {
        let client = FakeRevenueCatClient(
            productsResult: .success([.annual, .lifetime]),
            purchaseResult: .success(.active(productID: "annual", memberSince: nil))
        )
        let controller = MembershipController(configuration: configuration, client: client)
        await controller.loadProductsIfNeeded()

        #expect(await controller.purchase(planID: "annual") == .purchased)
        #expect(client.refreshCallCount == 0)
        #expect(controller.hasAccess)

        client.purchaseResult = .success(.inactive)
        #expect(await controller.purchase(planID: "annual") == .entitlementNotGranted)
        client.purchaseResult = .failure(.cancelled)
        #expect(await controller.purchase(planID: "annual") == .cancelled)
        client.purchaseResult = .failure(.network)
        #expect(await controller.purchase(planID: "annual") == .networkError)
    }

    @Test("恢复结果以目标 entitlement 为准")
    func restoreOutcomes() async {
        let client = FakeRevenueCatClient(restoreResult: .success(.active(productID: "life", memberSince: nil)))
        let controller = MembershipController(configuration: configuration, client: client)
        #expect(await controller.restore() == .restored)

        client.restoreResult = .success(.inactive)
        #expect(await controller.restore() == .noActiveEntitlement)
        client.restoreResult = .failure(.network)
        #expect(await controller.restore() == .networkError)
    }

    @Test("缺少单个套餐时保留可用套餐，默认套餐缺失回退首个")
    func missingSinglePlan() async {
        let client = FakeRevenueCatClient(productsResult: .success([.annual]))
        let controller = MembershipController(configuration: configuration, client: client)
        await controller.loadProductsIfNeeded()

        #expect(controller.products.map(\.id) == ["annual"])
        #expect(controller.selectedPlan?.id == "annual")
        #expect(!controller.productLoadFailed)
    }

    @Test("全部套餐缺失或加载失败进入空状态")
    func allPlansMissing() async {
        let emptyClient = FakeRevenueCatClient(productsResult: .success([]))
        let emptyController = MembershipController(configuration: configuration, client: emptyClient)
        await emptyController.loadProductsIfNeeded()
        #expect(emptyController.products.isEmpty)
        #expect(emptyController.productLoadFailed)

        let failedClient = FakeRevenueCatClient(productsResult: .failure(.network))
        let failedController = MembershipController(configuration: configuration, client: failedClient)
        await failedController.loadProductsIfNeeded()
        #expect(failedController.productLoadFailed)
    }
}

@MainActor
private final class FakeRevenueCatClient: RevenueCatClient {
    let appUserID = "test-user"
    let cachedAccessState: MembershipAccessState?
    var refreshResult: Result<MembershipAccessState, RevenueCatClientError>
    var productsResult: Result<[MembershipProduct], RevenueCatClientError>
    var purchaseResult: Result<MembershipAccessState, RevenueCatClientError>
    var restoreResult: Result<MembershipAccessState, RevenueCatClientError>
    var refreshCallCount = 0

    init(
        cachedAccessState: MembershipAccessState? = nil,
        refreshResult: Result<MembershipAccessState, RevenueCatClientError> = .success(.inactive),
        productsResult: Result<[MembershipProduct], RevenueCatClientError> = .success([]),
        purchaseResult: Result<MembershipAccessState, RevenueCatClientError> = .success(.inactive),
        restoreResult: Result<MembershipAccessState, RevenueCatClientError> = .success(.inactive)
    ) {
        self.cachedAccessState = cachedAccessState
        self.refreshResult = refreshResult
        self.productsResult = productsResult
        self.purchaseResult = purchaseResult
        self.restoreResult = restoreResult
    }

    func accessStateUpdates() -> AsyncStream<MembershipAccessState> {
        AsyncStream { _ in }
    }

    func refreshAccessState() async throws -> MembershipAccessState {
        refreshCallCount += 1
        return try refreshResult.get()
    }

    func loadProducts() async throws -> [MembershipProduct] {
        try productsResult.get()
    }

    func purchase(planID: String) async throws -> MembershipAccessState {
        try purchaseResult.get()
    }

    func restore() async throws -> MembershipAccessState {
        try restoreResult.get()
    }

    func presentCodeRedemptionSheet() {}

    #if DEBUG
    func resetAnonymousUserForDebug() async throws -> MembershipAccessState { .inactive }
    #endif
}

private extension MembershipProduct {
    static let annual = MembershipProduct(
        id: "annual",
        productIdentifier: "app.annual",
        storeTitle: "Annual",
        localizedPrice: "$19.99",
        price: 19.99,
        currencyCode: "USD",
        eligibleFreeTrialDays: 7
    )

    static let lifetime = MembershipProduct(
        id: "lifetime",
        productIdentifier: "app.lifetime",
        storeTitle: "Lifetime",
        localizedPrice: "$39.99",
        price: 39.99,
        currencyCode: "USD"
    )
}
