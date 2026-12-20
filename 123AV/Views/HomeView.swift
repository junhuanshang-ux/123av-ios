import SwiftUI

@MainActor
final class HomeViewModel: ObservableObject {
    @Published var featured: [FeaturedItem] = []
    @Published var sections: [VideoSection] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var loadingMore: Set<Int> = []

    private var hasLoaded = false
    private var recommendations: [VideoSection] = []

    func load(force: Bool = false) async {
        if hasLoaded && !force { return }
        if sections.isEmpty {
            isLoading = true
        }
        errorMessage = nil

        do {
            let htmlData = try await SiteClient.shared.loadHomeHTML(force: force)
            featured = htmlData.featured
            sections = mergeSections(preferred: recommendations, fallback: htmlData.sections)
            hasLoaded = true
            isLoading = false

            Task { [weak self] in
                guard let self else { return }
                if let remote = try? await RecClient.shared.loadHomeSections(force: force), !remote.isEmpty {
                    self.recommendations = remote
                    self.sections = self.mergeSections(preferred: remote, fallback: htmlData.sections)
                }
            }
        } catch {
            isLoading = false
            if sections.isEmpty {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func mergeSections(preferred: [VideoSection], fallback: [VideoSection]) -> [VideoSection] {
        var result = preferred
        let existing = Set(result.map { $0.title })
        for section in fallback where !existing.contains(section.title) {
            result.append(section)
        }
        return result.isEmpty ? fallback : result
    }

    func loadMore(sectionIndex: Int) async {
        guard sectionIndex < sections.count,
              let recommId = sections[sectionIndex].recommId,
              !loadingMore.contains(sectionIndex) else { return }
        loadingMore.insert(sectionIndex)
        defer { loadingMore.remove(sectionIndex) }
        do {
            let result = try await RecClient.shared.loadMore(recommId: recommId, count: 8)
            guard sectionIndex < sections.count else { return }
            let old = sections[sectionIndex]
            var items = old.items
            let existing = Set(items.map { $0.code.uppercased() })
            items.append(contentsOf: result.items.filter { !existing.contains($0.code.uppercased()) })
            sections[sectionIndex] = VideoSection(
                title: old.title,
                items: items,
                recommId: result.recommId,
                scenario: old.scenario,
                genre: old.genre
            )
        } catch {
            // Keep the existing items; the user can tap again.
        }
    }
}

struct HomeView: View {
    @StateObject private var viewModel = HomeViewModel()
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                CategoryNavBar()

                if viewModel.isLoading && viewModel.sections.isEmpty {
                    LoadingStateView(text: "正在加载首页…")
                } else if let message = viewModel.errorMessage, viewModel.sections.isEmpty {
                    ErrorStateView(message: message) {
                        Task { await viewModel.load(force: true) }
                    }
                } else {
                    if !viewModel.featured.isEmpty {
                        FeaturedCarousel(items: viewModel.featured)
                    }

                    ForEach(Array(viewModel.sections.enumerated()), id: \.element.id) { index, section in
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeader(title: section.title)
                            LazyVGrid(columns: columns, spacing: 16) {
                                ForEach(section.items) { item in
                                    NavigationLink {
                                        VideoDetailView(item: item)
                                    } label: {
                                        VideoCard(item: item)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            if section.recommId != nil {
                                Button {
                                    Task { await viewModel.loadMore(sectionIndex: index) }
                                } label: {
                                    HStack(spacing: 8) {
                                        if viewModel.loadingMore.contains(index) {
                                            ProgressView()
                                                .tint(.white)
                                                .scaleEffect(0.8)
                                        }
                                        Text(viewModel.loadingMore.contains(index) ? "加载中…" : "加载更多")
                                            .font(.footnote.weight(.semibold))
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(Theme.surface)
                                    .foregroundStyle(.white.opacity(0.88))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .disabled(viewModel.loadingMore.contains(index))
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                LogoView()
            }
        }
        .task {
            await viewModel.load()
        }
        .refreshable {
            await viewModel.load(force: true)
        }
    }
}
