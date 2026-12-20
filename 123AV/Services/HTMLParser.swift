import Foundation

enum HTMLParser {
    private static let options: NSRegularExpression.Options = [.dotMatchesLineSeparators, .caseInsensitive]

    // MARK: - Public API

    static func parseHome(_ html: String) -> HomeData {
        let featured = parseFeatured(in: html)
        let sections = parseSections(in: html)
        return HomeData(featured: featured, sections: sections)
    }

    static func parseListing(_ html: String) -> ListingPage {
        let items = parseCards(in: html)
        let next = parseNextURL(in: html)
        return ListingPage(items: items, nextURL: next)
    }

    static func parseDetail(_ html: String, fallbackCode: String) -> VideoDetail? {
        let title = firstMatch(#"<h1[^>]*class="watch__title"[^>]*>(.*?)</h1>"#, in: html)
            .map { cleanText($0) } ?? fallbackCode

        var episodes = parseEpisodes(in: html)
        if episodes.isEmpty {
            let iframePattern = #"<iframe[^>]+class="player__frame"[^>]+src="(https?://[^"]+)""#
            if let src = firstMatch(iframePattern, in: html), let url = URL(string: decodeEntities(src)) {
                episodes = [Episode(number: 1, name: "1", url: url)]
            }
        }

        let coverString = firstMatch(#"class="player"[^>]*style="background-image:url\('([^']+)'\)""#, in: html)
            .map { decodeEntities($0) }
        let coverURL = coverString.flatMap { URL(string: $0) }

        let summary = firstMatch(#"<p[^>]*class="watch__desc-text[^>]*>(.*?)</p>"#, in: html)
            .map { cleanText($0) } ?? ""

        let meta = parseMetaRows(in: html)
        let related = parseRelated(in: html)

        let code = firstMatch(#"x-data="player\(JSON\.parse\('(?:.*?)'\),\s*\d+,\s*'([^']*)'"#, in: html)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .flatMap { $0.isEmpty ? nil : $0 } ?? fallbackCode

        return VideoDetail(
            code: code,
            title: title.isEmpty ? code : title,
            coverURL: coverURL,
            episodes: episodes,
            summary: summary,
            meta: meta,
            related: related
        )
    }

    // MARK: - Cards / featured / sections

    private static func parseFeatured(in html: String) -> [FeaturedItem] {
        let pattern = #"<div[^>]*class="featured"[^>]*>.*?<img[^>]*class="featured__img"[^>]*src="([^"]+)"[^>]*>.*?<span[^>]*class="featured__dur"[^>]*>([^<]*)</span>.*?<a[^>]*class="[^"]*featured__link[^"]*"[^>]*href="([^"]+)"[^>]*>.*?<h2[^>]*class="featured__title"[^>]*>(.*?)</h2>"#
        let matches = allMatches(pattern, in: html)
        var seen = Set<String>()
        var result: [FeaturedItem] = []
        for m in matches {
            let cover = decodeEntities(m[1])
            let duration = cleanText(m[2])
            let path = cleanPath(m[3])
            let title = cleanText(m[4])
            guard path.hasPrefix("/"), cover.hasPrefix("http") else { continue }
            let code = extractCode(from: title, path: path)
            guard !code.isEmpty, seen.insert(code).inserted else { continue }
            result.append(FeaturedItem(
                code: code,
                title: title.isEmpty ? code : title,
                duration: duration,
                coverURL: URL(string: cover),
                detailPath: path
            ))
        }
        return result
    }

    private static func parseSections(in html: String) -> [VideoSection] {
        let titlePattern = #"<h2[^>]*class="section__title"[^>]*>\s*<i[^>]*>\s*</i>\s*(?:<span[^>]*>([^<]+)</span>|([^<]+?))\s*</h2>"#
        let ns = html as NSString
        guard let regex = try? NSRegularExpression(pattern: titlePattern, options: options) else { return [] }
        let titleMatches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))
        guard !titleMatches.isEmpty else {
            let cards = parseCards(in: html)
            return cards.isEmpty ? [] : [VideoSection(title: "视频", items: cards, recommId: nil, scenario: nil, genre: nil)]
        }

        var result: [VideoSection] = []
        var seenTitles = Set<String>()
        for (index, match) in titleMatches.enumerated() {
            var title = ""
            let spanRange = match.range(at: 1)
            let plainRange = match.range(at: 2)
            if spanRange.location != NSNotFound {
                title = cleanText(ns.substring(with: spanRange))
            } else if plainRange.location != NSNotFound {
                title = cleanText(ns.substring(with: plainRange))
            }
            guard !title.isEmpty, !title.contains("x-text") else { continue }
            let start = match.range.location + match.range.length
            let end = index + 1 < titleMatches.count ? titleMatches[index + 1].range.location : ns.length
            guard end > start else { continue }
            let chunk = ns.substring(with: NSRange(location: start, length: end - start))
            let cards = parseCards(in: chunk)
            guard !cards.isEmpty else { continue }
            let uniqueTitle = seenTitles.contains(title) ? "\(title) · \(result.count + 1)" : title
            seenTitles.insert(title)
            result.append(VideoSection(title: uniqueTitle, items: cards, recommId: nil, scenario: nil, genre: nil))
        }
        return result
    }

    private static func parseCards(in html: String) -> [VideoItem] {
        let pattern = #"<div[^>]*class="card"[^>]*>.*?<a[^>]*class="card__cover"[^>]*href="([^"]+)"[^>]*>.*?<img[^>]*class="card__img"[^>]*src="([^"]+)"[^>]*>.*?<span[^>]*class="card__dur"[^>]*>([^<]*)</span>.*?<h3[^>]*class="card__title"[^>]*>\s*<a[^>]*class="card__link"[^>]*href="([^"]+)"[^>]*>(.*?)</a>\s*</h3>"#
        let matches = allMatches(pattern, in: html)
        var seen = Set<String>()
        var items: [VideoItem] = []
        for m in matches {
            let path = cleanPath(m[1])
            let cover = decodeEntities(m[2])
            let duration = cleanText(m[3])
            let title = cleanText(m[5])
            guard path.hasPrefix("/"), cover.hasPrefix("http"), !title.isEmpty else { continue }
            let code = extractCode(from: title, path: path)
            guard !code.isEmpty, seen.insert(code).inserted else { continue }
            items.append(VideoItem(
                code: code,
                title: title,
                duration: duration,
                coverURL: URL(string: cover),
                detailPath: path
            ))
        }
        return items
    }

    private static func parseNextURL(in html: String) -> URL? {
        let patterns = [
            #"<a[^>]+href="([^"]+)"[^>]+rel="next""#,
            #"<a[^>]+rel="next"[^>]+href="([^"]+)""#
        ]
        for pattern in patterns {
            if let raw = firstMatch(pattern, in: html) {
                let decoded = decodeEntities(raw)
                if let url = URL(string: decoded, relativeTo: URL(string: "https://123av.com"))?.absoluteURL {
                    return url
                }
            }
        }
        return nil
    }

    // MARK: - Taxonomy pages

    static func parseTaxonomy(kind: TaxonomyKind, html: String) -> [TaxonomyLink] {
        let pattern: String
        switch kind {
        case .genres:
            pattern = #"<a[^>]*class="gchip"[^>]*href="([^"]+)"[^>]*>.*?<span[^>]*class="gchip__name"[^>]*>(.*?)</span>.*?<span[^>]*class="gchip__count"[^>]*>(.*?)</span>"#
        case .actresses:
            pattern = #"<a[^>]*class="actress__name"[^>]*href="([^"]+)"[^>]*>(.*?)</a>"#
        case .makers:
            pattern = #"<a[^>]*class="mcard"[^>]*href="([^"]+)"[^>]*>.*?<span[^>]*class="mcard__name"[^>]*>(.*?)</span>.*?<span[^>]*class="mcard__meta"[^>]*>(.*?)</span>"#
        case .series:
            pattern = #"<a[^>]*class="srow"[^>]*href="([^"]+)"[^>]*>.*?<span[^>]*class="srow__name"[^>]*>(.*?)</span>.*?<span[^>]*class="srow__meta"[^>]*>(.*?)</span>"#
        }
        let matches = allMatches(pattern, in: html)
        var seen = Set<String>()
        var links: [TaxonomyLink] = []
        for match in matches {
            let path = cleanPath(match[1])
            let title = cleanText(match[2])
            let subtitle = match.count > 3 ? cleanText(match[3]) : ""
            guard path.hasPrefix("/"), !title.isEmpty, seen.insert(path).inserted else { continue }
            links.append(TaxonomyLink(title: title, subtitle: subtitle, path: path))
        }
        return links
    }

    // MARK: - Detail helpers

    private static func parseEpisodes(in html: String) -> [Episode] {
        let pattern = #"x-data="player\(JSON\.parse\('(.*?)'\),\s*\d+,\s*'[^']*'"#
        guard let raw = firstMatch(pattern, in: html) else { return [] }
        let jsonString = decodeJSString(raw)
        guard let data = jsonString.data(using: .utf8) else { return [] }
        struct RawEpisode: Decodable {
            let number: Int?
            let name: String?
            let url: String
        }
        guard let rawEpisodes = try? JSONDecoder().decode([RawEpisode].self, from: data) else { return [] }
        return rawEpisodes.enumerated().compactMap { index, item in
            guard let url = URL(string: item.url) else { return nil }
            return Episode(number: item.number ?? (index + 1), name: item.name ?? "\(index + 1)", url: url)
        }
    }

    private static func parseMetaRows(in html: String) -> [MetaRow] {
        let pattern = #"<div[^>]*class="watch__info-row"[^>]*>\s*<dt[^>]*>(.*?)</dt>\s*<dd[^>]*>(.*?)</dd>\s*</div>"#
        let matches = allMatches(pattern, in: html)
        var rows: [MetaRow] = []
        for m in matches {
            let key = cleanText(m[1])
            var rawValue = m[2]
            rawValue = rawValue.replacingOccurrences(of: "</a>", with: ", ")
            let value = cleanText(rawValue).trimmingCharacters(in: CharacterSet(charactersIn: ", "))
            guard !key.isEmpty, !value.isEmpty else { continue }
            rows.append(MetaRow(key: key, value: value))
        }
        return rows
    }

    private static func parseRelated(in html: String) -> [VideoItem] {
        let pattern = #"<a[^>]*class="vside"[^>]*href="([^"]+)"[^>]*>.*?background-image:url\('([^']+)'\).*?<span[^>]*class="vside__dur"[^>]*>([^<]*)</span>.*?<span[^>]*class="vside__title"[^>]*>(.*?)</span>"#
        let matches = allMatches(pattern, in: html)
        var seen = Set<String>()
        var items: [VideoItem] = []
        for m in matches {
            let path = cleanPath(m[1])
            let cover = decodeEntities(m[2])
            let duration = cleanText(m[3])
            let title = cleanText(m[4])
            let code = extractCode(from: title, path: path)
            guard !code.isEmpty, seen.insert(code).inserted else { continue }
            items.append(VideoItem(
                code: code,
                title: title.isEmpty ? code : title,
                duration: duration,
                coverURL: URL(string: cover),
                detailPath: path
            ))
        }
        return items
    }

    // MARK: - String helpers

    private static func extractCode(from title: String, path: String) -> String {
        for separator in [" — ", " – ", " - "] {
            if let range = title.range(of: separator) {
                let candidate = String(title[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !candidate.isEmpty, candidate.count <= 64 {
                    return candidate
                }
            }
        }
        let last = path.split(separator: "/").last.map(String.init) ?? ""
        return last.removingPercentEncoding?.uppercased() ?? last.uppercased()
    }

    private static func cleanPath(_ raw: String) -> String {
        let decoded = decodeEntities(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        if let hashIndex = decoded.firstIndex(of: "#") {
            return String(decoded[..<hashIndex])
        }
        return decoded
    }

    private static func cleanText(_ raw: String) -> String {
        let noTags = stripTags(raw)
        return decodeEntities(noTags)
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func stripTags(_ input: String) -> String {
        input.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
    }

    static func decodeEntities(_ input: String) -> String {
        var s = input
        let map: [(String, String)] = [
            ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""),
            ("&#39;", "'"), ("&#x27;", "'"), ("&apos;", "'"), ("&nbsp;", " "),
            ("&hellip;", "…"), ("&mdash;", "—"), ("&ndash;", "–")
        ]
        for (key, value) in map {
            s = s.replacingOccurrences(of: key, with: value)
        }
        guard let regex = try? NSRegularExpression(pattern: "&#(x?)([0-9a-fA-F]+);") else { return s }
        let ns = s as NSString
        let matches = regex.matches(in: s, range: NSRange(location: 0, length: ns.length))
        for match in matches.reversed() {
            let isHex = ns.substring(with: match.range(at: 1)).lowercased() == "x"
            let digits = ns.substring(with: match.range(at: 2))
            guard let value = UInt32(digits, radix: isHex ? 16 : 10), let scalar = UnicodeScalar(value) else { continue }
            s = (s as NSString).replacingCharacters(in: match.range, with: String(scalar))
        }
        return s
    }

    static func decodeJSString(_ raw: String) -> String {
        var out = String.UnicodeScalarView()
        let scalars = Array(raw.unicodeScalars)
        var i = 0
        while i < scalars.count {
            let c = scalars[i]
            if c == "\\" && i + 1 < scalars.count {
                let n = scalars[i + 1]
                switch n {
                case "u":
                    if i + 5 < scalars.count {
                        let hex = scalars[(i + 2)...(i + 5)].map { String($0) }.joined()
                        if let value = UInt32(hex, radix: 16), let scalar = UnicodeScalar(value) {
                            out.append(scalar)
                            i += 6
                            continue
                        }
                    }
                    out.append("\\")
                    out.append("u")
                    i += 2
                case "n":
                    out.append("\n")
                    i += 2
                case "r":
                    out.append("\r")
                    i += 2
                case "t":
                    out.append("\t")
                    i += 2
                case "\\", "/", "\"", "'":
                    out.append(n)
                    i += 2
                default:
                    out.append(n)
                    i += 2
                }
            } else {
                out.append(c)
                i += 1
            }
        }
        return String(out)
    }

    private static func firstMatch(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges > 1,
              match.range(at: 1).location != NSNotFound else { return nil }
        return ns.substring(with: match.range(at: 1))
    }

    private static func allMatches(_ pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return [] }
        let ns = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        return matches.map { match in
            var groups: [String] = []
            for index in 0..<match.numberOfRanges {
                let range = match.range(at: index)
                groups.append(range.location == NSNotFound ? "" : ns.substring(with: range))
            }
            return groups
        }
    }
}
