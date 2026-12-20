import SwiftUI

struct PlayerPlaylistView: View {
    let episodes: [Episode]
    let currentEpisodeIndex: Int
    let related: [VideoItem]
    let onSelectEpisode: (Int) -> Void
    let onSelectVideo: (VideoItem) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !episodes.isEmpty {
                        sectionHeader("剧集", subtitle: "\(episodes.count) 集")
                        VStack(spacing: 8) {
                            ForEach(Array(episodes.enumerated()), id: \.element.id) { index, episode in
                                Button {
                                    onSelectEpisode(index)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 12) {
                                        Text("\(index + 1)")
                                            .font(.caption.weight(.bold).monospacedDigit())
                                            .foregroundStyle(.white)
                                            .frame(width: 28, height: 28)
                                            .background(index == currentEpisodeIndex ? Theme.accent : Theme.surfaceElevated)
                                            .clipShape(Circle())
                                        Text(episode.name.isEmpty ? "第 \(index + 1) 集" : episode.name)
                                            .font(.footnote.weight(.medium))
                                            .foregroundStyle(.white.opacity(0.92))
                                            .lineLimit(1)
                                        Spacer()
                                        if index == currentEpisodeIndex {
                                            Image(systemName: "waveform")
                                                .foregroundStyle(Theme.accent)
                                        }
                                    }
                                    .padding(12)
                                    .background(index == currentEpisodeIndex ? Theme.accent.opacity(0.12) : Theme.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !related.isEmpty {
                        sectionHeader("播放列表", subtitle: "相关视频")
                        VStack(spacing: 10) {
                            ForEach(related) { item in
                                Button {
                                    onSelectVideo(item)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 12) {
                                        RemoteImage(url: item.coverURL)
                                            .frame(width: 104, height: 58)
                                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(item.displayTitle)
                                                .font(.footnote.weight(.medium))
                                                .foregroundStyle(.white.opacity(0.9))
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                            if !item.duration.isEmpty {
                                                Text(item.duration)
                                                    .font(.caption2.monospacedDigit())
                                                    .foregroundStyle(Theme.secondaryText)
                                            }
                                        }
                                        Spacer()
                                        Image(systemName: "play.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(Theme.accent)
                                    }
                                    .padding(10)
                                    .background(Theme.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("播放列表")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.accent)
                }
            }
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func sectionHeader(_ title: String, subtitle: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(Theme.secondaryText)
            Spacer()
        }
    }
}
