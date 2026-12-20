import SwiftUI

struct PlayerControlsOverlay: View {
    @ObservedObject var viewModel: PlayerViewModel
    let title: String
    let isFullscreen: Bool
    let onToggleFullscreen: () -> Void
    let onExitFullscreen: () -> Void
    let onOpenPlaylist: () -> Void

    @State private var showSpeedPanel = false
    @State private var showVolumePanel = false

    var body: some View {
        ZStack {
            topBar
            centerControls
            bottomBar
        }
        .buttonStyle(.plain)
    }

    private var topBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                if isFullscreen {
                    Button {
                        onExitFullscreen()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(.black.opacity(0.45))
                            .clipShape(Circle())
                    }
                }
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                Button {
                    onOpenPlaylist()
                } label: {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(.black.opacity(0.45))
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, isFullscreen ? 12 : 10)
            .padding(.bottom, 28)
            .background(
                LinearGradient(
                    colors: [.black.opacity(0.75), .black.opacity(0.28), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            Spacer()
        }
    }

    private var centerControls: some View {
        HStack(spacing: 34) {
            Button {
                viewModel.seek(by: -10)
            } label: {
                Image(systemName: "gobackward.10")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(.black.opacity(0.38))
                    .clipShape(Circle())
            }

            Button {
                viewModel.togglePlayPause()
            } label: {
                Image(systemName: viewModel.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 62, height: 62)
                    .background(Theme.accent.opacity(0.92))
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
            }

            Button {
                viewModel.seek(by: 10)
            } label: {
                Image(systemName: "goforward.10")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(.black.opacity(0.38))
                    .clipShape(Circle())
            }
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 8) {
            Spacer()

            if showSpeedPanel {
                speedPanel
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            if showVolumePanel {
                volumePanel
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            VStack(spacing: 6) {
                PlayerProgressSlider(
                    value: viewModel.isScrubbing ? viewModel.scrubTime : viewModel.currentTime,
                    duration: viewModel.duration,
                    buffered: viewModel.bufferedTime,
                    onEditingChanged: { editing in
                        if editing {
                            viewModel.beginScrubbing()
                        } else {
                            viewModel.endScrubbing()
                        }
                    },
                    onChange: { value in
                        viewModel.updateScrubbing(to: value)
                    }
                )

                HStack(spacing: 8) {
                    Text(PlayerViewModel.formatTime(viewModel.isScrubbing ? viewModel.scrubTime : viewModel.currentTime))
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white)
                    Text("/")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.4))
                    Text(PlayerViewModel.formatTime(viewModel.duration))
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.72))

                    Spacer()

                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            showSpeedPanel.toggle()
                            showVolumePanel = false
                        }
                    } label: {
                        Text(PlayerViewModel.formatSpeed(viewModel.speed))
                            .font(.system(size: 12, weight: .bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(.white.opacity(0.14))
                            .clipShape(Capsule())
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            showVolumePanel.toggle()
                            showSpeedPanel = false
                        }
                    } label: {
                        Image(systemName: viewModel.isMuted || viewModel.volume <= 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 28)
                            .background(.white.opacity(0.14))
                            .clipShape(Circle())
                    }

                    Button {
                        viewModel.toggleSubtitles()
                    } label: {
                        Image(systemName: viewModel.subtitlesEnabled && !viewModel.subtitleCues.isEmpty ? "captions.bubble.fill" : "captions.bubble")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(viewModel.subtitleCues.isEmpty ? .white.opacity(0.45) : .white)
                            .frame(width: 30, height: 28)
                            .background(.white.opacity(0.14))
                            .clipShape(Circle())
                    }

                    Button {
                        viewModel.captureScreenshot()
                    } label: {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 28)
                            .background(.white.opacity(0.14))
                            .clipShape(Circle())
                    }

                    Button {
                        onOpenPlaylist()
                    } label: {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 28)
                            .background(.white.opacity(0.14))
                            .clipShape(Circle())
                    }

                    Button {
                        if isFullscreen {
                            onExitFullscreen()
                        } else {
                            onToggleFullscreen()
                        }
                    } label: {
                        Image(systemName: isFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 28)
                            .background(.white.opacity(0.14))
                            .clipShape(Circle())
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 24)
            .padding(.bottom, isFullscreen ? 16 : 10)
            .background(
                LinearGradient(
                    colors: [.clear, .black.opacity(0.5), .black.opacity(0.85)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
    }

    private var speedPanel: some View {
        HStack(spacing: 6) {
            ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { value in
                Button {
                    viewModel.setSpeed(Float(value))
                    withAnimation(.easeInOut(duration: 0.16)) {
                        showSpeedPanel = false
                    }
                } label: {
                    Text(PlayerViewModel.formatSpeed(Float(value)))
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(abs(viewModel.speed - Float(value)) < 0.01 ? Theme.accent : .white.opacity(0.14))
                        .clipShape(Capsule())
                }
            }
        }
        .padding(8)
        .background(.black.opacity(0.78))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.border, lineWidth: 1))
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.horizontal, 14)
    }

    private var volumePanel: some View {
        HStack(spacing: 10) {
            Button {
                viewModel.toggleMute()
            } label: {
                Image(systemName: viewModel.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.85))
            }
            Slider(
                value: Binding(
                    get: { Double(viewModel.volume) },
                    set: { viewModel.setVolume(Float($0)) }
                ),
                in: 0...1
            )
            .tint(Theme.accent)
            .frame(width: 160)
            Text("\(Int(viewModel.volume * 100))%")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.white.opacity(0.75))
                .frame(width: 34, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.black.opacity(0.78))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.border, lineWidth: 1))
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.horizontal, 14)
    }
}

struct PlayerProgressSlider: View {
    let value: Double
    let duration: Double
    let buffered: Double
    let onEditingChanged: (Bool) -> Void
    let onChange: (Double) -> Void

    @State private var isDragging = false

    var body: some View {
        GeometryReader { geometry in
            let width = max(geometry.size.width, 1)
            let progress = duration > 0 ? min(max(value / duration, 0), 1) : 0
            let bufferProgress = duration > 0 ? min(max(buffered / duration, 0), 1) : 0
            let thumbSize: CGFloat = isDragging ? 16 : 12
            let thumbX = min(max(width * progress - thumbSize / 2, 0), width - thumbSize)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.2))
                    .frame(height: 4)
                Capsule()
                    .fill(Color.white.opacity(0.38))
                    .frame(width: width * bufferProgress, height: 4)
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: width * progress, height: 4)
                Circle()
                    .fill(Color.white)
                    .frame(width: thumbSize, height: thumbSize)
                    .shadow(color: .black.opacity(0.4), radius: 2, y: 1)
                    .offset(x: thumbX)
            }
            .frame(height: 28)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        if !isDragging {
                            isDragging = true
                            onEditingChanged(true)
                        }
                        let x = min(max(gesture.location.x, 0), width)
                        onChange(duration * Double(x / width))
                    }
                    .onEnded { _ in
                        isDragging = false
                        onEditingChanged(false)
                    }
            )
        }
        .frame(height: 28)
    }
}
