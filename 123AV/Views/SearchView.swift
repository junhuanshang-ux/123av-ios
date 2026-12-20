import SwiftUI

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var items: [VideoItem] = []
    @Published var isLoading = false
    @Published var isLoadingNext = false
    @Published var errorMessage: String?
    @Published var lastKeyword = ""

    private var nextURL: URL?

    func search(keyword: String) async {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            items = []
            nextURL = nil
            errorMessage = nil
            lastKeyword = ""
            return
        }
        lastKeyword = trimmed
        isLoading = true
        errorMessage = nil
        nextURL = nil
        defer { isLoading = false }
        do {
            let page = try await SiteClient.shared.loadSearch(keyword: trimmed)
            items = page.items
            nextURL = page.nextURL
            if page.items.isEmpty {
                errorMessage = "没有找到相关视频"
            }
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
            // Keep current results.
        }
    }
}

struct SearchView: View {
    @StateObject private var viewModel = SearchViewModel()
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]
    private let suggestions = ["SNOS", "FC2-PPV", "1Pondo", "Caribbeancom", "S1", "MOODYZ"]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                searchBar

                if viewModel.isLoading && viewModel.items.isEmpty {
                    LoadingStateView(text: "正在搜索…")
                } else if viewModel.items.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(viewModel.errorMessage ?? "输入番号、标题或制作商开始搜索")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                        Text("热门搜索")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)], spacing: 10) {
                            ForEach(suggestions, id: \.self) { keyword in
                                Button {
                                    query = keyword
                                    Task { await viewModel.search(keyword: keyword) }
                                } label: {
                                    Text(keyword)
                                        .font(.footnote.weight(.medium))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(Theme.surface)
                                        .foregroundStyle(.white.opacity(0.88))
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 10)
                } else {
                    HStack {
                        Text("“\(viewModel.lastKeyword)” 的搜索结果")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                        Spacer()
                        Text("\(viewModel.items.count) 条")
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryText)
                    }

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

                    if viewModel.isLoadingNext {
                        ProgressView()
                            .tint(Theme.accent)
                            .padding(.vertical, 16)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("搜索")
        .navigationBarTitleDisplayMode(.large)
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.secondaryText)
            TextField("搜索番号、标题、制作商…", text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($searchFocused)
                .onSubmit {
                    Task { await viewModel.search(keyword: query) }
                }
            if !query.isEmpty {
                Button {
                    query = ""
                    Task { await viewModel.search(keyword: "") }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.secondaryText)
                }
                .buttonStyle(.plain)
            }
            Button("搜索") {
                Task { await viewModel.search(keyword: query) }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.accent)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Theme.border, lineWidth: 1)
        )
    }
}
