//
//  AppModelTests.swift
//  ClaudeMeterTests
//
//  Created by Edd on 2026-01-09.
//

import XCTest
@testable import ClaudeMeter

// Tests for per-account behavior now live on AccountModel.
@MainActor
final class AppModelTests: XCTestCase {
    func test_bootstrap_withoutSessionKey_showsSetupState() async {
        let usageService = UsageServiceStub(fetchUsageResult: .failure(TestError(message: TestConstants.unexpectedErrorMessage)))
        let notificationService = NotificationServiceSpy()
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        try? await keychainRepository.delete(account: "account_1")

        await accountModel.bootstrap()

        XCTAssertTrue(accountModel.isReady)
        XCTAssertFalse(accountModel.isSetupComplete)
        XCTAssertNil(accountModel.usageData)
        XCTAssertNil(accountModel.errorMessage)
    }

    func test_userWithSessionKey_seesUsageAfterLaunch() async {
        let expectedUsage = makeUsageData(percentage: TestConstants.sessionPercentage)
        let usageService = UsageServiceStub(fetchUsageResult: .success(expectedUsage))
        let notificationService = NotificationServiceSpy()
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        try? await keychainRepository.save(
            sessionKey: TestConstants.sessionKeyValue,
            account: "account_1"
        )

        await accountModel.bootstrap()

        XCTAssertTrue(accountModel.isReady)
        XCTAssertTrue(accountModel.isSetupComplete)
        XCTAssertEqual(accountModel.usageData, expectedUsage)
        XCTAssertNil(accountModel.errorMessage)
        XCTAssertEqual(notificationService.lastEvaluatedUsageData, expectedUsage)
    }

    func test_userWithSessionKey_seesErrorWhenUsageFailsAfterLaunch() async {
        let failure = TestError(message: TestConstants.fetchFailureMessage)
        let usageService = UsageServiceStub(fetchUsageResult: .failure(failure))
        let notificationService = NotificationServiceSpy()
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        try? await keychainRepository.save(
            sessionKey: TestConstants.sessionKeyValue,
            account: "account_1"
        )

        await accountModel.bootstrap()

        XCTAssertTrue(accountModel.isReady)
        XCTAssertTrue(accountModel.isSetupComplete)
        XCTAssertNil(accountModel.usageData)
        XCTAssertEqual(accountModel.errorMessage, failure.localizedDescription)
        XCTAssertNil(notificationService.lastEvaluatedUsageData)
    }

    func test_refreshingUsage_showsLatestUsageAndClearsError() async {
        let expectedUsage = makeUsageData(percentage: TestConstants.sessionPercentage)
        let usageService = UsageServiceStub(fetchUsageResult: .success(expectedUsage))
        let notificationService = NotificationServiceSpy()
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        accountModel.isSetupComplete = true
        accountModel.errorMessage = TestConstants.previousErrorMessage

        await accountModel.refreshUsage(forceRefresh: true)

        XCTAssertEqual(accountModel.usageData, expectedUsage)
        XCTAssertNil(accountModel.errorMessage)
        XCTAssertFalse(accountModel.isRefreshing)
        XCTAssertFalse(accountModel.isLoading)
        XCTAssertEqual(notificationService.lastEvaluatedUsageData, expectedUsage)
    }

    func test_refreshingUsage_showsErrorWhenFetchFails() async {
        let failure = TestError(message: TestConstants.fetchFailureMessage)
        let usageService = UsageServiceStub(fetchUsageResult: .failure(failure))
        let notificationService = NotificationServiceSpy()
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        accountModel.isSetupComplete = true

        await accountModel.refreshUsage(forceRefresh: false)

        XCTAssertNil(accountModel.usageData)
        XCTAssertEqual(accountModel.errorMessage, failure.localizedDescription)
        XCTAssertFalse(accountModel.isRefreshing)
        XCTAssertFalse(accountModel.isLoading)
        XCTAssertNil(notificationService.lastEvaluatedUsageData)
    }

    func test_refreshingUsage_hidesUsageWhenSetupIncomplete() async {
        let usageService = UsageServiceStub(fetchUsageResult: .failure(TestError(message: TestConstants.unexpectedErrorMessage)))
        let notificationService = NotificationServiceSpy()
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        accountModel.isSetupComplete = false
        accountModel.usageData = makeUsageData(percentage: TestConstants.cachedPercentage)

        await accountModel.refreshUsage(forceRefresh: false)

        XCTAssertNil(accountModel.usageData)
        XCTAssertNil(notificationService.lastEvaluatedUsageData)
    }

    func test_userWithInvalidSessionKey_staysInSetup() async throws {
        let usageService = UsageServiceStub(
            fetchUsageResult: .failure(TestError(message: TestConstants.unexpectedErrorMessage)),
            isSessionKeyValid: false
        )
        let notificationService = NotificationServiceSpy()
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        let result = try await accountModel.validateAndSaveSessionKey(TestConstants.sessionKeyValue)

        XCTAssertFalse(result)
        XCTAssertFalse(accountModel.isSetupComplete)
        XCTAssertTrue(accountModel.config.isFirstLaunch)
        XCTAssertNil(accountModel.config.cachedOrganizationId)
        XCTAssertNil(accountModel.usageData)
    }

    func test_userWithValidSessionKey_entersUsageAndLoadsData() async throws {
        let expectedUsage = makeUsageData(percentage: TestConstants.sessionPercentage)
        let organization = Organization(
            id: 1,
            uuid: TestConstants.organizationUUIDString,
            name: "Test Org"
        )
        let usageService = UsageServiceStub(
            fetchUsageResult: .success(expectedUsage),
            organizations: [organization],
            isSessionKeyValid: true
        )
        let notificationService = NotificationServiceSpy()
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        let result = try await accountModel.validateAndSaveSessionKey(TestConstants.sessionKeyValue)

        XCTAssertTrue(result)
        XCTAssertTrue(accountModel.isSetupComplete)
        XCTAssertFalse(accountModel.config.isFirstLaunch)
        XCTAssertEqual(
            accountModel.config.cachedOrganizationId,
            UUID(uuidString: TestConstants.organizationUUIDString)
        )
        XCTAssertEqual(accountModel.usageData, expectedUsage)
    }

    func test_userWithValidSessionKeyWithoutOrganization_staysInSetup() async {
        let usageService = UsageServiceStub(
            fetchUsageResult: .failure(TestError(message: TestConstants.unexpectedErrorMessage)),
            organizations: [],
            isSessionKeyValid: true
        )
        let notificationService = NotificationServiceSpy()
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        do {
            _ = try await accountModel.validateAndSaveSessionKey(TestConstants.sessionKeyValue)
            XCTFail("Expected organizationNotFound to be thrown")
        } catch AppError.organizationNotFound {
            XCTAssertFalse(accountModel.isSetupComplete)
            XCTAssertNil(accountModel.usageData)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func test_userClearsSession_returnsToSetupState() async throws {
        let usageService = UsageServiceStub(fetchUsageResult: .failure(TestError(message: TestConstants.unexpectedErrorMessage)))
        let notificationService = NotificationServiceSpy()
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        accountModel.isSetupComplete = true
        accountModel.usageData = makeUsageData(percentage: TestConstants.cachedPercentage)
        accountModel.errorMessage = TestConstants.fetchFailureMessage

        accountModel.config.cachedOrganizationId = UUID(uuidString: TestConstants.organizationUUIDString)
        accountModel.config.isFirstLaunch = false

        try await accountModel.clearSessionKey()

        XCTAssertFalse(accountModel.isSetupComplete)
        XCTAssertNil(accountModel.usageData)
        XCTAssertNil(accountModel.errorMessage)
        XCTAssertNil(accountModel.config.cachedOrganizationId)
        XCTAssertTrue(accountModel.config.isFirstLaunch)
    }

    func test_userWithNotificationPermission_doesNotSeePermissionPrompt() async {
        let usageService = UsageServiceStub(fetchUsageResult: .failure(TestError(message: TestConstants.unexpectedErrorMessage)))
        let notificationService = NotificationServiceSpy()
        notificationService.hasPermission = true
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        await accountModel.requestNotificationPermissionIfNeeded()

        XCTAssertEqual(notificationService.requestAuthorizationCallCount, 0)
    }

    func test_userWithoutNotificationPermission_isPromptedForPermission() async {
        let usageService = UsageServiceStub(fetchUsageResult: .failure(TestError(message: TestConstants.unexpectedErrorMessage)))
        let notificationService = NotificationServiceSpy()
        notificationService.hasPermission = false
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        await accountModel.requestNotificationPermissionIfNeeded()

        XCTAssertEqual(notificationService.requestAuthorizationCallCount, 1)
    }

    func test_userSendsTestNotification_triggersNotificationService() async throws {
        let usageService = UsageServiceStub(fetchUsageResult: .failure(TestError(message: TestConstants.unexpectedErrorMessage)))
        let notificationService = NotificationServiceSpy()
        let keychainRepository = KeychainRepositoryFake()

        let accountModel = AccountModel(
            config: .makeDefault(label: "Account 1"),
            keychainAccountName: "account_1",
            keychainRepository: keychainRepository,
            usageService: usageService,
            notificationService: notificationService
        )

        try await accountModel.sendTestNotification()

        XCTAssertEqual(notificationService.sentThresholdType, .warning)
        XCTAssertEqual(notificationService.sentThresholdPercentage, 85.0)
    }
}

// MARK: - Helpers

private func makeUsageData(percentage: Double) -> UsageData {
    let resetDate = Date().addingTimeInterval(TestConstants.oneHourInterval)
    let sessionUsage = UsageLimit(utilization: percentage, resetAt: resetDate)
    let weeklyUsage = UsageLimit(utilization: TestConstants.weeklyPercentage, resetAt: resetDate)

    return UsageData(
        sessionUsage: sessionUsage,
        weeklyUsage: weeklyUsage,
        sonnetUsage: nil,
        lastUpdated: Date()
    )
}
