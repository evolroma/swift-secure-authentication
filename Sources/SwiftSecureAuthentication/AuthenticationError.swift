import Foundation

public enum AuthenticationError: Error, Equatable {
    case invalidCredentials
    case invalidResponse
    case missingToken
    case expiredToken
    case unauthorized
    case decodingFailed
    case networkFailure
    case secureStorageFailure
}
