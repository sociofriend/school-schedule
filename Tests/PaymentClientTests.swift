import XCTest
@testable import SchoolSchedule

/// Tests PaymentClient requests and decoding against a stubbed URLSession.
final class PaymentClientTests: XCTestCase {
    private final class Stub: URLProtocol {
        nonisolated(unsafe) static var handler: ((URLRequest) -> (Int, Data))?
        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func startLoading() {
            let (status, data) = Stub.handler!(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        }
        override func stopLoading() {}
    }

    private func makeClient() -> PaymentClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [Stub.self]
        return PaymentClient(baseURL: URL(string: "https://example.test")!, session: URLSession(configuration: config))
    }

    func testSyncPostsTransactionAndDecodesEntitlement() async throws {
        Stub.handler = { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.url?.path, "/v1/transactions")
            return (200, Data(#"{"active":true,"productId":"p","expiresAt":1700000000000,"environment":"Sandbox"}"#.utf8))
        }
        let entitlement = try await makeClient().sync(signedTransaction: "jws")
        XCTAssertEqual(entitlement, .init(active: true, productId: "p", expiresAt: 1_700_000_000_000))
    }

    func testEntitlementUsesLowercasedToken() async throws {
        let token = UUID()
        Stub.handler = { request in
            XCTAssertEqual(request.url?.lastPathComponent, token.uuidString.lowercased())
            return (200, Data(#"{"active":false}"#.utf8))
        }
        let entitlement = try await makeClient().entitlement(for: token)
        XCTAssertFalse(entitlement.active)
    }

    func testRejectedSignatureThrows() async {
        Stub.handler = { _ in (401, Data(#"{"error":"Invalid signature"}"#.utf8)) }
        do {
            try await makeClient().sync(signedTransaction: "bad")
            XCTFail("Expected an error")
        } catch {}
    }
}
