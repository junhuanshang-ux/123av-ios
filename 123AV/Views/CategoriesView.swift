import SwiftUI

enum CategoryRoute: String, Hashable, CaseIterable {
    case new
    case hot
    case recent
    case trend
    case kind
    case collection
    case amateur
    case uncensored

    var title: String {
        switch self {
        case .new: return "新"
        case .hot: return "热门"
        case .recent: return "最近"
        case .trend: return "趋势"
        case .kind: return "类型"
        case .collection: return "集合"
        case .amateur: return "业余"
        case .uncensored: return "无码"
        }
    }
}

struct CategoryLink: Identifiable, Hashable {
    let title: String
    let path: String
    var id: String { path }
}

enum CategoryLinks {
    static let kind: [CategoryLink] = [
        CategoryLink(title: "有码", path: "/cn/censored"),
        CategoryLink(title: "无码", path: "/cn/uncensored"),
        CategoryLink(title: "无码泄露", path: "/cn/uncensored-leaked")
    ]

    static let amateur: [CategoryLink] = [
        CategoryLink(title: "SIRO", path: "/cn/tags/siro"),
        CategoryLink(title: "LUXU", path: "/cn/tags/259luxu"),
        CategoryLink(title: "200GANA", path: "/cn/tags/200gana"),
        CategoryLink(title: "PRESTIGE", path: "/cn/tags/prestige-premium"),
        CategoryLink(title: "ORECO", path: "/cn/tags/230oreco"),
        CategoryLink(title: "S-CUTE", path: "/cn/makers/s-cute"),
        CategoryLink(title: "ARA", path: "/cn/tags/261ara"),
        CategoryLink(title: "390JAC", path: "/cn/tags/390jac")
    ]

    static let uncensored: [CategoryLink] = [
        CategoryLink(title: "FC2", path: "/cn/makers/fc2"),
        CategoryLink(title: "HEYZO", path: "/cn/makers/heyzo"),
        CategoryLink(title: "1pondo", path: "/cn/makers/1pondo"),
        CategoryLink(title: "Caribbeancom", path: "/cn/makers/caribbeancom"),
        CategoryLink(title: "10musume", path: "/cn/makers/10musume"),
        CategoryLink(title: "Pacopacomama", path: "/cn/makers/pacopacomama"),
        CategoryLink(title: "Tokyo Hot", path: "/cn/makers/tokyo-hot"),
        CategoryLink(title: "XXX-AV", path: "/cn/makers/xxx-av")
    ]
}

struct CategoryNavBar: View {
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CategoryRoute.allCases, id: \.self) { route in
                    NavigationLink {
                        CategoryDestinationView(route: route)
                    } label: {
                        Text(route.title)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.9))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(Theme.surface)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct CategoryDestinationView: View {
    let route: CategoryRoute

    var body: some View {
        switch route {
        case .new:
            ListingView(title: "新", path: "/cn/new")
        case .hot:
            ListingView(title: "热门", path: "/cn/hot")
        case .recent:
            ListingView(title: "最近", path: "/cn/recent")
        case .trend:
            TrendView()
        case .kind:
            LinkGroupView(title: "类型", links: CategoryLinks.kind)
        case .collection:
            CollectionView()
        case .amateur:
            LinkGroupView(title: "业余", links: CategoryLinks.amateur)
        case .uncensored:
            LinkGroupView(title: "无码", links: CategoryLinks.uncensored)
        }
    }
}

struct TrendView: View {
    @State private var selection = 0

    private let options: [(title: String, path: String)] = [
        ("今天", "/cn/all?sort=today"),
        ("本周", "/cn/all?sort=week"),
        ("本月", "/cn/all?sort=month")
    ]

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $selection) {
                ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                    Text(option.title).tag(index)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            ListingView(title: "趋势 · \(options[selection].title)", path: options[selection].path)
                .id(selection)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("趋势")
        .navigationBarTitleDisplayMode(.large)
    }
}

struct LinkGroupView: View {
    let title: String
    let links: [CategoryLink]

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(links) { link in
                    NavigationLink {
                        ListingView(title: link.title, path: link.path)
                    } label: {
                        HStack {
                            Text(link.title)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.92))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.secondaryText)
                        }
                        .padding(14)
                        .background(Theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
    }
}

struct CollectionView: View {
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(TaxonomyKind.allCases, id: \.self) { kind in
                    NavigationLink {
                        TaxonomyListView(kind: kind)
                    } label: {
                        HStack {
                            Text(kind.title)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.92))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.secondaryText)
                        }
                        .padding(14)
                        .background(Theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("集合")
        .navigationBarTitleDisplayMode(.large)
    }
}

@MainActor
final class TaxonomyViewModel: ObservableObject {
    @Published var links: [TaxonomyLink] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private var loadedKind: TaxonomyKind?

    func load(kind: TaxonomyKind, force: Bool = false) async {
        if loadedKind == kind && !links.isEmpty && !force { return }
        loadedKind = kind
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            guard let url = URL(string: kind.path, relativeTo: SiteClient.baseURL)?.absoluteURL else {
                throw AppError.badURL
            }
            let html = try await SiteClient.shared.fetchHTML(url: url)
            links = HTMLParser.parseTaxonomy(kind: kind, html: html)
            if links.isEmpty {
                errorMessage = "没有解析到列表"
            }
        } catch {
            links = []
            errorMessage = error.localizedDescription
        }
    }
}

struct TaxonomyListView: View {
    let kind: TaxonomyKind

    @StateObject private var viewModel = TaxonomyViewModel()

    var body: some View {
        ScrollView {
            if viewModel.isLoading && viewModel.links.isEmpty {
                LoadingStateView(text: "正在加载\(kind.title)…")
                    .padding(.top, 80)
            } else if let message = viewModel.errorMessage, viewModel.links.isEmpty {
                ErrorStateView(message: message) {
                    Task { await viewModel.load(kind: kind, force: true) }
                }
                .padding(.top, 80)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(viewModel.links) { link in
                        NavigationLink {
                            ListingView(title: link.title, path: link.path)
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(link.title)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(.white.opacity(0.92))
                                        .lineLimit(1)
                                    if !link.subtitle.isEmpty {
                                        Text(link.subtitle)
                                            .font(.caption2)
                                            .foregroundStyle(Theme.secondaryText)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Theme.secondaryText)
                            }
                            .padding(12)
                            .background(Theme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.large)
        .task(id: kind) {
            await viewModel.load(kind: kind)
        }
        .refreshable {
            await viewModel.load(kind: kind, force: true)
        }
    }
}
