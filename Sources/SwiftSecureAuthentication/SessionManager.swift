import Foundation

public protocol TokenStorage {
    func save(_ token: String, for account: String) throws
    func retrieve(for account: String) throws -> String?
    func delete(for account: String) throws
}

extension KeychainManager: TokenStorage {}

public enum SessionState: Equatable {
    case unauthenticated
    case locallyRestorable
}

public struct SessionManager {

    private let storage: TokenStorage
    private let inspector: JWTInspector
    private let account: String

    public init(
        storage: TokenStorage = KeychainManager(),
        inspector: JWTInspector = JWTInspector(),
        account: String = "accessToken"
    ) {
        self.storage = storage
        self.inspector = inspector
        self.account = account
    }

    public func saveSession(
        token: String,
        at date: Date = Date()
    ) throws {

        guard !token.isEmpty else {
            throw AuthenticationError.missingToken
        }

        guard try !inspector.isExpired(token, at: date) else {
            throw AuthenticationError.expiredToken
        }

        try storage.save(token, for: account)
    }

    public func restoreSession(
        at date: Date = Date()
    ) throws -> SessionState {

        guard let token = try storage.retrieve(
            for: account
        ) else {
            return .unauthenticated
        }

        let expired: Bool

        do {
            expired = try inspector.isExpired(
                token,
                at: date
            )
        } catch {
            try clearSession()
            return .unauthenticated
        }

        if expired {
            try clearSession()
            return .unauthenticated
        }

        return .locallyRestorable
    }

    public func clearSession() throws {
        try storage.delete(for: account)
    }
}
