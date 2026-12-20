import SwiftUI
import UIKit

struct PlayerBufferingOverlay: View {
    let isStalled: Bool
    let onRetry: () -> Void
    let onUseWebFallback: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            if isStalled {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.yellow)
                Text("加载时间较长")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                Text("网络较慢或播放源暂时没有响应")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.75))
                HStack(spacing: 10) {
                    Button("重试", action: onRetry)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Theme.accent)
                        .clipShape(Capsule())
                    Button("内嵌播放", action: onUseWebFallback)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(.white.opacity(0.16))
                        .clipShape(Capsule())
                }
            } else {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(1.15)
                Text("缓冲中…")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.86))
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
        .background(.black.opacity(0.68))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .buttonStyle(.plain)
    }
}

struct PlayerErrorOverlay: View {
    let message: String
    let onRetry: () -> Void
    let onUseWebFallback: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text("播放遇到问题")
                .font(.headline)
                .foregroundStyle(.white)
            Text(message)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
            HStack(spacing: 10) {
                Button("重试", action: onRetry)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(Theme.accent)
                    .clipShape(Capsule())
                Button("内嵌播放", action: onUseWebFallback)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(.white.opacity(0.14))
                    .clipShape(Capsule())
            }
        }
        .padding(20)
        .frame(maxWidth: 300)
        .background(.black.opacity(0.84))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.border, lineWidth: 1)
        )
        .buttonStyle(.plain)
    }
}

struct PlayerHUDView: View {
    let hud: PlayerHUD

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: hud.icon)
                .font(.system(size: 15, weight: .semibold))
            Text(hud.text)
                .font(.footnote.weight(.semibold).monospacedDigit())
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.black.opacity(0.74))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
    }
}

struct PlayerScreenshotPreview: View {
    let image: UIImage
    let message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 150)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            if let message {
                Text(message)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .padding(8)
        .background(.black.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.border, lineWidth: 1))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .padding(14)
        .allowsHitTesting(false)
    }
}

struct PlayerSubtitleOverlay: View {
    let text: String
    let isFullscreen: Bool

    var body: some View {
        Text(text)
            .font(.system(size: isFullscreen ? 18 : 14, weight: .semibold))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .lineSpacing(2)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(.black.opacity(0.56))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .padding(.horizontal, 24)
            .padding(.bottom, isFullscreen ? 92 : 58)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .allowsHitTesting(false)
    }
}
