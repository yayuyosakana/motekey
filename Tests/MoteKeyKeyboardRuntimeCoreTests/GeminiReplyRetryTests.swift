import MoteKeyShared
import XCTest
@testable import MoteKeyKeyboardRuntimeCore

final class GeminiReplyRetryTests: XCTestCase {
    private static let keyName = "GEMINI_API_KEY_REPLY_GENERATION"

    override func setUp() {
        super.setUp()
        setenv(Self.keyName, "test-key", 1)
    }

    override func tearDown() {
        unsetenv(Self.keyName)
        StubURLProtocol.reset()
        super.tearDown()
    }

    func testRetriesOnceWhenBusy() async throws {
        for busyStatus in [429, 503] {
            StubURLProtocol.statusCodes = [busyStatus, 200]
            let candidates = try await generate()
            XCTAssertEqual(candidates.map(\.text), ["えー行く！", "19時には着ける"])
            XCTAssertEqual(StubURLProtocol.statusCodes, [])
        }
    }

    func testAsksForRewriteOnceWhenReplyIsUnusable() async throws {
        let usable = #"{"chips":[{"text":"えー行く！"},{"text":"19時には着ける"}]}"#
        for unusable in [#"[{"text":"えー行く！"}]"#, #"{"chips":[{"text":"了解"},{"text":"行く"}]}"#] {
            StubURLProtocol.statusCodes = [200, 200]
            StubURLProtocol.replyTexts = [unusable, usable]
            let candidates = try await generate()
            XCTAssertEqual(candidates.map(\.text), ["えー行く！", "19時には着ける"])
        }
    }

    func testGivesUpAfterOneRetry() async {
        StubURLProtocol.statusCodes = [429, 429, 200]
        await assertFails(with: 429, remaining: [200])
    }

    func testDoesNotRetryOtherErrors() async {
        StubURLProtocol.statusCodes = [400, 200]
        await assertFails(with: 400, remaining: [200])
    }

    private func assertFails(with status: Int, remaining: [Int]) async {
        do {
            _ = try await generate()
            XCTFail("expected HTTP \(status)")
        } catch GeminiServiceError.invalidHTTPStatus(let code) {
            XCTAssertEqual(code, status)
        } catch {
            XCTFail("unexpected error: \(error)")
        }
        XCTAssertEqual(StubURLProtocol.statusCodes, remaining)
    }

    private func generate() async throws -> [ReplyCandidate] {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        let service = GeminiKeyboardRuntimeService(
            session: URLSession(configuration: configuration),
            busyRetryDelayNanoseconds: 0
        )
        return try await service.generateReplyCandidates(
            chatContext: "ご飯行かない？",
            answers: [],
            textStyleProfile: .fixture(),
            relationProfile: .fixture()
        )
    }
}

/// 登録した順に HTTP ステータスを返す。200 のときは `replyTexts` の先頭、無ければ返信2通を返す。
private final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var statusCodes: [Int] = []
    nonisolated(unsafe) static var replyTexts: [String] = []

    static func reset() {
        statusCodes = []
        replyTexts = []
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let status = Self.statusCodes.removeFirst()
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if status == 200 {
            let text = Self.replyTexts.isEmpty
                ? #"{"chips":[{"text":"えー行く！"},{"text":"19時には着ける"}]}"#
                : Self.replyTexts.removeFirst()
            let body: [String: Any] = ["candidates": [["content": ["parts": [["text": text]]]]]]
            client?.urlProtocol(self, didLoad: try! JSONSerialization.data(withJSONObject: body))
        }
        client?.urlProtocolDidFinishLoading(self)
    }
}
