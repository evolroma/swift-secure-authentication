import Foundation

public enum JWTInspectionError: Error, Equatable {
    case malformedToken
    case invalidPayload
    case missingExpiration
}

public struct JWTInspector {

    private struct Payload: Decodable {
        let exp: Double?
    }

    public init() {}

    public func expirationDate(
        from token: String
    ) throws -> Date {

        let components = token.split(
            separator: ".",
            omittingEmptySubsequences: false
        )

        guard components.count == 3,
              components.allSatisfy({ !$0.isEmpty }) else {
            throw JWTInspectionError.malformedToken
        }

        var payload = String(components[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")

        let remainder = payload.count % 4

        if remainder != 0 {
            payload += String(
                repeating: "=",
                count: 4 - remainder
            )
        }

        guard let data = Data(base64Encoded: payload),
              let decoded = try? JSONDecoder().decode(
                Payload.self,
                from: data
              ) else {
            throw JWTInspectionError.invalidPayload
        }

        guard let expiration = decoded.exp else {
            throw JWTInspectionError.missingExpiration
        }

        guard expiration.isFinite else {
            throw JWTInspectionError.invalidPayload
        }

        return Date(timeIntervalSince1970: expiration)
    }

    public func isExpired(
        _ token: String,
        at date: Date = Date()
    ) throws -> Bool {

        let expiration = try expirationDate(from: token)

        return expiration <= date
    }
}
