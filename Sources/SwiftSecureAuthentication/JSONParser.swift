import Foundation

public struct JSONParser {

    public init() {}

    public func decode<T: Decodable>(
        _ type: T.Type,
        from data: Data
    ) throws -> T {

        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw AuthenticationError.decodingFailed
        }
    }
}
