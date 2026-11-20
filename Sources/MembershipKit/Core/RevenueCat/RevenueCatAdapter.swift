import Foundation
import RevenueCat

/// 唯一直接接触 RevenueCat SDK 的生产适配器。
@MainActor
final class RevenueCatAdapter: RevenueCatClient {
    private static var configuredSDKKey: String?

    private let configuration: MembershipConfiguration
    private var packagesByPlanID: [String: Package] = [:]
    private var restoreTask: Task<MembershipAccessState, Error>?

    init(configuration: MembershipConfiguration) {
        self.configuration = configuration
        configureIfNeeded()
    }

    var appUserID: String {
        Purchases.shared.appUserID
    }

    var cachedAccessState: MembershipAccessState? {
        Purchases.shared.cachedCustomerInfo.map(mapAccessState)
    }

    func accessStateUpdates() -> AsyncStream<MembershipAccessState> {
        AsyncStream { continuation in
            let task = Task { @MainActor [weak self] in
                guard let self else {
                    continuation.finish()
                    return
                }
                for await customerInfo in Purchases.shared.customerInfoStream {
                    continuation.yield(mapAccessState(customerInfo))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func refreshAccessState() async throws -> MembershipAccessState {
        do {
            let info = try await Purchases.shared.customerInfo(fetchPolicy: .fetchCurrent)
            return mapAccessState(info)
        } catch {
            throw mapError(error, stage: "customerInfo.sdk")
        }
    }

    /// Offering 返回后立即交付可购买的套餐和真实售价，不等待原价与试用资格。
    func loadProducts() async throws -> [MembershipProduct] {
        do {
            let offerings = try await Purchases.shared.offerings()
            // 超时后旧请求可能才返回，不能再覆盖新一轮加载的套餐缓存。
            try Task.checkCancellation()
            let offering: Offering?
            if let offeringIdentifier = configuration.offeringIdentifier {
                offering = offerings.offering(identifier: offeringIdentifier)
            } else {
                offering = offerings.current
            }

            guard let offering else { throw RevenueCatClientError.productUnavailable }

            let matches: [(MembershipPlanConfiguration, Package)] = configuration.plans.compactMap { plan in
                guard let package = offering.availablePackages.first(where: {
                    $0.identifier == plan.packageIdentifier
                }) else { return nil }
                return (plan, package)
            }
            packagesByPlanID = Dictionary(uniqueKeysWithValues: matches.map { ($0.0.id, $0.1) })

            guard !matches.isEmpty else { throw RevenueCatClientError.productUnavailable }
            MembershipDiagnostics.record("offerings", "matchedPlans=\(matches.count)/\(configuration.plans.count)")

            return matches.map { plan, package in
                makeProduct(
                    plan: plan,
                    package: package,
                    referenceProduct: nil,
                    eligibility: nil
                )
            }
        } catch let error as RevenueCatClientError {
            throw error
        } catch {
            throw mapError(error, stage: "offerings.sdk")
        }
    }

    /// 两项非必要查询并发进行，各自最多等待 8 秒；任何一项失败都不阻止售价展示。
    func loadProductDetails() async throws -> [MembershipProduct] {
        let matches = configuration.plans.compactMap { plan -> (MembershipPlanConfiguration, Package)? in
            packagesByPlanID[plan.id].map { (plan, $0) }
        }
        let referenceIDs = matches.compactMap(\.0.referenceProductIdentifier)
        let productIDs = matches.map { $0.1.storeProduct.productIdentifier }
        async let references = MembershipRequest.run("referenceProducts", timeout: .seconds(8)) {
            referenceIDs.isEmpty ? [] : await Purchases.shared.products(referenceIDs)
        }
        async let trialEligibility = MembershipRequest.run("trialEligibility", timeout: .seconds(8)) {
            await Purchases.shared.checkTrialOrIntroDiscountEligibility(productIdentifiers: productIDs)
        }
        let referenceProducts = (try? await references) ?? []
        let eligibility = (try? await trialEligibility) ?? [:]
        try Task.checkCancellation()
        MembershipDiagnostics.record("productDetails", "references=\(referenceProducts.count)/\(referenceIDs.count) eligibility=\(eligibility.count)/\(productIDs.count)")
        let referencesByID = Dictionary(uniqueKeysWithValues: referenceProducts.map {
            ($0.productIdentifier, $0)
        })
        return matches.map { plan, package in
            makeProduct(
                plan: plan,
                package: package,
                referenceProduct: plan.referenceProductIdentifier.flatMap { referencesByID[$0] },
                eligibility: eligibility[package.storeProduct.productIdentifier]?.status
            )
        }
    }

    func purchase(planID: String) async throws -> MembershipAccessState {
        guard let package = packagesByPlanID[planID] else {
            throw RevenueCatClientError.productUnavailable
        }

        do {
            let result = try await Purchases.shared.purchase(package: package)
            if result.userCancelled { throw RevenueCatClientError.cancelled }
            return mapAccessState(result.customerInfo)
        } catch let error as RevenueCatClientError {
            throw error
        } catch {
            throw mapError(error, stage: "purchase.sdk")
        }
    }

    func restore() async throws -> MembershipAccessState {
        // 界面超时不代表 Apple 已结束恢复；重试复用仍在进行的请求，避免重叠恢复。
        if let restoreTask { return try await restoreTask.value }
        let task = Task { @MainActor in
            defer { restoreTask = nil }
            do {
                return mapAccessState(try await Purchases.shared.restorePurchases())
            } catch {
                throw mapError(error, stage: "restore.sdk")
            }
        }
        restoreTask = task
        return try await task.value
    }

    func presentCodeRedemptionSheet() {
        Purchases.shared.presentCodeRedemptionSheet()
    }

    #if DEBUG
    func resetAnonymousUserForDebug() async throws -> MembershipAccessState {
        packagesByPlanID = [:]
        Purchases.shared.invalidateCustomerInfoCache()
        do {
            if Purchases.shared.isAnonymous {
                _ = try await Purchases.shared.logIn("membership_debug_bridge_\(UUID().uuidString)")
            }
            let info = try await Purchases.shared.logOut()
            Purchases.shared.invalidateCustomerInfoCache()
            return mapAccessState(info)
        } catch {
            throw mapError(error, stage: "resetUser.sdk")
        }
    }
    #endif

    private func configureIfNeeded() {
        if let configuredSDKKey = Self.configuredSDKKey {
            precondition(
                configuredSDKKey == configuration.publicSDKKey,
                "同一 App 进程不能用不同 RevenueCat SDK Key 创建 MembershipController"
            )
            return
        }

        #if DEBUG
        Purchases.logLevel = .debug
        #endif
        // 官方大陆等地区备用 API 必须在 configure 之前设置。
        Purchases.proxyURL = MembershipDiagnostics.apiURL
        Purchases.configure(withAPIKey: configuration.publicSDKKey)
        MembershipDiagnostics.record("configure", "sdk=\(Purchases.frameworkVersion)")
        Self.configuredSDKKey = configuration.publicSDKKey
    }

    private func mapAccessState(_ customerInfo: CustomerInfo) -> MembershipAccessState {
        guard
            let entitlement = customerInfo.entitlements[configuration.entitlementIdentifier],
            entitlement.isActive
        else {
            return .inactive
        }
        return .active(
            productID: entitlement.productIdentifier,
            memberSince: entitlement.originalPurchaseDate
        )
    }

    private func makeProduct(
        plan: MembershipPlanConfiguration,
        package: Package,
        referenceProduct: StoreProduct?,
        eligibility: IntroEligibilityStatus?
    ) -> MembershipProduct {
        let storeProduct = package.storeProduct
        let reference = referenceProduct.flatMap {
            MembershipPriceCalculator.result(
                currentPrice: storeProduct.price,
                currentCurrencyCode: storeProduct.currencyCode,
                referencePrice: $0.price,
                referenceCurrencyCode: $0.currencyCode,
                localizedReferencePrice: $0.localizedPriceString
            )
        }

        return MembershipProduct(
            id: plan.id,
            productIdentifier: storeProduct.productIdentifier,
            storeTitle: storeProduct.localizedTitle,
            localizedPrice: storeProduct.localizedPriceString,
            price: storeProduct.price,
            currencyCode: storeProduct.currencyCode,
            localizedReferencePrice: reference?.localizedReferencePrice,
            referencePrice: reference?.referencePrice,
            discountPercentage: reference?.discountPercentage,
            eligibleFreeTrialDays: freeTrialDays(
                from: storeProduct,
                eligibility: eligibility
            )
        )
    }

    /// 只有 RevenueCat 明确确认 eligible，且优惠确为免费试用时才返回天数。
    private func freeTrialDays(
        from product: StoreProduct,
        eligibility: IntroEligibilityStatus?
    ) -> Int? {
        guard let discount = product.introductoryDiscount else { return nil }
        let mappedEligibility: MembershipTrialEligibility
        switch eligibility {
        case .eligible: mappedEligibility = .eligible
        case .ineligible, .noIntroOfferExists: mappedEligibility = .ineligible
        case .unknown, nil: mappedEligibility = .unknown
        @unknown default: mappedEligibility = .unknown
        }

        let daysPerUnit: Int?
        switch discount.subscriptionPeriod.unit {
        case .day: daysPerUnit = 1
        case .week: daysPerUnit = 7
        case .month: daysPerUnit = 30
        case .year: daysPerUnit = 365
        @unknown default: daysPerUnit = nil
        }

        return MembershipTrialCalculator.freeTrialDays(
            eligibility: mappedEligibility,
            isFreeTrial: discount.paymentMode == .freeTrial,
            periodValue: discount.subscriptionPeriod.value,
            numberOfPeriods: discount.numberOfPeriods,
            daysPerUnit: daysPerUnit
        )
    }

    private func mapError(_ error: Error, stage: String) -> RevenueCatClientError {
        MembershipDiagnostics.record(stage, "failed", error: error)
        switch (error as NSError).asErrorCode {
        case .purchaseCancelledError:
            return .cancelled
        case .networkError, .offlineConnectionError, .productRequestTimedOut:
            return .network
        case .productNotAvailableForPurchaseError:
            return .productUnavailable
        default:
            return .other
        }
    }
}
