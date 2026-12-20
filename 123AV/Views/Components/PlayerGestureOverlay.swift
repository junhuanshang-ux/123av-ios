import SwiftUI
import UIKit

struct PlayerGestureOverlay: View {
    @ObservedObject var viewModel: PlayerViewModel

    @State private var dragMode: DragMode = .none
    @State private var dragStartTime: Double = 0
    @State private var dragStartVolume: Float = 0
    @State private var dragStartBrightness: CGFloat = 0
    @State private var lastTapTime: Date = .distantPast
    @State private var lastTapLocation: CGPoint = .zero

    private enum DragMode {
        case none
        case seek
        case volume
        case brightness
    }

    private var screen: UIScreen? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.screen
    }

    var body: some View {
        GeometryReader { geometry in
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .local)
                        .onChanged { value in
                            handleChanged(value, size: geometry.size)
                        }
                        .onEnded { value in
                            handleEnded(value, size: geometry.size)
                        }
                )
        }
    }

    private func handleChanged(_ value: DragGesture.Value, size: CGSize) {
        let translation = value.translation
        if dragMode == .none {
            let distance = hypot(translation.width, translation.height)
            guard distance > 10 else { return }
            if abs(translation.width) > abs(translation.height) {
                dragMode = .seek
                dragStartTime = viewModel.currentTime
                viewModel.beginScrubbing()
            } else if value.startLocation.x < size.width / 2 {
                dragMode = .brightness
                dragStartBrightness = screen?.brightness ?? 0.5
            } else {
                dragMode = .volume
                dragStartVolume = viewModel.volume
            }
        }

        switch dragMode {
        case .seek:
            let delta = Double(translation.width / max(size.width, 1)) * 90.0
            viewModel.updateScrubbing(to: dragStartTime + delta)
        case .volume:
            let delta = Float(-translation.height / max(size.height, 1)) * 1.4
            viewModel.setVolume(dragStartVolume + delta)
        case .brightness:
            let delta = -translation.height / max(size.height, 1) * 1.4
            let brightness = min(max(dragStartBrightness + delta, 0), 1)
            screen?.brightness = brightness
            viewModel.showHUD(icon: "sun.max.fill", text: "亮度 \(Int(brightness * 100))%")
        case .none:
            break
        }
    }

    private func handleEnded(_ value: DragGesture.Value, size: CGSize) {
        let mode = dragMode
        dragMode = .none

        if mode == .seek {
            viewModel.endScrubbing()
            return
        }
        if mode != .none {
            viewModel.scheduleHideAfterInteraction()
            return
        }

        let distance = hypot(value.translation.width, value.translation.height)
        guard distance < 12 else { return }

        let now = Date()
        let isDoubleTap = now.timeIntervalSince(lastTapTime) < 0.32
            && hypot(value.location.x - lastTapLocation.x, value.location.y - lastTapLocation.y) < 40
        lastTapTime = now
        lastTapLocation = value.location

        if isDoubleTap {
            if value.location.x < size.width * 0.35 {
                viewModel.seek(by: -10)
            } else if value.location.x > size.width * 0.65 {
                viewModel.seek(by: 10)
            } else {
                viewModel.togglePlayPause()
                viewModel.showHUD(
                    icon: viewModel.isPlaying ? "play.fill" : "pause.fill",
                    text: viewModel.isPlaying ? "继续播放" : "已暂停"
                )
            }
        } else {
            viewModel.toggleControls()
        }
    }
}
