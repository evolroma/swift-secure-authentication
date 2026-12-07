import Foundation

private final class SecureRedirectDelegate:
    NSObject, URLSessionTaskDelegate {

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

public struct NetworkClient {

    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func request(
        _ request: URLRequest
    ) async throws -> Data {

        guard let url = request.url,
              url.scheme?.lowercased() == "https",
              let host = url.host,
              !host.isEmpty,
              url.user == nil,
              url.password == nil else {
            throw AuthenticationError.invalidResponse
        }

        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await session.data(
                for: request,
                delegate: SecureRedirectDelegate()
            )
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError
            where error.code == .cancelled {
            throw error
        } catch {
            throw AuthenticationError.networkFailure
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AuthenticationError.invalidResponse
        }

        switch httpResponse.statusCode {

        case 200...299:
            return data

        case 401:
            throw AuthenticationError.unauthorized

        default:
            throw AuthenticationError.invalidResponse
        }
    }
}
