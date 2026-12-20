import SwiftUI

@MainActor
final class DetailViewModel: ObservableObject {
    @Published var detail: VideoDetail?
    @Published var similar: [VideoItem] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var episodeIndex = 0
    @Published var streamInfo: StreamInfo?
    @Published var isResolvingStream = false
    @Published var streamError: String?
    @Published var forceWebFallback = false

    private var loadedCode: String?

    func load(item: VideoItem, force: Bool = false) async {
        if loadedCode == item.code && detail != nil && !force { return }
        if loadedCode != item.code {
            detail = nil
            similar = []
        }
        loadedCode = item.code
        isLoading = true
        errorMessage = nil
        streamInfo = nil
        streamError = nil
        forceWebFallback = false
        episodeIndex = 0
        defer { isLoading = false }
        let requestedCode = item.code
        do {
            let loaded = try await SiteClient.shared.loadDetail(path: item.detailPath, fallbackCode: item.code)
            guard loadedCode == requestedCode else { return }
            detail = loaded

            Task { [weak self] in
                guard let self else { return }
                await self.resolveCurrentEpisode()
            }
            Task { [weak self] in
                guard let self else { return }
                if let remoteSimilar = try? await RecClient.shared.loadSimilar(code: requestedCode, count: 12),
                   self.loadedCode == requestedCode {
                    self.similar = remoteSimilar
                }
            }
        } catch {
            if loadedCode == requestedCode {
                errorMessage = error.localizedDescription
            }
        }
    }

    func selectEpisode(_ index: Int) {
        guard let detail, index >= 0, index < detail.episodes.count, index != episodeIndex else { return }
        episodeIndex = index
        Task { await resolveCurrentEpisode() }
    }

    func useWebFallback() {
        forceWebFallback = true
    }

    func resolveCurrentEpisode() async {
        guard let detail, episodeIndex < detail.episodes.count else {
            streamInfo = nil
            return
        }
        let episode = detail.episodes[episodeIndex]
        streamInfo = nil
        streamError = nil
        forceWebFallback = false
        isResolvingStream = true
        defer { isResolvingStream = false }
        do {
            let info = try await StreamResolver.shared.resolve(episodeURL: episode.url)
            guard !Task.isCancelled else { return }
            if let current = self.detail,
               self.episodeIndex < current.episodes.count,
               current.episodes[self.episodeIndex].id == episode.id {
                self.streamInfo = info
            }
        } catch {
            if !Task.isCancelled {
                streamError = error.localizedDescription
            }
        }
    }
}

struct VideoDetailView: View {
    @State private var currentItem: VideoItem

    @StateObject private var viewModel = DetailViewModel()
    @ObservedObject private var favorites = FavoritesStore.shared
    @Environment(\.openURL) private var openURL
    @State private var descriptionExpanded = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    init(item: VideoItem) {
        _currentItem = State(initialValue: item)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Color.clear
                        .frame(height: 0)
                        .id("top")

                    playerSection

                    if let detail = viewModel.detail {
                        if detail.episodes.count > 1 {
                            episodePicker(detail)
                        }

                        Text(detail.title)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .lineSpacing(3)

                        statsRow(detail)
                        actionRow(detail)

                        if !detail.summary.isEmpty {
                            summarySection(detail.summary)
                        }

                        if !detail.meta.isEmpty {
                            metaSection(detail.meta)
                        }

                        let related = filtered(detail.related)
                        if !related.isEmpty {
                            relatedSection(related)
                        }

                        let similar = filtered(viewModel.similar)
                        if !similar.isEmpty {
                            similarSection(similar)
                        }
                    } else if viewModel.isLoading {
                        LoadingStateView(text: "正在加载详情…")
                    } else if let message = viewModel.errorMessage {
                        ErrorStateView(message: message) {
                            Task { await viewModel.load(item: currentItem, force: true) }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 30)
            }
            .onChange(of: currentItem.code) { _ in
                withAnimation(.easeInOut(duration: 0.2)) {
                    proxy.scrollTo("top", anchor: .top)
                }
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(currentItem.code)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: currentItem.code) {
            await viewModel.load(item: currentItem)
        }
        .refreshable {
            await viewModel.load(item: currentItem, force: true)
        }
    }

    // MARK: - Player

    @ViewBuilder
    private var playerSection: some View {
        ZStack {
            Color.black
            if let detail = viewModel.detail, viewModel.episodeIndex < detail.episodes.count {
                let episode = detail.episodes[viewModel.episodeIndex]
                if let info = viewModel.streamInfo, !viewModel.forceWebFallback {
                    PlayerView(
                        streamInfo: info,
                        title: detail.title,
                        code: detail.code,
                        progressKey: "\(detail.code)|\(episode.number)",
                        episodes: detail.episodes,
                        currentEpisodeIndex: viewModel.episodeIndex,
                        related: playlistItems(detail: detail),
                        onSelectEpisode: { index in
                            viewModel.selectEpisode(index)
                        },
                        onSelectVideo: { item in
                            currentItem = item
                        },
                        onUseWebFallback: {
                            viewModel.useWebFallback()
                        }
                    )
                    .id("\(detail.code)-\(episode.id)-\(info.stream.absoluteString)")
                } else if viewModel.streamError != nil || viewModel.forceWebFallback {
                    WebPlayerView(url: episode.url)
                        .id(episode.id)
                } else {
                    RemoteImage(url: detail.coverURL)
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(1.2)
                }
            } else {
                RemoteImage(url: currentItem.coverURL)
            }
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(alignment: .bottomLeading) {
            if viewModel.streamError != nil || viewModel.forceWebFallback {
                Text(viewModel.streamError != nil ? "原生播放失败，已切换内嵌播放" : "已切换内嵌播放")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.black.opacity(0.72))
                    .clipShape(Capsule())
                    .padding(8)
            }
        }
    }

    private func filtered(_ items: [VideoItem]) -> [VideoItem] {
        items.filter { $0.code.caseInsensitiveCompare(currentItem.code) != .orderedSame }
    }

    private func playlistItems(detail: VideoDetail) -> [VideoItem] {
        var seen = Set<String>()
        var items: [VideoItem] = []
        for item in detail.related + viewModel.similar {
            if item.code.caseInsensitiveCompare(currentItem.code) == .orderedSame { continue }
            if seen.insert(item.code.uppercased()).inserted {
                items.append(item)
            }
        }
        return items
    }

    private func episodePicker(_ detail: VideoDetail) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Text("选集")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                ForEach(Array(detail.episodes.enumerated()), id: \.element.id) { index, episode in
                    Button {
                        viewModel.selectEpisode(index)
                    } label: {
                        Text(episode.name.isEmpty ? "\(index + 1)" : episode.name)
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(index == viewModel.episodeIndex ? Theme.accent : Theme.surface)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Detail content

    private func statsRow(_ detail: VideoDetail) -> some View {
        HStack(spacing: 12) {
            if let duration = detail.meta.first(where: { $0.key == "时长" })?.value, !duration.isEmpty {
                Label(duration, systemImage: "clock")
            }
            if let date = detail.meta.first(where: { $0.key == "发布日期" })?.value, !date.isEmpty {
                Label(date, systemImage: "calendar")
            }
            Spacer()
        }
        .font(.caption)
        .foregroundStyle(Theme.secondaryText)
    }

    private func actionRow(_ detail: VideoDetail) -> some View {
        HStack(spacing: 10) {
            Button {
                favorites.toggle(currentItem)
            } label: {
                Label(favorites.contains(currentItem) ? "已收藏" : "收藏", systemImage: favorites.contains(currentItem) ? "bookmark.fill" : "bookmark")
                    .font(.footnote.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(Theme.surface)
                    .foregroundStyle(favorites.contains(currentItem) ? Theme.accent : .white)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)

            if let url = currentItem.detailURL {
                Button {
                    openURL(url)
                } label: {
                    Label("Safari", systemImage: "safari")
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Theme.surface)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            if let url = currentItem.detailURL {
                ShareLink(item: url) {
                    Label("分享", systemImage: "square.and.arrow.up")
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Theme.surface)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func summarySection(_ summary: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("详情")
                .font(.headline)
                .foregroundStyle(.white)
            Text(summary)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.82))
                .lineSpacing(4)
                .lineLimit(descriptionExpanded ? nil : 4)
            Button(descriptionExpanded ? "收起" : "查看更多") {
                withAnimation(.easeInOut(duration: 0.2)) {
                    descriptionExpanded.toggle()
                }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.accent)
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func metaSection(_ rows: [MetaRow]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("信息")
                .font(.headline)
                .foregroundStyle(.white)
            ForEach(rows) { row in
                HStack(alignment: .top, spacing: 12) {
                    Text(row.key)
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: 62, alignment: .leading)
                    Text(row.value)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.88))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func relatedSection(_ items: [VideoItem]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "相关视频")
            LazyVStack(spacing: 10) {
                ForEach(items) { related in
                    Button {
                        currentItem = related
                    } label: {
                        CompactVideoRow(item: related)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func similarSection(_ items: [VideoItem]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "你可能喜欢")
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(items) { similar in
                    Button {
                        currentItem = similar
                    } label: {
                        VideoCard(item: similar)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct CompactVideoRow: View {
    let item: VideoItem

    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                RemoteImage(url: item.coverURL)
                    .frame(width: 124, height: 70)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                if !item.duration.isEmpty {
                    Text(item.duration)
                        .font(.system(size: 9, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(.black.opacity(0.72))
                        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                        .padding(5)
                }
            }
            Text(item.displayTitle)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(3)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
