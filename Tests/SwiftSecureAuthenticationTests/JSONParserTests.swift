import Foundation
import XCTest
@testable import SwiftSecureAuthentication

final class JSONParserTests: XCTestCase {

    private let parser = JSONParser()

    func testValidLoginResponse() throws {

        let json = """
        {
            "accessToken": "sample-test-token"
        }
        """

        let data = Data(json.utf8)

        let response = try parser.decode(
            LoginResponse.self,
            from: data
        )

        XCTAssertEqual(
            response.accessToken,
            "sample-test-token"
        )
    }

    func testMissingAccessToken() {

        let data = Data("{}".utf8)

        XCTAssertThrowsError(
            try parser.decode(LoginResponse.self, from: data)
        ) { error in
            XCTAssertEqual(
                error as? AuthenticationError,
                AuthenticationError.decodingFailed
            )
        }
    }

    func testInvalidJSON() {

        let data = Data("invalid-json".utf8)

        XCTAssertThrowsError(
            try parser.decode(LoginResponse.self, from: data)
        ) { error in
            XCTAssertEqual(
                error as? AuthenticationError,
                AuthenticationError.decodingFailed
            )
        }
    }

    func testIncorrectTokenType() {

        let json = """
        {
            "accessToken": 12345
        }
        """

        let data = Data(json.utf8)

        XCTAssertThrowsError(
            try parser.decode(LoginResponse.self, from: data)
        ) { error in
            XCTAssertEqual(
                error as? AuthenticationError,
                AuthenticationError.decodingFailed
            )
        }
    }
}
