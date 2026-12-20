import SwiftUI
import AVFoundation

struct PlayerView: View {
    @StateObject private var viewModel: PlayerViewModel
    let title: String
    let episodes: [Episode]
    let currentEpisodeIndex: Int
    let related: [VideoItem]
    let onSelectEpisode: (Int) -> Void
    let onSelectVideo: (VideoItem) -> Void
    let onUseWebFallback: () -> Void

    @State private var isFullscreen = false
    @State private var showInlinePlaylist = false

    init(
        streamInfo: StreamInfo,
        title: String,
        code: String,
        progressKey: String,
        episodes: [Episode],
        currentEpisodeIndex: Int,
        related: [VideoItem],
        onSelectEpisode: @escaping (Int) -> Void,
        onSelectVideo: @escaping (VideoItem) -> Void,
        onUseWebFallback: @escaping () -> Void
    ) {
        self.title = title
        self.episodes = episodes
        self.currentEpisodeIndex = currentEpisodeIndex
        self.related = related
        self.onSelectEpisode = onSelectEpisode
        self.onSelectVideo = onSelectVideo
        self.onUseWebFallback = onUseWebFallback
        _viewModel = StateObject(wrappedValue: PlayerViewModel(
            url: streamInfo.stream,
            referer: streamInfo.referer,
            progressKey: progressKey,
            title: title,
            videoCode: code
        ))
    }

    var body: some View {
        PlayerSurface(
            viewModel: viewModel,
            isFullscreen: isFullscreen,
            hideVideoLayer: isFullscreen,
            title: title,
            onToggleFullscreen: { isFullscreen = true },
            onExitFullscreen: {},
            onOpenPlaylist: { showInlinePlaylist = true },
            onUseWebFallback: onUseWebFallback
        )
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .background(Color.black)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onChange(of: isFullscreen) { fullscreen in
            OrientationManager.setFullscreen(fullscreen)
        }
        .sheet(isPresented: $showInlinePlaylist) {
            PlayerPlaylistView(
                episodes: episodes,
                currentEpisodeIndex: currentEpisodeIndex,
                related: related,
                onSelectEpisode: { index in
                    showInlinePlaylist = false
                    onSelectEpisode(index)
                },
                onSelectVideo: { item in
                    showInlinePlaylist = false
                    onSelectVideo(item)
                }
            )
        }
        .fullScreenCover(isPresented: $isFullscreen) {
            FullscreenPlayerContainer(
                viewModel: viewModel,
                title: title,
                episodes: episodes,
                currentEpisodeIndex: currentEpisodeIndex,
                related: related,
                onExit: { isFullscreen = false },
                onSelectEpisode: { index in
                    isFullscreen = false
                    onSelectEpisode(index)
                },
                onSelectVideo: { item in
                    isFullscreen = false
                    onSelectVideo(item)
                },
                onUseWebFallback: {
                    isFullscreen = false
                    onUseWebFallback()
                }
            )
        }
    }
}

struct FullscreenPlayerContainer: View {
    @ObservedObject var viewModel: PlayerViewModel
    let title: String
    let episodes: [Episode]
    let currentEpisodeIndex: Int
    let related: [VideoItem]
    let onExit: () -> Void
    let onSelectEpisode: (Int) -> Void
    let onSelectVideo: (VideoItem) -> Void
    let onUseWebFallback: () -> Void

    @State private var showPlaylist = false

    var body: some View {
        PlayerSurface(
            viewModel: viewModel,
            isFullscreen: true,
            hideVideoLayer: false,
            title: title,
            onToggleFullscreen: {},
            onExitFullscreen: onExit,
            onOpenPlaylist: { showPlaylist = true },
            onUseWebFallback: onUseWebFallback
        )
        .ignoresSafeArea()
        .background(Color.black.ignoresSafeArea())
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            OrientationManager.setFullscreen(true)
        }
        .onDisappear {
            OrientationManager.setFullscreen(false)
        }
        .sheet(isPresented: $showPlaylist) {
            PlayerPlaylistView(
                episodes: episodes,
                currentEpisodeIndex: currentEpisodeIndex,
                related: related,
                onSelectEpisode: { index in
                    showPlaylist = false
                    onSelectEpisode(index)
                },
                onSelectVideo: { item in
                    showPlaylist = false
                    onSelectVideo(item)
                }
            )
        }
    }
}

struct PlayerSurface: View {
    @ObservedObject var viewModel: PlayerViewModel
    let isFullscreen: Bool
    let hideVideoLayer: Bool
    let title: String
    let onToggleFullscreen: () -> Void
    let onExitFullscreen: () -> Void
    let onOpenPlaylist: () -> Void
    let onUseWebFallback: () -> Void

    var body: some View {
        ZStack {
            Color.black
            if !hideVideoLayer {
                PlayerLayerView(player: viewModel.player)
                    .allowsHitTesting(false)
                PlayerGestureOverlay(viewModel: viewModel)

                if viewModel.subtitlesEnabled, let subtitle = viewModel.activeSubtitleText {
                    PlayerSubtitleOverlay(text: subtitle, isFullscreen: isFullscreen)
                }

                if viewModel.controlsVisible && viewModel.errorMessage == nil {
                    PlayerControlsOverlay(
                        viewModel: viewModel,
                        title: title,
                        isFullscreen: isFullscreen,
                        onToggleFullscreen: onToggleFullscreen,
                        onExitFullscreen: onExitFullscreen,
                        onOpenPlaylist: onOpenPlaylist
                    )
                    .transition(.opacity)
                }

                if viewModel.isBuffering && viewModel.errorMessage == nil {
                    PlayerBufferingOverlay(
                        isStalled: viewModel.isStalled,
                        onRetry: { viewModel.retry() },
                        onUseWebFallback: onUseWebFallback
                    )
                }

                if let error = viewModel.errorMessage {
                    PlayerErrorOverlay(
                        message: error,
                        onRetry: { viewModel.retry() },
                        onUseWebFallback: onUseWebFallback
                    )
                }

                if let hud = viewModel.hud {
                    PlayerHUDView(hud: hud)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                        .allowsHitTesting(false)
                }

                if let preview = viewModel.screenshotPreview {
                    PlayerScreenshotPreview(image: preview, message: viewModel.screenshotMessage)
                }

                KeyboardShortcutView(
                    onPlayPause: { viewModel.togglePlayPause() },
                    onSeekBackward: { viewModel.seek(by: -10) },
                    onSeekForward: { viewModel.seek(by: 10) },
                    onVolumeUp: { viewModel.setVolume(viewModel.volume + 0.1) },
                    onVolumeDown: { viewModel.setVolume(viewModel.volume - 0.1) },
                    onToggleMute: { viewModel.toggleMute() },
                    onToggleFullscreen: {
                        if isFullscreen {
                            onExitFullscreen()
                        } else {
                            onToggleFullscreen()
                        }
                    },
                    onScreenshot: { viewModel.captureScreenshot() },
                    onTogglePlaylist: { onOpenPlaylist() },
                    onToggleSubtitles: { viewModel.toggleSubtitles() },
                    onSpeedUp: { viewModel.speedUp() },
                    onSpeedDown: { viewModel.speedDown() },
                    onEscape: {
                        if isFullscreen {
                            onExitFullscreen()
                        } else {
                            viewModel.toggleControls()
                        }
                    }
                )
                .frame(width: 0, height: 0)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: viewModel.controlsVisible)
        .animation(.easeInOut(duration: 0.15), value: viewModel.hud?.id)
        .clipped()
    }
}

final class PlayerLayerUIView: UIView {
    override static var layerClass: AnyClass { AVPlayerLayer.self }

    var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }
}

struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerLayerUIView {
        let view = PlayerLayerUIView()
        view.backgroundColor = .black
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        return view
    }

    func updateUIView(_ uiView: PlayerLayerUIView, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
    }
}
