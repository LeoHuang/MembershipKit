import Foundation

/// 测试可替换的最薄 RevenueCat 边界；不会出现在 Package 公共 API 中。
@MainActor
protocol RevenueCatClient: AnyObject {
    var appUserID: String { get }
    var cachedAccessState: MembershipAccessState? { get }

    func accessStateUpdates() -> AsyncStream<MembershipAccessState>
    func refreshAccessState() async throws -> MembershipAccessState
    func loadProducts() async throws -> [MembershipProduct]
    /// 售价返回后再补充可选的划线价和试用资格。
    func loadProductDetails() async throws -> [MembershipProduct]
    func purchase(planID: String) async throws -> MembershipAccessState
    func restore() async throws -> MembershipAccessState
    func presentCodeRedemptionSheet()
    #if DEBUG
    func resetAnonymousUserForDebug() async throws -> MembershipAccessState
    #endif
}

enum RevenueCatClientError: Error, Equatable {
    case cancelled
    case productUnavailable
    case network
    case other
}
