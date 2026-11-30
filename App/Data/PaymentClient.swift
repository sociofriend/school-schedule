import Foundation

/// Client for `PaymentServer`: mirrors verified StoreKit transactions to the backend.
struct PaymentClient: Sendable {
    /// Server view of a subscription.
    struct Entitlement: Decodable, Equatable, Sendable {
        let active: Bool
        let productId: String?
        /// Milliseconds since 1970, as App Store sends it.
        let expiresAt: Double?
    }

    let baseURL: URL
    var session: URLSession = .shared

    /// Built from the `PaymentServerHost` Info.plist key; nil when it's missing.
    static let live: PaymentClient? = {
        guard let host = Bundle.main.object(forInfoDictionaryKey: "PaymentServerHost") as? String, !host.isEmpty,
              let url = URL(string: "https://\(host)") else { return nil }
        return PaymentClient(baseURL: url)
    }()

    /// Sends a StoreKit 2 `jwsRepresentation`; the server verifies it with Apple's root certificate.
    @discardableResult
    func sync(signedTransaction: String) async throws -> Entitlement {
        var request = URLRequest(url: baseURL.appending(path: "v1/transactions"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["signedTransaction": signedTransaction])
        return try await send(request)
    }

    /// The server's entitlement for an `appAccountToken`.
    func entitlement(for token: UUID) async throws -> Entitlement {
        try await send(URLRequest(url: baseURL.appending(path: "v1/entitlements/\(token.uuidString.lowercased())")))
    }

    private func send(_ request: URLRequest) async throws -> Entitlement {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(Entitlement.self, from: data)
    }
}
