
import Foundation

public struct AuthenticationService {

    private let networkClient: NetworkClient
    private let parser: JSONParser
    private let sessionManager: SessionManager

    public init(
        networkClient: NetworkClient = NetworkClient(),
        parser: JSONParser = JSONParser(),
        sessionManager: SessionManager = SessionManager()
    ) {
        self.networkClient = networkClient
        self.parser = parser
        self.sessionManager = sessionManager
    }

    public func login(
        email: String,
        password: String,
        endpoint: URL
    ) async throws -> SessionState {

        guard !email.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty,
        !password.isEmpty else {
            throw AuthenticationError.invalidCredentials
        }

        guard endpoint.scheme?.lowercased() == "https",
              endpoint.host != nil else {
            throw AuthenticationError.invalidResponse
        }

        var request = URLRequest(url: endpoint)

        request.httpMethod = "POST"

        request.setValue(
            "application/json",
            forHTTPHeaderField: "Content-Type"
        )

        request.httpBody = try JSONEncoder().encode(
            LoginCredentials(
                email: email,
                password: password
            )
        )

        let data = try await networkClient.request(request)

        let response = try parser.decode(
            LoginResponse.self,
            from: data
        )

        try Task.checkCancellation()

        try sessionManager.saveSession(
            token: response.accessToken
        )

        return .locallyRestorable
    }

    public func restoreSession(
        at date: Date = Date()
    ) throws -> SessionState {

        return try sessionManager.restoreSession(at: date)
    }

    public func logout() throws {
        try sessionManager.clearSession()
    }
}

private struct LoginCredentials: Encodable {
    let email: String
    let password: String
}
