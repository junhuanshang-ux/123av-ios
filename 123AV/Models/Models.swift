import Foundation

struct VideoItem: Identifiable, Codable, Hashable {
    let code: String
    let title: String
    let duration: String
    let coverURL: URL?
    let detailPath: String

    var id: String { code }
    var detailURL: URL? { URL(string: "https://123av.com" + detailPath) }
    var displayTitle: String { title.isEmpty ? code : title }
}

struct VideoSection: Identifiable, Codable, Hashable {
    let title: String
    let items: [VideoItem]
    let recommId: String?
    let scenario: String?
    let genre: String?

    var id: String { title }
}

struct FeaturedItem: Identifiable, Codable, Hashable {
    let code: String
    let title: String
    let duration: String
    let coverURL: URL?
    let detailPath: String

    var id: String { code }
    var detailURL: URL? { URL(string: "https://123av.com" + detailPath) }

    var asVideoItem: VideoItem {
        VideoItem(code: code, title: title, duration: duration, coverURL: coverURL, detailPath: detailPath)
    }
}

struct HomeData: Codable {
    let featured: [FeaturedItem]
    let sections: [VideoSection]
}

struct ListingPage: Codable {
    let items: [VideoItem]
    let nextURL: URL?
}

struct Episode: Codable, Hashable, Identifiable {
    let number: Int
    let name: String
    let url: URL

    var id: String { "\(number)-\(url.absoluteString)" }
}

struct MetaRow: Codable, Hashable, Identifiable {
    let key: String
    let value: String

    var id: String { key + "|" + value }
}

struct VideoDetail: Codable, Hashable {
    let code: String
    let title: String
    let coverURL: URL?
    let episodes: [Episode]
    let summary: String
    let meta: [MetaRow]
    let related: [VideoItem]
}

struct TaxonomyLink: Identifiable, Hashable {
    let title: String
    let subtitle: String
    let path: String

    var id: String { path }
}

enum TaxonomyKind: String, Hashable, CaseIterable {
    case genres
    case actresses
    case makers
    case series

    var title: String {
        switch self {
        case .genres: return "类别"
        case .actresses: return "女演员"
        case .makers: return "制作商"
        case .series: return "系列"
        }
    }

    var path: String {
        switch self {
        case .genres: return "/cn/genres"
        case .actresses: return "/cn/actresses"
        case .makers: return "/cn/makers"
        case .series: return "/cn/series"
        }
    }
}

struct StreamInfo: Codable, Hashable {
    let stream: URL
    let vtt: URL?
    let referer: URL?
}

struct SubtitleCue: Hashable, Identifiable {
    let id = UUID()
    let start: Double
    let end: Double
    let text: String
}

struct SubtitleMatch {
    let language: String
    let sourceTitle: String
    let cues: [SubtitleCue]
}

enum AppError: LocalizedError {
    case badURL
    case badStatus(Int)
    case decoding(String)
    case empty(String)

    var errorDescription: String? {
        switch self {
        case .badURL:
            return "地址无效"
        case .badStatus(let code):
            return "服务器返回 \(code)"
        case .decoding(let message):
            return "数据解析失败：\(message)"
        case .empty(let message):
            return message
        }
    }
}
