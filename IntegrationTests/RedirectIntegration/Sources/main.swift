
import Foundation
import Security
import Darwin
import SwiftSecureAuthentication

// MARK: - Integration Test Errors

enum IntegrationTestError: Error {
    case missingCertificatePath
    case invalidCertificate
    case unexpectedRedirectSuccess
}

// MARK: - Local Certificate Trust

final class LocalTrustDelegate: NSObject, URLSessionDelegate {

    private let certificate: SecCertificate

    init(certificate: SecCertificate) {
        self.certificate = certificate
        super.init()
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (
            URLSession.AuthChallengeDisposition,
            URLCredential?
        ) -> Void
    ) {

        let space = challenge.protectionSpace

        guard space.authenticationMethod ==
                NSURLAuthenticationMethodServerTrust,
              space.host == "localhost",
              space.port == 8443,
              let trust = space.serverTrust else {

            completionHandler(
                .cancelAuthenticationChallenge,
                nil
            )
            return
        }

        let anchorStatus = SecTrustSetAnchorCertificates(
            trust,
            [certificate] as CFArray
        )

        let anchorOnlyStatus =
            SecTrustSetAnchorCertificatesOnly(
                trust,
                true
            )

        guard anchorStatus == errSecSuccess,
              anchorOnlyStatus == errSecSuccess else {

            completionHandler(
                .cancelAuthenticationChallenge,
                nil
            )
            return
        }

        var trustError: CFError?

        guard SecTrustEvaluateWithError(
            trust,
            &trustError
        ) else {

            print("Certificate validation failed: \(String(describing: trustError))")

            completionHandler(
                .cancelAuthenticationChallenge,
                nil
            )
            return
        }

        completionHandler(
            .useCredential,
            URLCredential(trust: trust)
        )
    }
}

// MARK: - Integration Experiment

func runExperiment() async throws {

    guard CommandLine.arguments.count == 2 else {
        throw IntegrationTestError.missingCertificatePath
    }

    let certificateURL = URL(
        fileURLWithPath: CommandLine.arguments[1]
    )

    let certificateData = try Data(
        contentsOf: certificateURL
    )

    guard let certificate = SecCertificateCreateWithData(
        nil,
        certificateData as CFData
    ) else {
        throw IntegrationTestError.invalidCertificate
    }

    print("PASS: Test certificate loaded.")

    let configuration = URLSessionConfiguration.ephemeral

    configuration.timeoutIntervalForRequest = 10
    configuration.timeoutIntervalForResource = 15

    let trustDelegate = LocalTrustDelegate(
        certificate: certificate
    )

    let session = URLSession(
        configuration: configuration,
        delegate: trustDelegate,
        delegateQueue: nil
    )

    defer {
        session.invalidateAndCancel()
    }

    let client = NetworkClient(session: session)

    // HTTPS control test

    print("\nStarting HTTPS control test...")

    let controlRequest = URLRequest(
        url: URL(
            string: "https://localhost:8443/health"
        )!
    )

    _ = try await client.request(controlRequest)

    print("PASS: HTTPS connection established.")

    // Redirect rejection test

    print("\nStarting redirect rejection test...")

    var request = URLRequest(
        url: URL(
            string: "https://localhost:8443/redirect"
        )!
    )

    request.httpMethod = "POST"

    request.setValue(
        "application/json",
        forHTTPHeaderField: "Content-Type"
    )

    request.httpBody = try JSONSerialization.data(
        withJSONObject: [
            "email": "test@example.invalid",
            "password": "dummy-password"
        ]
    )

    do {
        _ = try await client.request(request)

        throw IntegrationTestError.unexpectedRedirectSuccess

    } catch AuthenticationError.invalidResponse {

        print("PASS: Redirect response rejected.")
    }

    print("\nSUCCESS: All integration checks passed.")
}

// MARK: - Executable Entry Point

do {
    try await runExperiment()
    exit(EXIT_SUCCESS)

} catch {

    print("\nFAIL: Integration experiment failed.")
    print("Error: \(error)")

    exit(EXIT_FAILURE)
}
