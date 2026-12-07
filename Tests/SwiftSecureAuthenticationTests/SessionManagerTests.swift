import Foundation
import XCTest
@testable import SwiftSecureAuthentication

final class MockTokenStorage: TokenStorage {

    private var tokens: [String: String] = [:]

    var shouldFail = false

    func save(_ token: String, for account: String) throws {
        if shouldFail {
            throw AuthenticationError.secureStorageFailure
        }

        tokens[account] = token
    }

    func retrieve(for account: String) throws -> String? {
        if shouldFail {
            throw AuthenticationError.secureStorageFailure
        }

        return tokens[account]
    }

    func delete(for account: String) throws {
        if shouldFail {
            throw AuthenticationError.secureStorageFailure
        }

        tokens.removeValue(forKey: account)
    }
}

final class SessionManagerTests: XCTestCase {

    private var storage: MockTokenStorage!
    private var manager: SessionManager!

    private let referenceDate = Date(
        timeIntervalSince1970: 1_800_000_000
    )

    override func setUp() {
        super.setUp()

        storage = MockTokenStorage()
        manager = SessionManager(storage: storage)
    }

    private func makeToken(expiration: Double) -> String {
        let payload = "{\"exp\":\(expiration)}"

        let encoded = Data(payload.utf8)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        return "eyJhbGciOiJIUzI1NiJ9.\(encoded).signature"
    }

    func testNoStoredSession() throws {
        XCTAssertEqual(
            try manager.restoreSession(at: referenceDate),
            .unauthenticated
        )
    }

    func testSaveAndRestoreSession() throws {
        let token = makeToken(expiration: 1_800_003_600)

        try manager.saveSession(
            token: token,
            at: referenceDate
        )

        XCTAssertEqual(
            try manager.restoreSession(at: referenceDate),
            .locallyRestorable
        )

        XCTAssertEqual(
            try storage.retrieve(for: "accessToken"),
            token
        )
    }

    func testExpiredSessionIsCleared() throws {
        let token = makeToken(expiration: 1_799_996_400)

        try storage.save(token, for: "accessToken")

        XCTAssertEqual(
            try manager.restoreSession(at: referenceDate),
            .unauthenticated
        )

        XCTAssertNil(
            try storage.retrieve(for: "accessToken")
        )
    }

    func testMalformedSessionIsCleared() throws {
        try storage.save(
            "invalid-token",
            for: "accessToken"
        )

        XCTAssertEqual(
            try manager.restoreSession(at: referenceDate),
            .unauthenticated
        )

        XCTAssertNil(
            try storage.retrieve(for: "accessToken")
        )
    }

    func testLogoutClearsSession() throws {
        let token = makeToken(expiration: 1_800_003_600)

        try manager.saveSession(
            token: token,
            at: referenceDate
        )

        try manager.clearSession()

        XCTAssertNil(
            try storage.retrieve(for: "accessToken")
        )
    }

    func testStorageFailurePropagates() {
        storage.shouldFail = true

        XCTAssertThrowsError(
            try manager.restoreSession(at: referenceDate)
        ) { error in
            XCTAssertEqual(
                error as? AuthenticationError,
                .secureStorageFailure
            )
        }
    }

    func testRejectExpiredToken() {
        let token = makeToken(expiration: 1_799_996_400)

        XCTAssertThrowsError(
            try manager.saveSession(
                token: token,
                at: referenceDate
            )
        ) { error in
            XCTAssertEqual(
                error as? AuthenticationError,
                .expiredToken
            )
        }

        XCTAssertNil(
            try storage.retrieve(for: "accessToken")
        )
    }

    func testRejectEmptyToken() {
        XCTAssertThrowsError(
            try manager.saveSession(
                token: "",
                at: referenceDate
            )
        ) { error in
            XCTAssertEqual(
                error as? AuthenticationError,
                .missingToken
            )
        }
    }
}
