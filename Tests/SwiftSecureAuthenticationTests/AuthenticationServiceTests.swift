
import Foundation
import XCTest
@testable import SwiftSecureAuthentication

private final class AuthenticationMockStorage: TokenStorage {

    private var tokens: [String: String] = [:]

    func save(_ token: String, for account: String) throws {
        tokens[account] = token
    }

    func retrieve(for account: String) throws -> String? {
        tokens[account]
    }

    func delete(for account: String) throws {
        tokens.removeValue(forKey: account)
    }
}

private final class AuthenticationMockURLProtocol: URLProtocol {

    static func makeToken(expiration: TimeInterval) -> String {

        func base64URL(_ data: Data) -> String {
            data.base64EncodedString()
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        }

        let header = Data(
            #"{"alg":"HS256","typ":"JWT"}"#.utf8
        )

        let payload = Data(
            "{\"exp\":\(expiration)}".utf8
        )

        return "\(base64URL(header)).\(base64URL(payload)).\(base64URL(Data("mock-signature".utf8)))"
    }

    override class func canInit(
        with request: URLRequest
    ) -> Bool {
        true
    }

    override class func canonicalRequest(
        for request: URLRequest
    ) -> URLRequest {
        request
    }

    override func startLoading() {

        guard let url = request.url else {
            client?.urlProtocol(
                self,
                didFailWithError: URLError(.badURL)
            )
            return
        }

        var statusCode = 200
        let data: Data

        switch url.lastPathComponent {

        case "success":

            let token = Self.makeToken(
                expiration: 4_102_444_800
            )

            data = Data(
                "{\"accessToken\":\"\(token)\"}".utf8
            )

        case "expired":

            let token = Self.makeToken(expiration: 1)

            data = Data(
                "{\"accessToken\":\"\(token)\"}".utf8
            )

        case "unauthorized":

            statusCode = 401
            data = Data(#"{"message":"Unauthorized"}"#.utf8)

        case "malformed":

            data = Data("invalid JSON".utf8)

        case "missing-token":

            data = Data(#"{"message":"success"}"#.utf8)

        case "empty-token":

            data = Data(#"{"accessToken":""}"#.utf8)

        default:

            statusCode = 500
            data = Data()
        }

        let response = HTTPURLResponse(
            url: url,
            statusCode: statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: [
                "Content-Type": "application/json"
            ]
        )!

        client?.urlProtocol(
            self,
            didReceive: response,
            cacheStoragePolicy: .notAllowed
        )

        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

final class AuthenticationServiceTests: XCTestCase {

    private var session: URLSession!
    private var storage: AuthenticationMockStorage!
    private var service: AuthenticationService!

    override func setUp() {
        super.setUp()

        let configuration = URLSessionConfiguration.ephemeral

        configuration.protocolClasses = [
            AuthenticationMockURLProtocol.self
        ]

        session = URLSession(configuration: configuration)
        storage = AuthenticationMockStorage()

        service = AuthenticationService(
            networkClient: NetworkClient(session: session),
            sessionManager: SessionManager(storage: storage)
        )
    }

    override func tearDown() {

        session.invalidateAndCancel()

        service = nil
        storage = nil
        session = nil

        super.tearDown()
    }

    private func endpoint(_ path: String) -> URL {
        URL(string: "https://example.invalid/\(path)")!
    }

    private func assertLoginError(
        path: String,
        expected: AuthenticationError
    ) async throws {

        do {
            _ = try await service.login(
                email: "test@example.invalid",
                password: "test-password",
                endpoint: endpoint(path)
            )

            XCTFail("Expected \(expected)")

        } catch {
            XCTAssertEqual(
                error as? AuthenticationError,
                expected
            )
        }

        XCTAssertNil(
            try storage.retrieve(for: "accessToken")
        )
    }

    func testSuccessfulLogin() async throws {

        let state = try await service.login(
            email: "test@example.invalid",
            password: "test-password",
            endpoint: endpoint("success")
        )

        XCTAssertEqual(state, .locallyRestorable)

        XCTAssertEqual(
            try storage.retrieve(for: "accessToken"),
            AuthenticationMockURLProtocol.makeToken(
                expiration: 4_102_444_800
            )
        )
    }

    func testEmptyCredentials() async {

        do {
            _ = try await service.login(
                email: "",
                password: "",
                endpoint: endpoint("success")
            )

            XCTFail("Expected invalid credentials")

        } catch {
            XCTAssertEqual(
                error as? AuthenticationError,
                .invalidCredentials
            )
        }
    }

    func testInsecureEndpoint() async {

        do {
            _ = try await service.login(
                email: "test@example.invalid",
                password: "test-password",
                endpoint: URL(
                    string: "http://example.invalid/success"
                )!
            )

            XCTFail("Expected insecure endpoint rejection")

        } catch {
            XCTAssertEqual(
                error as? AuthenticationError,
                .invalidResponse
            )
        }
    }

    func testExpiredToken() async throws {
        try await assertLoginError(
            path: "expired",
            expected: .expiredToken
        )
    }

    func testUnauthorizedResponse() async throws {
        try await assertLoginError(
            path: "unauthorized",
            expected: .unauthorized
        )
    }

    func testMalformedJSON() async throws {
        try await assertLoginError(
            path: "malformed",
            expected: .decodingFailed
        )
    }

    func testMissingToken() async throws {
        try await assertLoginError(
            path: "missing-token",
            expected: .decodingFailed
        )
    }

    func testEmptyToken() async throws {
        try await assertLoginError(
            path: "empty-token",
            expected: .missingToken
        )
    }

    func testSessionRestoration() async throws {

        _ = try await service.login(
            email: "test@example.invalid",
            password: "test-password",
            endpoint: endpoint("success")
        )

        XCTAssertEqual(
            try service.restoreSession(),
            .locallyRestorable
        )
    }

    func testLogout() async throws {

        _ = try await service.login(
            email: "test@example.invalid",
            password: "test-password",
            endpoint: endpoint("success")
        )

        try service.logout()

        XCTAssertEqual(
            try service.restoreSession(),
            .unauthenticated
        )

        XCTAssertNil(
            try storage.retrieve(for: "accessToken")
        )
    }
}
