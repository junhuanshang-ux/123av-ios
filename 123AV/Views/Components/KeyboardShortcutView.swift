import SwiftUI
import UIKit

struct KeyboardShortcutView: UIViewControllerRepresentable {
    var onPlayPause: () -> Void
    var onSeekBackward: () -> Void
    var onSeekForward: () -> Void
    var onVolumeUp: () -> Void
    var onVolumeDown: () -> Void
    var onToggleMute: () -> Void
    var onToggleFullscreen: () -> Void
    var onScreenshot: () -> Void
    var onTogglePlaylist: () -> Void
    var onToggleSubtitles: () -> Void
    var onSpeedUp: () -> Void
    var onSpeedDown: () -> Void
    var onEscape: () -> Void

    func makeUIViewController(context: Context) -> KeyCommandController {
        let controller = KeyCommandController()
        controller.handlers = makeHandlers()
        return controller
    }

    func updateUIViewController(_ uiViewController: KeyCommandController, context: Context) {
        uiViewController.handlers = makeHandlers()
    }

    private func makeHandlers() -> KeyCommandHandlers {
        KeyCommandHandlers(
            playPause: onPlayPause,
            seekBackward: onSeekBackward,
            seekForward: onSeekForward,
            volumeUp: onVolumeUp,
            volumeDown: onVolumeDown,
            toggleMute: onToggleMute,
            toggleFullscreen: onToggleFullscreen,
            screenshot: onScreenshot,
            togglePlaylist: onTogglePlaylist,
            toggleSubtitles: onToggleSubtitles,
            speedUp: onSpeedUp,
            speedDown: onSpeedDown,
            escape: onEscape
        )
    }
}

struct KeyCommandHandlers {
    var playPause: () -> Void
    var seekBackward: () -> Void
    var seekForward: () -> Void
    var volumeUp: () -> Void
    var volumeDown: () -> Void
    var toggleMute: () -> Void
    var toggleFullscreen: () -> Void
    var screenshot: () -> Void
    var togglePlaylist: () -> Void
    var toggleSubtitles: () -> Void
    var speedUp: () -> Void
    var speedDown: () -> Void
    var escape: () -> Void
}

final class KeyCommandController: UIViewController {
    var handlers: KeyCommandHandlers?

    override var canBecomeFirstResponder: Bool { true }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        becomeFirstResponder()
    }

    override var keyCommands: [UIKeyCommand]? {
        let inputs: [String] = [
            " ",
            UIKeyCommand.inputLeftArrow,
            UIKeyCommand.inputRightArrow,
            UIKeyCommand.inputUpArrow,
            UIKeyCommand.inputDownArrow,
            "f",
            "s",
            "m",
            "p",
            "c",
            "[",
            "]",
            UIKeyCommand.inputEscape
        ]
        return inputs.map { input in
            let command = UIKeyCommand(input: input, modifierFlags: [], action: #selector(handleCommand(_:)))
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
    }

    @objc private func handleCommand(_ command: UIKeyCommand) {
        switch command.input {
        case " ":
            handlers?.playPause()
        case UIKeyCommand.inputLeftArrow:
            handlers?.seekBackward()
        case UIKeyCommand.inputRightArrow:
            handlers?.seekForward()
        case UIKeyCommand.inputUpArrow:
            handlers?.volumeUp()
        case UIKeyCommand.inputDownArrow:
            handlers?.volumeDown()
        case "f":
            handlers?.toggleFullscreen()
        case "s":
            handlers?.screenshot()
        case "m":
            handlers?.toggleMute()
        case "p":
            handlers?.togglePlaylist()
        case "c":
            handlers?.toggleSubtitles()
        case "]":
            handlers?.speedUp()
        case "[":
            handlers?.speedDown()
        case UIKeyCommand.inputEscape:
            handlers?.escape()
        default:
            break
        }
    }
}
