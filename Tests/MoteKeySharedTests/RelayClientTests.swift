import XCTest
@testable import MoteKeyShared

final class RelayClientTests: XCTestCase {
    private struct Output: Decodable, Equatable { let ok: Bool }

    func testSendsInputWithTokenAndDecodesAnswer() async throws {
        StubURLProtocol.answer = (200, #"{"ok":true}"#)

        let output: Output = try await client().send(.reply, input: ["draft": "了解"])

        XCTAssertEqual(output, Output(ok: true))
        XCTAssertEqual(StubURLProtocol.request?.url?.absoluteString, "https://relay.test/v1/reply")
        XCTAssertEqual(StubURLProtocol.request?.httpMethod, "POST")
        XCTAssertEqual(StubURLProtocol.request?.value(forHTTPHeaderField: "Authorization"), "Bearer secret")
    }

    func testReportsStatusAndBusy() async {
        for (status, isBusy) in [(429, true), (502, false)] {
            StubURLProtocol.answer = (status, "{}")
            await assertFails(client(), with: .status(status))
            XCTAssertEqual(RelayError.status(status).isBusy, isBusy)
        }
    }

    func testMissingSettingsFailWithoutSending() async {
        await assertFails(client(host: ""), with: .notConfigured)
        await assertFails(client(token: ""), with: .notConfigured)
    }

    private func assertFails(_ client: RelayClient, with expected: RelayError) async {
        do {
            let _: Output = try await client.send(.questions, input: [String]())
            XCTFail("expected \(expected)")
        } catch {
            XCTAssertEqual(error as? RelayError, expected)
        }
    }

    private func client(host: String = "relay.test", token: String = "secret") -> RelayClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return RelayClient(host: host, token: token, session: URLSession(configuration: configuration))
    }
}

private final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var answer = (status: 200, body: "{}")
    nonisolated(unsafe) static var request: URLRequest?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        Self.request = request
        let response = HTTPURLResponse(url: request.url!, statusCode: Self.answer.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(Self.answer.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}
