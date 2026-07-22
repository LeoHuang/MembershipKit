import Foundation
import RevenueCat

/// 唯一直接接触 RevenueCat SDK 的生产适配器。
@MainActor
final class RevenueCatAdapter: RevenueCatClient {
    private static var configuredSDKKey: String?

    private let configuration: MembershipConfiguration
    private var packagesByPlanID: [String: Package] = [:]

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
            throw mapError(error)
        }
    }

    func loadProducts() async throws -> [MembershipProduct] {
        do {
            let offerings = try await Purchases.shared.offerings()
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

            let referenceIDs = matches.compactMap(\.0.referenceProductIdentifier)
            let referenceProducts: [StoreProduct]
            do {
                referenceProducts = referenceIDs.isEmpty
                    ? []
                    : await Purchases.shared.products(referenceIDs)
            }
            let referencesByID = Dictionary(uniqueKeysWithValues: referenceProducts.map {
                ($0.productIdentifier, $0)
            })

            let productIDs = matches.map { $0.1.storeProduct.productIdentifier }
            let eligibility = await Purchases.shared.checkTrialOrIntroDiscountEligibility(
                productIdentifiers: productIDs
            )

            return matches.map { plan, package in
                makeProduct(
                    plan: plan,
                    package: package,
                    referenceProduct: plan.referenceProductIdentifier.flatMap { referencesByID[$0] },
                    eligibility: eligibility[package.storeProduct.productIdentifier]?.status
                )
            }
        } catch let error as RevenueCatClientError {
            throw error
        } catch {
            throw mapError(error)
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
            throw mapError(error)
        }
    }

    func restore() async throws -> MembershipAccessState {
        do {
            return mapAccessState(try await Purchases.shared.restorePurchases())
        } catch {
            throw mapError(error)
        }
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
            throw mapError(error)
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
        Purchases.configure(withAPIKey: configuration.publicSDKKey)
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

    private func mapError(_ error: Error) -> RevenueCatClientError {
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
