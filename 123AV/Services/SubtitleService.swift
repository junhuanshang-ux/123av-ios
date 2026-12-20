import Foundation

final class SubtitleService {
    static let shared = SubtitleService()

    private struct SearchResult {
        let title: String
        let url: URL
    }

    private struct DownloadLink {
        let url: URL
        let language: String
        let rank: Int
    }

    private let session: URLSession
    private let cacheLock = NSLock()
    private var cache: [String: (match: SubtitleMatch?, date: Date)] = [:]
    private let desktopUserAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36"

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
    }

    func match(code: String) async -> SubtitleMatch? {
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return nil }

        cacheLock.lock()
        if let cached = cache[normalized] {
            let ttl: TimeInterval = cached.match == nil ? 300 : 3600
            if Date().timeIntervalSince(cached.date) < ttl {
                let match = cached.match
                cacheLock.unlock()
                return match
            }
        }
        cacheLock.unlock()

        let match = await performMatch(code: normalized)
        cacheLock.lock()
        cache[normalized] = (match, Date())
        cacheLock.unlock()
        return match
    }

    private func performMatch(code: String) async -> SubtitleMatch? {
        var best: SearchResult?
        for query in searchQueries(for: code) {
            guard let results = await search(code: query) else { continue }
            if let picked = pickBest(results: results, code: code) {
                best = picked
                break
            }
        }
        guard let best else { return nil }
        guard let links = await downloadLinks(from: best.url) else { return nil }
        guard let chosen = pickLanguage(links) else { return nil }
        guard let data = await fetchData(url: chosen.url, referer: best.url.absoluteString),
              let text = decodeText(data) else {
            return nil
        }
        let cues = Self.parseSubtitles(text)
        guard !cues.isEmpty else { return nil }
        return SubtitleMatch(language: chosen.language, sourceTitle: best.title, cues: cues)
    }

    private func searchQueries(for code: String) -> [String] {
        var queries: [String] = []
        func add(_ value: String) {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && !queries.contains(trimmed) {
                queries.append(trimmed)
            }
        }
        add(code)
        add(code.replacingOccurrences(of: "-", with: ""))
        add(code.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: "_", with: ""))
        let digitParts = code.components(separatedBy: CharacterSet.decimalDigits.inverted).filter { !$0.isEmpty }
        if let longest = digitParts.max(by: { $0.count < $1.count }) {
            add(longest)
        }
        if let lastPart = code.components(separatedBy: CharacterSet(charactersIn: "-_")).last {
            add(lastPart)
        }
        return queries
    }

    // MARK: - SubtitleCat search / detail

    private func search(code: String) async -> [SearchResult]? {
        guard var components = URLComponents(string: "https://www.subtitlecat.com/index.php") else { return nil }
        components.queryItems = [URLQueryItem(name: "search", value: code)]
        guard let url = components.url else { return nil }
        guard let data = await fetchData(url: url, referer: "https://www.subtitlecat.com/"),
              let html = decodeText(data) else {
            return nil
        }

        let pattern = #"<a[^>]+href="(/?subs/[^"]+\.html)"[^>]*>(.*?)</a>"#
        let matches = Self.regexMatches(pattern, in: html)
        var results: [SearchResult] = []
        var seen = Set<String>()
        let base = URL(string: "https://www.subtitlecat.com/")!
        for match in matches {
            let href = Self.decodeEntities(match[1])
            let title = Self.cleanText(match[2])
            guard let resolved = URL(string: href, relativeTo: base)?.absoluteURL else { continue }
            guard seen.insert(resolved.absoluteString).inserted else { continue }
            results.append(SearchResult(title: title, url: resolved))
        }
        return results.isEmpty ? nil : results
    }

    private func pickBest(results: [SearchResult], code: String) -> SearchResult? {
        let target = Self.normalized(code)
        guard !target.isEmpty else { return nil }
        var best: (result: SearchResult, score: Int)?
        for result in results {
            let title = Self.normalized(result.title)
            let path = Self.normalized(result.url.path)
            var score = 0
            if title.contains(target) { score += 100 }
            if title.hasPrefix(target) { score += 20 }
            if path.contains(target) { score += 10 }
            if score >= 100, best == nil || score > best!.score {
                best = (result, score)
            }
        }
        return best?.result
    }

    private static func normalized(_ value: String) -> String {
        value.uppercased()
            .unicodeScalars
            .filter { CharacterSet.alphanumerics.contains($0) }
            .map { String($0) }
            .joined()
    }

    private func downloadLinks(from pageURL: URL) async -> [DownloadLink]? {
        guard let data = await fetchData(url: pageURL, referer: "https://www.subtitlecat.com/"),
              let html = decodeText(data) else {
            return nil
        }
        let pattern = #"<a[^>]+href="([^"]+\.srt)"[^>]*>(.*?)</a>"#
        let matches = Self.regexMatches(pattern, in: html)
        var links: [DownloadLink] = []
        var seen = Set<String>()
        for match in matches {
            let href = Self.decodeEntities(match[1])
            let encoded = Self.encodePath(href)
            guard let resolved = URL(string: encoded, relativeTo: pageURL)?.absoluteURL else { continue }
            guard seen.insert(resolved.absoluteString).inserted else { continue }
            let info = Self.languageInfo(for: href)
            links.append(DownloadLink(url: resolved, language: info.name, rank: info.rank))
        }
        return links.isEmpty ? nil : links
    }

    private func pickLanguage(_ links: [DownloadLink]) -> DownloadLink? {
        links.sorted { $0.rank < $1.rank }.first
    }

    // MARK: - Networking

    private func fetchData(url: URL, referer: String?, retries: Int = 2) async -> Data? {
        for attempt in 0..<retries {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue(desktopUserAgent, forHTTPHeaderField: "User-Agent")
            request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
            request.setValue("zh-CN,zh;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")
            if let referer {
                request.setValue(referer, forHTTPHeaderField: "Referer")
            }
            do {
                let (data, response) = try await session.data(for: request)
                if let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                    return data
                }
            } catch {
                // Retry once.
            }
            if attempt + 1 < retries {
                try? await Task.sleep(nanoseconds: 400_000_000)
            }
        }
        return nil
    }

    private func decodeText(_ data: Data) -> String? {
        if let text = String(data: data, encoding: .utf8) { return text }
        if let text = String(data: data, encoding: .utf16) { return text }
        if let text = String(data: data, encoding: .utf16LittleEndian) { return text }
        if let text = String(data: data, encoding: .isoLatin1) { return text }
        return nil
    }

    // MARK: - SRT / VTT parsing

    static func parseSubtitles(_ raw: String) -> [SubtitleCue] {
        let text = raw
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let blocks = text.components(separatedBy: "\n\n")
        var cues: [SubtitleCue] = []
        var seen = Set<String>()

        for block in blocks {
            let lines = block
                .components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            guard let arrowIndex = lines.firstIndex(where: { $0.contains("-->") }) else { continue }
            let timing = lines[arrowIndex]
            let parts = timing.components(separatedBy: "-->")
            guard parts.count >= 2 else { continue }
            let startToken = parts[0].trimmingCharacters(in: .whitespaces)
            let endToken = parts[1].trimmingCharacters(in: .whitespaces).components(separatedBy: " ").first ?? ""
            guard let start = parseTime(startToken), let end = parseTime(endToken), end > start else { continue }
            let contentLines = Array(lines[(arrowIndex + 1)...])
            guard !contentLines.isEmpty else { continue }
            let content = cleanSubtitleText(contentLines.joined(separator: "\n"))
            guard !content.isEmpty else { continue }
            let key = "\(Int(start * 1000))-\(Int(end * 1000))-\(content)"
            guard seen.insert(key).inserted else { continue }
            cues.append(SubtitleCue(start: start, end: end, text: content))
        }
        return cues.sorted { $0.start < $1.start }
    }

    private static func parseTime(_ value: String) -> Double? {
        let cleaned = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        let parts = cleaned.components(separatedBy: ":")
        guard parts.count >= 2, let seconds = Double(parts.last ?? "") else { return nil }
        if parts.count == 3 {
            guard let hours = Double(parts[0]), let minutes = Double(parts[1]) else { return nil }
            return hours * 3600 + minutes * 60 + seconds
        }
        guard let minutes = Double(parts[0]) else { return nil }
        return minutes * 60 + seconds
    }

    private static func cleanSubtitleText(_ input: String) -> String {
        var text = input
        text = text.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\{[^}]*\}"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\\[Nn]"#, with: "\n", options: .regularExpression)
        text = decodeEntities(text)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func languageInfo(for href: String) -> (name: String, rank: Int) {
        let lower = href.lowercased()
        if lower.contains("-zh-cn") || lower.contains("-zh-hans") || lower.contains("_zh-cn") {
            return ("简体中文", 0)
        }
        if lower.contains("-zh-tw") || lower.contains("-zh-hant") || lower.contains("_zh-tw") {
            return ("繁体中文", 1)
        }
        if lower.contains("-zh") || lower.contains("_zh") {
            return ("中文", 2)
        }
        if lower.contains("-en") || lower.contains("_en") {
            return ("英文", 3)
        }
        return ("字幕", 4)
    }

    private static func encodePath(_ path: String) -> String {
        path
            .replacingOccurrences(of: " ", with: "%20")
            .replacingOccurrences(of: "[", with: "%5B")
            .replacingOccurrences(of: "]", with: "%5D")
    }

    private static func regexMatches(_ pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else {
            return []
        }
        let ns = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        return matches.map { match in
            (0..<match.numberOfRanges).map { index in
                let range = match.range(at: index)
                return range.location == NSNotFound ? "" : ns.substring(with: range)
            }
        }
    }

    private static func cleanText(_ input: String) -> String {
        let noTags = input.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
        return decodeEntities(noTags)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decodeEntities(_ input: String) -> String {
        var text = input
        let entities: [(String, String)] = [
            ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""),
            ("&#39;", "'"), ("&#x27;", "'"), ("&apos;", "'"), ("&nbsp;", " ")
        ]
        for (key, value) in entities {
            text = text.replacingOccurrences(of: key, with: value)
        }
        return text
    }
}
