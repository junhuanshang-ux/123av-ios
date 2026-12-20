import SwiftUI
import Combine

struct FeaturedCarousel: View {
    let items: [FeaturedItem]

    @State private var index = 0
    private let timer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        TabView(selection: $index) {
            ForEach(Array(items.enumerated()), id: \.element.id) { offset, item in
                NavigationLink {
                    VideoDetailView(item: item.asVideoItem)
                } label: {
                    ZStack(alignment: .bottomLeading) {
                        RemoteImage(url: item.coverURL)
                            .frame(height: 224)
                            .clipped()
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.15), .black.opacity(0.88)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.code)
                                .font(.title2.weight(.heavy))
                                .foregroundStyle(.white)
                            if item.title != item.code {
                                Text(item.title)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.78))
                                    .lineLimit(2)
                            }
                        }
                        .padding(16)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(alignment: .bottomTrailing) {
                        Text(item.duration)
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(.black.opacity(0.7))
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                            .padding(12)
                    }
                    .padding(.bottom, 22)
                    .padding(.horizontal, 2)
                }
                .buttonStyle(.plain)
                .tag(offset)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .always))
        .frame(height: 250)
        .onReceive(timer) { _ in
            guard items.count > 1 else { return }
            withAnimation(.easeInOut(duration: 0.35)) {
                index = (index + 1) % items.count
            }
        }
    }
}
