import Foundation

/// 中継サーバー（`relay/`）を呼ぶ。Claude の API キーと指示文は中継サーバーにあり、アプリには入れない。
public struct RelayClient: Sendable {
    public enum Task: String, Sendable {
        case questions
        case reply
        case habit
    }

    private let host: String
    private let token: String
    private let session: URLSession

    public init(host: String, token: String, session: URLSession = .shared) {
        self.host = host
        self.token = token
        self.session = session
    }

    /// `Config/Secrets.xcconfig` の値を、ビルド時に埋めた Info.plist から読む。
    public init(bundle: Bundle = .main) {
        func value(_ key: String) -> String {
            (bundle.object(forInfoDictionaryKey: key) as? String ?? "").trimmingCharacters(in: .whitespaces)
        }
        self.init(host: value("RelayHost"), token: value("RelayToken"))
    }

    public func send<Output: Decodable>(_ task: Task, input: some Encodable) async throws -> Output {
        guard !host.isEmpty, !token.isEmpty, let url = URL(string: "https://\(host)/v1/\(task.rawValue)") else {
            throw RelayError.notConfigured
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        // 混雑や書き直しのやり直しは中継サーバーが済ませるので、その分だけ長めに待つ。
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(input)

        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw RelayError.status(status) }
        return try JSONDecoder().decode(Output.self, from: data)
    }
}

public enum RelayError: Error, Equatable {
    case notConfigured
    case status(Int)

    public var isBusy: Bool { self == .status(429) }
}
