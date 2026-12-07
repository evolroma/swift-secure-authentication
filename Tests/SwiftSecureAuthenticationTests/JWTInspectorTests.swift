import Foundation
import XCTest
@testable import SwiftSecureAuthentication

final class JWTInspectorTests: XCTestCase {

    private let inspector = JWTInspector()

    private let referenceDate = Date(
        timeIntervalSince1970: 1_800_000_000
    )

    private func makeToken(payload: String) -> String {
        let encoded = Data(payload.utf8)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        return "eyJhbGciOiJIUzI1NiJ9.\(encoded).signature"
    }

    func testUnexpiredToken() throws {
        let token = makeToken(
            payload: #"{"exp":1800003600}"#
        )

        XCTAssertFalse(
            try inspector.isExpired(token, at: referenceDate)
        )
    }

    func testExpiredToken() throws {
        let token = makeToken(
            payload: #"{"exp":1799996400}"#
        )

        XCTAssertTrue(
            try inspector.isExpired(token, at: referenceDate)
        )
    }

    func testExpirationBoundary() throws {
        let token = makeToken(
            payload: #"{"exp":1800000000}"#
        )

        XCTAssertTrue(
            try inspector.isExpired(token, at: referenceDate)
        )
    }

    func testMalformedToken() {
        XCTAssertThrowsError(
            try inspector.expirationDate(from: "invalid-token")
        ) { error in
            XCTAssertEqual(
                error as? JWTInspectionError,
                .malformedToken
            )
        }
    }

    func testMissingExpiration() {
        let token = makeToken(
            payload: #"{"sub":"test-user"}"#
        )

        XCTAssertThrowsError(
            try inspector.expirationDate(from: token)
        ) { error in
            XCTAssertEqual(
                error as? JWTInspectionError,
                .missingExpiration
            )
        }
    }

    func testInvalidPayload() {
        let token = makeToken(payload: "invalid-json")

        XCTAssertThrowsError(
            try inspector.expirationDate(from: token)
        ) { error in
            XCTAssertEqual(
                error as? JWTInspectionError,
                .invalidPayload
            )
        }
    }
}
