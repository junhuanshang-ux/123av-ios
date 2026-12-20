import Foundation

private final class HTMLCacheEntry {
    let text: String
    let date: Date

    init(text: String) {
        self.text = text
        self.date = Date()
    }
}

final class SiteClient {
    static let shared = SiteClient()

    static let baseURL = URL(string: "https://123av.com")!
    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"

    private let session: URLSession
    private let htmlCache = NSCache<NSURL, HTMLCacheEntry>()

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 30
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpAdditionalHeaders = [
            "Accept-Language": "zh-CN,zh;q=0.9,en;q=0.8"
        ]
        self.session = URLSession(configuration: config)
        htmlCache.countLimit = 48
    }

    // MARK: - Public API

    func loadHomeHTML(force: Bool = false) async throws -> HomeData {
        let html = try await fetchHTML(url: Self.baseURL.appendingPathComponent("cn"), force: force)
        return HTMLParser.parseHome(html)
    }

    func loadHome() async throws -> HomeData {
        try await loadHomeHTML()
    }

    func loadListing(path: String, force: Bool = false) async throws -> ListingPage {
        let url = URL(string: path, relativeTo: Self.baseURL)?.absoluteURL ?? Self.baseURL
        let html = try await fetchHTML(url: url, force: force)
        return HTMLParser.parseListing(html)
    }

    func loadListing(url: URL, force: Bool = false) async throws -> ListingPage {
        let html = try await fetchHTML(url: url, force: force)
        return HTMLParser.parseListing(html)
    }

    func loadSearch(keyword: String, force: Bool = false) async throws -> ListingPage {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ListingPage(items: [], nextURL: nil) }
        guard var components = URLComponents(string: "https://123av.com/cn/search") else {
            throw AppError.badURL
        }
        components.queryItems = [URLQueryItem(name: "keyword", value: trimmed)]
        guard let url = components.url else { throw AppError.badURL }
        let html = try await fetchHTML(url: url, force: force)
        return HTMLParser.parseListing(html)
    }

    func loadDetail(path: String, fallbackCode: String, force: Bool = false) async throws -> VideoDetail {
        let url = URL(string: path, relativeTo: Self.baseURL)?.absoluteURL ?? Self.baseURL
        let html = try await fetchHTML(url: url, force: force)
        guard let detail = HTMLParser.parseDetail(html, fallbackCode: fallbackCode) else {
            throw AppError.empty("详情页解析失败")
        }
        return detail
    }

    // MARK: - Fetch

    func fetchHTML(url: URL, force: Bool = false) async throws -> String {
        let key = url as NSURL
        if !force, let entry = htmlCache.object(forKey: key), Date().timeIntervalSince(entry.date) < 45 {
            return entry.text
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        request.setValue("zh-CN,zh;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")
        request.setValue("https://123av.com/cn", forHTTPHeaderField: "Referer")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw AppError.badStatus(status)
        }
        let text: String
        if let utf8 = String(data: data, encoding: .utf8) {
            text = utf8
        } else if let latin = String(data: data, encoding: .isoLatin1) {
            text = latin
        } else {
            throw AppError.decoding("HTML 编码无法识别")
        }
        htmlCache.setObject(HTMLCacheEntry(text: text), forKey: key)
        return text
    }
}
