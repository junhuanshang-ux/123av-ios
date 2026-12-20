import SwiftUI

struct FavoritesView: View {
    @ObservedObject private var favorites = FavoritesStore.shared
    @State private var showClearConfirm = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("本机收藏")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                        Text("收藏保存在设备本地，不需要登录。")
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryText)
                    }
                    Spacer()
                    if !favorites.items.isEmpty {
                        Button("清空") {
                            showClearConfirm = true
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .buttonStyle(.plain)
                    }
                }

                if favorites.items.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "bookmark")
                            .font(.system(size: 36, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.25))
                        Text("还没有收藏")
                            .font(.headline)
                            .foregroundStyle(.white.opacity(0.9))
                        Text("在视频卡片右上角点书签即可保存到这里。")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 50)
                    .background(Theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                } else {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(favorites.items) { item in
                            NavigationLink {
                                VideoDetailView(item: item)
                            } label: {
                                VideoCard(item: item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("关于")
                        .font(.headline)
                        .foregroundStyle(.white)
                    infoRow(title: "数据来源", value: "123av.com / rec2.123av.com")
                    infoRow(title: "应用版本", value: appVersion)
                    infoRow(title: "播放方式", value: "原生 AVPlayer + HLS")
                    Text("本应用为第三方客户端，不存储或托管任何视频文件；所有内容均由上游站点实时提供。")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .lineSpacing(3)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("我的")
        .navigationBarTitleDisplayMode(.large)
        .alert("清空全部收藏？", isPresented: $showClearConfirm) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                favorites.clear()
            }
        } message: {
            Text("此操作无法撤销。")
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private func infoRow(title: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
            Spacer()
            Text(value)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.trailing)
        }
    }
}
