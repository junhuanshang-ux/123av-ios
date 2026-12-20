import SwiftUI

enum Theme {
    static let background = Color(red: 0.043, green: 0.043, blue: 0.059)
    static let surface = Color(red: 0.094, green: 0.094, blue: 0.118)
    static let surfaceElevated = Color(red: 0.125, green: 0.125, blue: 0.153)
    static let accent = Color(red: 1.0, green: 0.176, blue: 0.333)
    static let secondaryText = Color.white.opacity(0.62)
    static let border = Color.white.opacity(0.08)
}

struct LogoView: View {
    var body: some View {
        HStack(spacing: 0) {
            Text("123")
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundStyle(.white)
            Text("AV")
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundStyle(Theme.accent)
            Circle()
                .fill(Theme.accent)
                .frame(width: 5, height: 5)
                .offset(y: 4)
                .padding(.leading, 2)
        }
        .accessibilityLabel("123AV")
    }
}

struct SectionHeader: View {
    let title: String

    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(Theme.accent)
                .frame(width: 3, height: 18)
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
            Spacer()
        }
    }
}

struct LoadingStateView: View {
    let text: String

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(Theme.accent)
            Text(text)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity, minHeight: 180)
    }
}

struct ErrorStateView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text(message)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Button("重试", action: retry)
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 22)
                .padding(.vertical, 10)
                .background(Theme.accent)
                .foregroundStyle(.white)
                .clipShape(Capsule())
        }
        .frame(maxWidth: .infinity, minHeight: 220)
    }
}
