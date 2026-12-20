import AVFoundation
import Combine
import UIKit

struct PlayerHUD: Identifiable, Equatable {
    let id = UUID()
    let icon: String
    let text: String
}

@MainActor
final class PlayerViewModel: ObservableObject {
    let player: AVPlayer
    let url: URL
    let referer: URL?
    let progressKey: String
    let title: String
    let videoCode: String

    @Published var isPlaying = false
    @Published var isBuffering = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var bufferedTime: Double = 0
    @Published var volume: Float = 1.0
    @Published var isMuted = false
    @Published var speed: Float = 1.0
    @Published var controlsVisible = true
    @Published var isScrubbing = false
    @Published var scrubTime: Double = 0
    @Published var hud: PlayerHUD?
    @Published var errorMessage: String?
    @Published var screenshotPreview: UIImage?
    @Published var screenshotMessage: String?
    @Published var isCapturingScreenshot = false
    @Published var isLoading = true
    @Published var isEnded = false
    @Published var isStalled = false
    @Published var subtitleCues: [SubtitleCue] = []
    @Published var activeSubtitleText: String?
    @Published var subtitlesEnabled = true
    @Published var subtitleStatus: String?
    @Published var subtitleLanguage: String?

    private var statusObservation: NSKeyValueObservation?
    private var timeControlObservation: NSKeyValueObservation?
    private var timeObserver: Any?
    private var hideTask: Task<Void, Never>?
    private var hudTask: Task<Void, Never>?
    private var screenshotTask: Task<Void, Never>?
    private var stallTask: Task<Void, Never>?
    private var notificationObservers: [NSObjectProtocol] = []
    private var lastProgressSave: Double = 0
    private var pendingSeek: Double?
    private var wasPlayingBeforeScrub = false
    private var isCleanedUp = false
    private var didAutoRetryStall = false
    private let speeds: [Float] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]

    init(url: URL, referer: URL?, progressKey: String, title: String, videoCode: String) {
        self.url = url
        self.referer = referer
        self.progressKey = progressKey
        self.title = title
        self.videoCode = videoCode
        self.player = AVPlayer()
        self.player.automaticallyWaitsToMinimizeStalling = true
        self.player.actionAtItemEnd = .pause
        configureAudioSession()

        self.volume = 1.0
        if UserDefaults.standard.object(forKey: "player_speed") != nil {
            let storedSpeed = Float(UserDefaults.standard.double(forKey: "player_speed"))
            if storedSpeed >= 0.25 && storedSpeed <= 3.0 {
                self.speed = storedSpeed
            }
        }

        setupObservers()
        loadItem(seekTo: nil)
        loadSubtitles()
    }

    deinit {
        hideTask?.cancel()
        hudTask?.cancel()
        screenshotTask?.cancel()
        stallTask?.cancel()
        statusObservation?.invalidate()
        timeControlObservation?.invalidate()
        for observer in notificationObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        player.pause()
    }

    private func loadSubtitles() {
        Task { [weak self] in
            guard let self else { return }
            let match = await SubtitleService.shared.match(code: self.videoCode)
            guard !Task.isCancelled else { return }
            if let match {
                self.subtitleCues = match.cues
                self.subtitleLanguage = match.language
                self.subtitleStatus = "已匹配\(match.language)字幕"
                self.updateActiveSubtitle(at: self.currentTime)
                self.showHUD(icon: "captions.bubble.fill", text: "已匹配\(match.language)字幕")
            } else {
                self.subtitleStatus = "未找到匹配字幕"
            }
        }
    }

    // MARK: - Public controls

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func play() {
        if errorMessage != nil {
            retry()
            return
        }
        configureAudioSession()
        cancelStallWatchdog()
        if duration > 0 && currentTime >= duration - 0.5 {
            seek(to: 0, showHUD: false)
        }
        player.rate = speed
        isPlaying = true
        isEnded = false
        controlsVisible = true
        scheduleHide()
    }

    func pause() {
        player.pause()
        isPlaying = false
        cancelStallWatchdog()
        controlsVisible = true
        cancelHide()
        saveProgress()
    }

    func seek(by delta: Double) {
        let target = min(max(currentTime + delta, 0), max(duration, 0))
        seek(to: target, showHUD: false)
        let icon = delta >= 0 ? "goforward.10" : "gobackward.10"
        let text = delta >= 0 ? "快进 \(Int(abs(delta))) 秒" : "快退 \(Int(abs(delta))) 秒"
        showHUD(icon: icon, text: text)
    }

    func seek(to target: Double, showHUD: Bool = true, resume: Bool? = nil) {
        let clamped = min(max(target, 0), max(duration, 0))
        let shouldResume = resume ?? (isPlaying || player.timeControlStatus == .playing || player.rate > 0)
        currentTime = clamped
        isEnded = false
        let time = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: CMTime(seconds: 0.25, preferredTimescale: 600), toleranceAfter: CMTime(seconds: 0.25, preferredTimescale: 600)) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.currentTime = clamped
                self.saveProgress()
                self.updateActiveSubtitle(at: clamped)
                if shouldResume && clamped < self.duration - 0.5 {
                    self.player.rate = self.speed
                    self.isPlaying = true
                    self.scheduleHide()
                }
                if showHUD {
                    self.showHUD(icon: "arrow.right.to.line", text: "已跳转至 \(Self.formatTime(clamped))")
                }
            }
        }
        scheduleHide()
    }

    func beginScrubbing() {
        wasPlayingBeforeScrub = isPlaying || player.timeControlStatus == .playing || player.rate > 0
        isScrubbing = true
        scrubTime = currentTime
        controlsVisible = true
        cancelHide()
    }

    func updateScrubbing(to target: Double) {
        let clamped = min(max(target, 0), max(duration, 0))
        scrubTime = clamped
        updateActiveSubtitle(at: clamped)
        let delta = clamped - currentTime
        let sign = delta >= 0 ? "+" : "-"
        showHUD(
            icon: delta >= 0 ? "goforward" : "gobackward",
            text: "\(Self.formatTime(clamped))（\(sign)\(Self.formatTime(abs(delta)))）"
        )
    }

    func endScrubbing() {
        let target = scrubTime
        let shouldResume = wasPlayingBeforeScrub
        wasPlayingBeforeScrub = false
        isScrubbing = false
        seek(to: target, showHUD: false, resume: shouldResume)
        showHUD(icon: "arrow.right.to.line", text: "已跳转至 \(Self.formatTime(target))")
    }

    func setVolume(_ value: Float) {
        let clamped = min(max(value, 0), 1)
        volume = clamped
        player.volume = clamped
        if clamped > 0 {
            isMuted = false
            player.isMuted = false
        }
        showHUD(
            icon: clamped <= 0.001 ? "speaker.slash.fill" : "speaker.wave.2.fill",
            text: "音量 \(Int(clamped * 100))%"
        )
        scheduleHide()
    }

    func toggleMute() {
        isMuted.toggle()
        player.isMuted = isMuted
        showHUD(
            icon: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
            text: isMuted ? "已静音" : "已取消静音"
        )
        scheduleHide()
    }

    func setSpeed(_ value: Float) {
        let clamped = min(max(value, 0.25), 3.0)
        speed = clamped
        if isPlaying {
            player.rate = clamped
        }
        UserDefaults.standard.set(Double(clamped), forKey: "player_speed")
        showHUD(icon: "speedometer", text: "倍速 \(Self.formatSpeed(clamped))")
        scheduleHide()
    }

    func speedUp() {
        if let index = speeds.firstIndex(where: { abs($0 - speed) < 0.01 }), index + 1 < speeds.count {
            setSpeed(speeds[index + 1])
        } else {
            setSpeed(2.0)
        }
    }

    func speedDown() {
        if let index = speeds.firstIndex(where: { abs($0 - speed) < 0.01 }), index > 0 {
            setSpeed(speeds[index - 1])
        } else {
            setSpeed(0.5)
        }
    }

    func toggleControls() {
        if controlsVisible {
            controlsVisible = false
            cancelHide()
        } else {
            controlsVisible = true
            scheduleHide()
        }
    }

    func toggleSubtitles() {
        if subtitleCues.isEmpty {
            showHUD(icon: "captions.bubble", text: subtitleStatus ?? "未找到匹配字幕")
            return
        }
        subtitlesEnabled.toggle()
        if subtitlesEnabled {
            updateActiveSubtitle(at: currentTime)
            showHUD(icon: "captions.bubble.fill", text: "字幕已开启")
        } else {
            activeSubtitleText = nil
            showHUD(icon: "captions.bubble", text: "字幕已关闭")
        }
        scheduleHide()
    }

    private func updateActiveSubtitle(at time: Double) {
        guard subtitlesEnabled, !subtitleCues.isEmpty else {
            activeSubtitleText = nil
            return
        }
        var low = 0
        var high = subtitleCues.count - 1
        var matchedIndex = -1
        while low <= high {
            let mid = (low + high) / 2
            if subtitleCues[mid].start <= time {
                matchedIndex = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        let newText: String?
        if matchedIndex >= 0, time <= subtitleCues[matchedIndex].end {
            newText = subtitleCues[matchedIndex].text
        } else {
            newText = nil
        }
        if newText != activeSubtitleText {
            activeSubtitleText = newText
        }
    }

    func scheduleHideAfterInteraction() {
        scheduleHide()
    }

    func retry() {
        cancelStallWatchdog()
        errorMessage = nil
        isLoading = true
        isEnded = false
        isStalled = false
        loadItem(seekTo: currentTime > 1 ? currentTime : nil)
    }

    func captureScreenshot() {
        guard !isCapturingScreenshot else { return }
        isCapturingScreenshot = true
        screenshotPreview = nil
        screenshotMessage = nil
        let item = player.currentItem
        let time = player.currentTime()
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ])
        if let item {
            item.add(output)
            output.requestNotificationOfMediaDataChange(withAdvanceInterval: 0.05)
        }
        Task { [weak self] in
            if item != nil {
                try? await Task.sleep(nanoseconds: 180_000_000)
            }
            let image = await ScreenshotService.capture(item: item, time: time, videoOutput: output)
            if let item {
                item.remove(output)
            }
            guard let self else { return }
            self.isCapturingScreenshot = false
            guard let image else {
                self.showHUD(icon: "exclamationmark.triangle", text: "截图失败：当前视频不支持")
                return
            }
            let saved = await ScreenshotService.saveToPhotos(image)
            self.screenshotPreview = image
            self.screenshotMessage = saved ? "截图已保存到相册" : "截图已生成，但保存到相册失败"
            self.showHUD(
                icon: saved ? "camera.fill" : "exclamationmark.triangle",
                text: self.screenshotMessage ?? ""
            )
            self.screenshotTask?.cancel()
            self.screenshotTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard !Task.isCancelled else { return }
                self?.screenshotPreview = nil
                self?.screenshotMessage = nil
            }
        }
    }

    func showHUD(icon: String, text: String) {
        hud = PlayerHUD(icon: icon, text: text)
        hudTask?.cancel()
        hudTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            guard !Task.isCancelled else { return }
            self?.hud = nil
        }
    }

    func cleanup() {
        guard !isCleanedUp else { return }
        isCleanedUp = true
        hideTask?.cancel()
        hudTask?.cancel()
        screenshotTask?.cancel()
        stallTask?.cancel()
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        statusObservation?.invalidate()
        statusObservation = nil
        timeControlObservation?.invalidate()
        timeControlObservation = nil
        notificationObservers.forEach { NotificationCenter.default.removeObserver($0) }
        notificationObservers.removeAll()
        saveProgress()
        player.pause()
    }

    // MARK: - Setup

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .moviePlayback, options: [])
        } catch {
            try? session.setCategory(.playback, mode: .default, options: [])
        }
        try? session.setActive(true)
    }

    private func makeAsset() -> AVURLAsset {
        var headers: [String: String] = [
            "User-Agent": SiteClient.userAgent
        ]
        if let referer {
            headers["Referer"] = referer.absoluteString
            if let scheme = referer.scheme, let host = referer.host {
                headers["Origin"] = "\(scheme)://\(host)"
            }
        }
        return AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
    }

    private func loadItem(seekTo: Double?) {
        errorMessage = nil
        isLoading = true
        isBuffering = false
        isEnded = false
        isStalled = false
        pendingSeek = seekTo
        let asset = makeAsset()
        let item = AVPlayerItem(asset: asset)
        player.replaceCurrentItem(with: item)
        player.volume = volume
        player.isMuted = isMuted
        observeItem(item)
    }

    private func setupObservers() {
        timeControlObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            Task { @MainActor [weak self] in
                self?.handleTimeControl(player.timeControlStatus)
            }
        }

        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in
                self?.handleTime(time)
            }
        }

        let center = NotificationCenter.default
        notificationObservers.append(center.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            guard let self, let item = note.object as? AVPlayerItem, item === self.player.currentItem else { return }
            Task { @MainActor in self.handleDidEnd() }
        })
        notificationObservers.append(center.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            guard let self, let item = note.object as? AVPlayerItem, item === self.player.currentItem else { return }
            Task { @MainActor in self.handleFailure(item.error) }
        })
        notificationObservers.append(center.addObserver(forName: .AVPlayerItemPlaybackStalled, object: nil, queue: .main) { [weak self] note in
            guard let self, let item = note.object as? AVPlayerItem, item === self.player.currentItem else { return }
            Task { @MainActor in
                self.isBuffering = true
                self.beginStallWatchdog()
            }
        })
    }

    private func observeItem(_ item: AVPlayerItem) {
        statusObservation?.invalidate()
        statusObservation = item.observe(\.status, options: [.new, .initial]) { [weak self] item, _ in
            Task { @MainActor [weak self] in
                self?.handleItemStatus(item)
            }
        }
    }

    // MARK: - AVPlayer handling

    private func handleTime(_ time: CMTime) {
        guard !isScrubbing else { return }
        let seconds = time.seconds
        if seconds.isFinite {
            currentTime = max(0, seconds)
        }
        if let item = player.currentItem {
            let itemDuration = item.duration.seconds
            if itemDuration.isFinite && itemDuration > 0 {
                duration = itemDuration
            }
            if let range = item.loadedTimeRanges.last?.timeRangeValue {
                let end = range.start.seconds + range.duration.seconds
                if end.isFinite {
                    bufferedTime = end
                }
            }
        }
        if currentTime - lastProgressSave >= 2 {
            lastProgressSave = currentTime
            saveProgress()
        }
        updateActiveSubtitle(at: currentTime)
    }

    private func handleTimeControl(_ status: AVPlayer.TimeControlStatus) {
        switch status {
        case .playing:
            isPlaying = true
            isBuffering = false
            isLoading = false
            cancelStallWatchdog()
            scheduleHide()
        case .paused:
            isPlaying = false
            isBuffering = false
            cancelStallWatchdog()
            controlsVisible = true
            cancelHide()
        case .waitingToPlayAtSpecifiedRate:
            isBuffering = true
            if isPlaying {
                controlsVisible = true
                beginStallWatchdog()
            }
        @unknown default:
            break
        }
    }

    private func beginStallWatchdog() {
        guard stallTask == nil else { return }
        stallTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard !Task.isCancelled else { return }
            guard let self else { return }
            guard self.isBuffering && self.errorMessage == nil else { return }
            if !self.didAutoRetryStall {
                self.didAutoRetryStall = true
                self.retry()
            } else {
                self.isStalled = true
            }
        }
    }

    private func cancelStallWatchdog() {
        stallTask?.cancel()
        stallTask = nil
        if isStalled {
            isStalled = false
        }
    }

    private func handleItemStatus(_ item: AVPlayerItem) {
        switch item.status {
        case .readyToPlay:
            isLoading = false
            cancelStallWatchdog()
            let itemDuration = item.duration.seconds
            if itemDuration.isFinite && itemDuration > 0 {
                duration = itemDuration
            }
            let saved = PlaybackProgressStore.shared.position(for: progressKey)
            let target = pendingSeek ?? saved
            pendingSeek = nil
            if target > 3 && (duration <= 0 || target < duration - 3) {
                currentTime = target
                let time = CMTime(seconds: target, preferredTimescale: 600)
                player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        self.showHUD(icon: "arrow.counterclockwise", text: "已从 \(Self.formatTime(target)) 继续播放")
                        self.play()
                    }
                }
            } else {
                play()
            }
        case .failed:
            isLoading = false
            handleFailure(item.error)
        case .unknown:
            break
        @unknown default:
            break
        }
    }

    private func handleDidEnd() {
        isEnded = true
        isPlaying = false
        isBuffering = false
        cancelStallWatchdog()
        controlsVisible = true
        cancelHide()
        PlaybackProgressStore.shared.clear(for: progressKey)
        showHUD(icon: "checkmark.circle", text: "播放结束")
    }

    private func handleFailure(_ error: Error?) {
        isLoading = false
        isBuffering = false
        isPlaying = false
        cancelStallWatchdog()
        errorMessage = Self.friendlyMessage(for: error)
    }

    private func saveProgress() {
        guard duration > 0 else { return }
        if currentTime >= duration - 1 || isEnded {
            PlaybackProgressStore.shared.clear(for: progressKey)
        } else if currentTime > 1 {
            PlaybackProgressStore.shared.set(currentTime, for: progressKey)
        }
    }

    private func scheduleHide() {
        hideTask?.cancel()
        guard isPlaying, !isScrubbing, errorMessage == nil else { return }
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            self?.controlsVisible = false
        }
    }

    private func cancelHide() {
        hideTask?.cancel()
        hideTask = nil
    }

    // MARK: - Formatting / errors

    static func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    static func formatSpeed(_ value: Float) -> String {
        if abs(value - 0.75) < 0.01 { return "0.75x" }
        if abs(value - 1.25) < 0.01 { return "1.25x" }
        if abs(value - 1.75) < 0.01 { return "1.75x" }
        if abs(value - 2.25) < 0.01 { return "2.25x" }
        if abs(value - 2.5) < 0.01 { return "2.5x" }
        if abs(value - round(value)) < 0.01 {
            return String(format: "%.0fx", value)
        }
        return String(format: "%.2fx", value)
    }

    static func friendlyMessage(for error: Error?) -> String {
        guard let error = error as NSError? else {
            return "播放失败，请稍后重试。"
        }
        if error.domain == NSURLErrorDomain {
            switch error.code {
            case NSURLErrorNotConnectedToInternet,
                 NSURLErrorNetworkConnectionLost,
                 NSURLErrorTimedOut,
                 NSURLErrorCannotConnectToHost,
                 NSURLErrorDNSLookupFailed:
                return "网络连接失败，请检查网络后重试。"
            default:
                break
            }
        }
        if error.domain == AVFoundationErrorDomain {
            if error.code == AVError.mediaServicesWereReset.rawValue {
                return "系统媒体服务异常，请重试。"
            }
            if error.code == AVError.decoderNotFound.rawValue {
                return "当前视频编码暂不支持。"
            }
        }
        if error.localizedDescription.localizedCaseInsensitiveContains("403")
            || error.localizedDescription.localizedCaseInsensitiveContains("forbidden")
            || error.localizedDescription.localizedCaseInsensitiveContains("unauthorized") {
            return "播放源拒绝访问或已失效，请重试或切换内嵌播放。"
        }
        if error.localizedDescription.localizedCaseInsensitiveContains("timed out")
            || error.localizedDescription.localizedCaseInsensitiveContains("timeout") {
            return "加载超时，请检查网络后重试。"
        }
        return "播放失败，请稍后重试。"
    }
}
