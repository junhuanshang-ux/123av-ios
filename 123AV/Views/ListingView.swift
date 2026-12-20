import SwiftUI

enum ListingMode: String, Hashable {
    case new
    case hot

    var title: String {
        switch self {
        case .new: return "新"
        case .hot: return "热门"
        }
    }

    var path: String {
        switch self {
        case .new: return "/cn/new"
        case .hot: return "/cn/hot"
        }
    }
}

@MainActor
final class ListingViewModel: ObservableObject {
    @Published var items: [VideoItem] = []
    @Published var isLoading = false
    @Published var isLoadingNext = false
    @Published var errorMessage: String?

    private var nextURL: URL?
    private var currentPath: String?

    func loadInitial(title: String, path: String, force: Bool = false) async {
        if currentPath == path && !items.isEmpty && !force { return }
        currentPath = path
        isLoading = true
        errorMessage = nil
        nextURL = nil
        defer { isLoading = false }
        do {
            let page = try await SiteClient.shared.loadListing(path: path, force: force)
            items = page.items
            nextURL = page.nextURL
        } catch {
            items = []
            errorMessage = error.localizedDescription
        }
    }

    func loadNext() async {
        guard let nextURL, !isLoadingNext, !isLoading else { return }
        isLoadingNext = true
        defer { isLoadingNext = false }
        do {
            let page = try await SiteClient.shared.loadListing(url: nextURL)
            let existing = Set(items.map { $0.code.uppercased() })
            items.append(contentsOf: page.items.filter { !existing.contains($0.code.uppercased()) })
            self.nextURL = page.nextURL
        } catch {
            // Keep current items and allow another attempt.
        }
    }
}

struct ListingView: View {
    let title: String
    let path: String

    @StateObject private var viewModel = ListingViewModel()
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    init(mode: ListingMode) {
        self.title = mode.title
        self.path = mode.path
    }

    init(title: String, path: String) {
        self.title = title
        self.path = path
    }

    var body: some View {
        ScrollView {
            CategoryNavBar()
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 4)

            if viewModel.isLoading && viewModel.items.isEmpty {
                LoadingStateView(text: "正在加载\(title)…")
                    .padding(.top, 80)
            } else if let message = viewModel.errorMessage, viewModel.items.isEmpty {
                ErrorStateView(message: message) {
                    Task { await viewModel.loadInitial(title: title, path: path, force: true) }
                }
                .padding(.top, 80)
            } else {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(viewModel.items) { item in
                        NavigationLink {
                            VideoDetailView(item: item)
                        } label: {
                            VideoCard(item: item)
                        }
                        .buttonStyle(.plain)
                        .onAppear {
                            if item.code == viewModel.items.last?.code {
                                Task { await viewModel.loadNext() }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)

                if viewModel.isLoadingNext {
                    ProgressView()
                        .tint(Theme.accent)
                        .padding(.bottom, 24)
                }
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
        .task(id: path) {
            await viewModel.loadInitial(title: title, path: path)
        }
        .refreshable {
            await viewModel.loadInitial(title: title, path: path, force: true)
        }
    }
}
