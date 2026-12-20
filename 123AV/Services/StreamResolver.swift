import Foundation

final class StreamResolver {
    static let shared = StreamResolver()

    private let session: URLSession
    private let cacheLock = NSLock()
    private var cache: [String: (info: StreamInfo, date: Date)] = [:]

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        self.session = URLSession(configuration: config)
    }

    /// Resolves an embed URL such as https://sadie-shop.site/e/39KKK0?poster=...
    /// into a direct HLS playlist URL via the embed page's own /stream endpoint.
    func resolve(episodeURL: URL) async throws -> StreamInfo {
        let cacheKey = episodeURL.absoluteString
        cacheLock.lock()
        if let cached = cache[cacheKey], Date().timeIntervalSince(cached.date) < 300 {
            let info = cached.info
            cacheLock.unlock()
            return info
        }
        cacheLock.unlock()

        guard let host = episodeURL.host, let scheme = episodeURL.scheme else {
            throw AppError.badURL
        }
        let parts = episodeURL.pathComponents.filter { $0 != "/" }
        guard parts.count >= 2, parts[0].lowercased() == "e" else {
            throw AppError.empty("播放地址格式不支持")
        }
        let embedID = parts[1]
        var queryItems = URLComponents(url: episodeURL, resolvingAgainstBaseURL: false)?.queryItems ?? []
        queryItems.removeAll { $0.name == "id" }
        queryItems.append(URLQueryItem(name: "id", value: embedID))

        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.path = "/stream"
        components.queryItems = queryItems
        guard let streamEndpoint = components.url else { throw AppError.badURL }

        var request = URLRequest(url: streamEndpoint)
        request.httpMethod = "GET"
        request.setValue(SiteClient.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(episodeURL.absoluteString, forHTTPHeaderField: "Referer")
        request.setValue("\(scheme)://\(host)", forHTTPHeaderField: "Origin")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw AppError.badStatus(status)
        }

        let decoded: StreamResponse
        do {
            decoded = try JSONDecoder().decode(StreamResponse.self, from: data)
        } catch {
            throw AppError.decoding("播放源解析失败")
        }
        guard decoded.status == "ok", let media = decoded.media, let stream = URL(string: media.stream) else {
            throw AppError.empty("当前视频没有可用播放源")
        }
        let info = StreamInfo(stream: stream, vtt: media.vtt.flatMap { URL(string: $0) }, referer: episodeURL)
        cacheLock.lock()
        cache[cacheKey] = (info, Date())
        cacheLock.unlock()
        return info
    }
}

private struct StreamResponse: Decodable {
    let status: String?
    let media: StreamMedia?
}

private struct StreamMedia: Decodable {
    let stream: String
    let vtt: String?
}
