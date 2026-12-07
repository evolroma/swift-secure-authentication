
import Foundation
import XCTest
@testable import SwiftSecureAuthentication

// MARK: - Mock Network Protocol

private final class MockNetworkURLProtocol: URLProtocol {

    override class func canInit(
        with request: URLRequest
    ) -> Bool {
        return true
    }

    override class func canonicalRequest(
        for request: URLRequest
    ) -> URLRequest {
        return request
    }

    override func startLoading() {

        guard let url = request.url else {
            client?.urlProtocol(
                self,
                didFailWithError: URLError(.badURL)
            )
            return
        }

        switch url.lastPathComponent {

        case "redirect":

            let response = HTTPURLResponse(
                url: url,
                statusCode: 307,
                httpVersion: "HTTP/1.1",
                headerFields: [
                    "Location": "https://example.invalid/200"
                ]
            )!

            client?.urlProtocol(
                self,
                didReceive: response,
                cacheStoragePolicy: .notAllowed
            )

            client?.urlProtocolDidFinishLoading(self)

        case "offline":

            client?.urlProtocol(
                self,
                didFailWithError:
                    URLError(.notConnectedToInternet)
            )

        case "cancelled":

            client?.urlProtocol(
                self,
                didFailWithError: URLError(.cancelled)
            )

        case "non-http":

            let response = URLResponse(
                url: url,
                mimeType: nil,
                expectedContentLength: 0,
                textEncodingName: nil
            )

            client?.urlProtocol(
                self,
                didReceive: response,
                cacheStoragePolicy: .notAllowed
            )

            client?.urlProtocolDidFinishLoading(self)

        default:

            let statusCode =
                Int(url.lastPathComponent) ?? 500

            let response = HTTPURLResponse(
                url: url,
                statusCode: statusCode,
                httpVersion: "HTTP/1.1",
                headerFields: [
                    "Content-Type": "application/json"
                ]
            )!

            let data = Data(
                #"{"message":"success"}"#.utf8
            )

            client?.urlProtocol(
                self,
                didReceive: response,
                cacheStoragePolicy: .notAllowed
            )

            client?.urlProtocol(self, didLoad: data)

            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}
}

// MARK: - Network Client Tests

final class NetworkClientTests: XCTestCase {

    private var session: URLSession!
    private var networkClient: NetworkClient!

    override func setUp() {
        super.setUp()

        let configuration =
            URLSessionConfiguration.ephemeral

        configuration.protocolClasses = [
            MockNetworkURLProtocol.self
        ]

        configuration.timeoutIntervalForRequest = 5
        configuration.timeoutIntervalForResource = 10

        session = URLSession(
            configuration: configuration
        )

        networkClient = NetworkClient(
            session: session
        )
    }

    override func tearDown() {

        session.invalidateAndCancel()
        networkClient = nil
        session = nil

        super.tearDown()
    }

    // MARK: - Helpers

    private func makeRequest(
        _ path: String
    ) -> URLRequest {

        URLRequest(
            url: URL(
                string: "https://example.invalid/\(path)"
            )!
        )
    }

    private func assertAuthenticationError(
        path: String,
        expected: AuthenticationError
    ) async {

        do {
            _ = try await networkClient.request(
                makeRequest(path)
            )

            XCTFail("Expected \(expected)")

        } catch {
            XCTAssertEqual(
                error as? AuthenticationError,
                expected
            )
        }
    }

    private func assertRejectedRequest(
        _ request: URLRequest
    ) async {

        do {
            _ = try await networkClient.request(request)

            XCTFail("Expected invalidResponse")

        } catch {
            XCTAssertEqual(
                error as? AuthenticationError,
                .invalidResponse
            )
        }
    }

    // MARK: - Successful Responses

    func testSuccessfulResponse() async throws {

        let data = try await networkClient.request(
            makeRequest("200")
        )

        XCTAssertEqual(
            data,
            Data(#"{"message":"success"}"#.utf8)
        )
    }

    func testCreatedResponse() async throws {

        let data = try await networkClient.request(
            makeRequest("201")
        )

        XCTAssertEqual(
            data,
            Data(#"{"message":"success"}"#.utf8)
        )
    }

    // MARK: - HTTP Error Handling

    func testUnauthorizedResponse() async {

        await assertAuthenticationError(
            path: "401",
            expected: .unauthorized
        )
    }

    func testForbiddenResponse() async {

        await assertAuthenticationError(
            path: "403",
            expected: .invalidResponse
        )
    }

    func testServerError() async {

        await assertAuthenticationError(
            path: "500",
            expected: .invalidResponse
        )
    }

    func testNonHTTPResponse() async {

        await assertAuthenticationError(
            path: "non-http",
            expected: .invalidResponse
        )
    }

    // MARK: - Network Failure and Cancellation

    func testNetworkFailure() async {

        await assertAuthenticationError(
            path: "offline",
            expected: .networkFailure
        )
    }

    func testCancellationError() async {

        do {
            _ = try await networkClient.request(
                makeRequest("cancelled")
            )

            XCTFail("Expected cancellation")

        } catch let error as URLError {

            XCTAssertEqual(error.code, .cancelled)

        } catch is CancellationError {

            // Cancellation was preserved.

        } catch {

            XCTFail("Unexpected error: \(error)")
        }
    }

    // MARK: - URL Security

    func testRejectsInsecureHTTP() async {

        let request = URLRequest(
            url: URL(
                string: "http://example.invalid/200"
            )!
        )

        await assertRejectedRequest(request)
    }

    func testRejectsUnsupportedScheme() async {

        let request = URLRequest(
            url: URL(
                string: "ftp://example.invalid/200"
            )!
        )

        await assertRejectedRequest(request)
    }

    func testRejectsMissingHost() async {

        let request = URLRequest(
            url: URL(
                string: "https:/200"
            )!
        )

        await assertRejectedRequest(request)
    }

    func testRejectsEmbeddedUsername() async {

        let request = URLRequest(
            url: URL(
                string: "https://user@example.invalid/200"
            )!
        )

        await assertRejectedRequest(request)
    }

    func testRejectsEmbeddedPassword() async {

        let request = URLRequest(
            url: URL(
                string: "https://user:password@example.invalid/200"
            )!
        )

        await assertRejectedRequest(request)
    }

    // MARK: - Redirect Response Handling

    func testRejectsRedirectResponse() async {

        await assertAuthenticationError(
            path: "redirect",
            expected: .invalidResponse
        )
    }
}
