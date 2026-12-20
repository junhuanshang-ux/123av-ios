import Foundation
import CryptoKit

final class RecClient {
    static let shared = RecClient()

    static let baseURL = URL(string: "https://rec2.123av.com")!
    static let key = "e8bcc533-bc38-4a33-af0e-678d38237754"
    static let cdn = "https://icdn.123av.me"
    static let locale = "zh-CN"
    static let urlLocale = "cn"
    static let userAgent = SiteClient.userAgent

    private let session: URLSession
    private let userIdKey = "rec_user_id"
    private let labelCacheKey = "rec_genre_labels_v1"
    private let labelCacheDateKey = "rec_genre_labels_v1_at"
    private let cacheLock = NSLock()
    private var homeSectionsCache: (sections: [VideoSection], date: Date)?
    private var similarCache: [String: (items: [VideoItem], date: Date)] = [:]

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 30
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
    }

    var userId: String {
        if let existing = UserDefaults.standard.string(forKey: userIdKey), !existing.isEmpty {
            return existing
        }
        let id = UUID().uuidString.lowercased()
        UserDefaults.standard.set(id, forKey: userIdKey)
        return id
    }

    // MARK: - Public API

    func loadHomeSections(force: Bool = false) async throws -> [VideoSection] {
        cacheLock.lock()
        if !force, let cached = homeSectionsCache, Date().timeIntervalSince(cached.date) < 60 {
            let sections = cached.sections
            cacheLock.unlock()
            return sections
        }
        cacheLock.unlock()

        async let labelsTask = fetchGenreLabels()
        let segments: SegmentsResponse = try await postJSON(
            path: "/users/\(userId)/segments",
            body: ["count": 3]
        )
        let genres = segments.recomms ?? []
        let labels = (try? await labelsTask) ?? [:]

        var specs: [SectionSpec] = [
            SectionSpec(title: "为您推荐", scenario: "home-recommended", genre: nil)
        ]
        for genre in genres {
            specs.append(SectionSpec(
                title: labels[genre] ?? genre,
                scenario: "home-segments-items",
                genre: genre
            ))
        }

        let requests: [[String: Any]] = specs.map { spec in
            var data: [String: Any] = [
                "count": 4,
                "scenario": spec.scenario,
                "included_properties": ["code", "title_cn", "duration"]
            ]
            if let genre = spec.genre {
                data["genre"] = genre
            }
            return [
                "url": "users/\(userId)/items",
                "data": data
            ]
        }

        let responses: [RecResponse] = try await postJSON(
            path: "/batch",
            body: ["requests": requests]
        )

        var sections: [VideoSection] = []
        for (index, spec) in specs.enumerated() {
            guard index < responses.count else { continue }
            let response = responses[index]
            let items = mapItems(response.recomms ?? [])
            guard !items.isEmpty else { continue }
            sections.append(VideoSection(
                title: spec.title,
                items: items,
                recommId: response.recomm_id,
                scenario: spec.scenario,
                genre: spec.genre
            ))
        }
        cacheLock.lock()
        homeSectionsCache = (sections, Date())
        cacheLock.unlock()
        return sections
    }

    func loadMore(recommId: String, count: Int = 8) async throws -> (items: [VideoItem], recommId: String?) {
        let encoded = recommId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? recommId
        let response: RecResponse = try await postJSON(
            path: "/next/items/\(encoded)",
            body: ["count": count]
        )
        return (mapItems(response.recomms ?? []), response.recomm_id)
    }

    func loadSimilar(code: String, count: Int = 12) async throws -> [VideoItem] {
        let key = code.uppercased()
        cacheLock.lock()
        if let cached = similarCache[key], Date().timeIntervalSince(cached.date) < 120 {
            let items = cached.items
            cacheLock.unlock()
            return items
        }
        cacheLock.unlock()

        let lower = code.lowercased()
        let encoded = lower.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? lower
        let response: RecResponse = try await postJSON(
            path: "/items/\(encoded)/items",
            body: [
                "count": count,
                "target_user": userId,
                "included_properties": ["code", "title_cn", "duration"]
            ]
        )
        let items = mapItems(response.recomms ?? [])
        cacheLock.lock()
        similarCache[key] = (items, Date())
        cacheLock.unlock()
        return items
    }

    // MARK: - Networking

    func fetchGenreLabels() async throws -> [String: String] {
        if let data = UserDefaults.standard.data(forKey: labelCacheKey),
           let date = UserDefaults.standard.object(forKey: labelCacheDateKey) as? Date,
           Date().timeIntervalSince(date) < 86_400,
           let cached = try? JSONDecoder().decode([String: String].self, from: data) {
            return cached
        }

        guard var components = URLComponents(string: "https://123av.com/api/v1/genre-labels") else {
            throw AppError.badURL
        }
        components.queryItems = [URLQueryItem(name: "locale", value: Self.locale)]
        guard let url = components.url else { throw AppError.badURL }
        var request = URLRequest(url: url)
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(Self.urlLocale, forHTTPHeaderField: "X-Locale")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw AppError.badStatus(status)
        }
        let labels = try JSONDecoder().decode([String: String].self, from: data)
        if let encoded = try? JSONEncoder().encode(labels) {
            UserDefaults.standard.set(encoded, forKey: labelCacheKey)
            UserDefaults.standard.set(Date(), forKey: labelCacheDateKey)
        }
        return labels
    }

    private func postJSON<T: Decodable>(path: String, body: [String: Any]) async throws -> T {
        let timestamp = String(Int(Date().timeIntervalSince1970))
        let signature = Self.simpleHash(Self.key + timestamp + Self.userAgent)
        guard let base = URL(string: path, relativeTo: Self.baseURL)?.absoluteURL,
              var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            throw AppError.badURL
        }
        components.queryItems = [
            URLQueryItem(name: "timestamp", value: timestamp),
            URLQueryItem(name: "signature", value: signature)
        ]
        guard let url = components.url else { throw AppError.badURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("https://123av.com", forHTTPHeaderField: "Origin")
        request.setValue("https://123av.com/cn", forHTTPHeaderField: "Referer")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw AppError.badStatus(status)
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw AppError.decoding(error.localizedDescription)
        }
    }

    // MARK: - Mapping

    private func mapItems(_ rawItems: [RecItem]) -> [VideoItem] {
        var seen = Set<String>()
        var result: [VideoItem] = []
        for raw in rawItems {
            let code = raw.code.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !code.isEmpty, seen.insert(code.uppercased()).inserted else { continue }
            let lower = code.lowercased()
            let prefix = Self.md5Prefix(lower)
            let cover = URL(string: "\(Self.cdn)/img2/s360/\(prefix)/\(lower)/cover.jpg")
            let title = raw.title_cn?.isEmpty == false ? raw.title_cn! : code
            let duration = Self.formatDuration(raw.duration ?? "")
            result.append(VideoItem(
                code: code,
                title: title,
                duration: duration,
                coverURL: cover,
                detailPath: "/\(Self.urlLocale)/v/\(lower)"
            ))
        }
        return result
    }

    static func md5Prefix(_ input: String) -> String {
        let digest = Insecure.MD5.hash(data: Data(input.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return String(hex.prefix(2))
    }

    static func formatDuration(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let seconds = Int(trimmed), seconds >= 0 else { return trimmed }
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }

    static func simpleHash(_ input: String) -> String {
        var hash: Int32 = 0
        for unit in input.utf16 {
            hash = (hash << 5) &- hash &+ Int32(unit)
        }
        return String(UInt32(bitPattern: hash), radix: 16)
    }
}

private struct SectionSpec {
    let title: String
    let scenario: String
    let genre: String?
}

private struct SegmentsResponse: Decodable {
    let recomms: [String]?
}

private struct RecResponse: Decodable {
    let recomm_id: String?
    let recomms: [RecItem]?
}

private struct RecItem: Decodable {
    let code: String
    let title_cn: String?
    let duration: String?
}
