import SwiftUI

struct VideoCard: View {
    let item: VideoItem

    @ObservedObject private var favorites = FavoritesStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RemoteImage(url: item.coverURL)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .overlay(alignment: .topTrailing) {
                Button {
                    favorites.toggle(item)
                } label: {
                    Image(systemName: favorites.contains(item) ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(favorites.contains(item) ? Theme.accent : .white)
                        .frame(width: 30, height: 30)
                        .background(.black.opacity(0.55))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .padding(7)
            }
            .overlay(alignment: .bottomTrailing) {
                if !item.duration.isEmpty {
                    Text(item.duration)
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.black.opacity(0.72))
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .padding(7)
                }
            }

            Text(item.displayTitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
