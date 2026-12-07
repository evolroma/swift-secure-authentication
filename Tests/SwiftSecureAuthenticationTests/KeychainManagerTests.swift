import Foundation
import XCTest
@testable import SwiftSecureAuthentication

final class KeychainManagerTests: XCTestCase {

    private var manager: KeychainManager!
    private let account = "test-account"

    override func setUp() {
        super.setUp()

        manager = KeychainManager(
            service: "com.portfolio.tests.\(UUID().uuidString)"
        )
    }

    override func tearDownWithError() throws {
        defer { manager = nil }

        try manager.delete(for: account)
        try super.tearDownWithError()
    }

    func testSaveAndRetrieveToken() throws {

        try manager.save(
            "sample-token",
            for: account
        )

        let token = try manager.retrieve(for: account)

        XCTAssertEqual(token, "sample-token")
    }

    func testUpdateExistingToken() throws {

        try manager.save(
            "original-token",
            for: account
        )

        try manager.save(
            "updated-token",
            for: account
        )

        let token = try manager.retrieve(for: account)

        XCTAssertEqual(token, "updated-token")
    }

    func testDeleteToken() throws {

        try manager.save(
            "sample-token",
            for: account
        )

        try manager.delete(for: account)

        let token = try manager.retrieve(for: account)

        XCTAssertNil(token)
    }

    func testRetrieveNonexistentToken() throws {

        let token = try manager.retrieve(for: account)

        XCTAssertNil(token)
    }

    func testRejectEmptyToken() {

        XCTAssertThrowsError(
            try manager.save("", for: account)
        ) { error in

            XCTAssertEqual(
                error as? AuthenticationError,
                AuthenticationError.missingToken
            )
        }
    }

    func testDeleteNonexistentToken() throws {

        XCTAssertNoThrow(
            try manager.delete(for: account)
        )
    }
}
