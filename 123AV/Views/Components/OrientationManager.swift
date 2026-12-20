import UIKit

@MainActor
enum OrientationManager {
    static func setFullscreen(_ fullscreen: Bool) {
        let mask: UIInterfaceOrientationMask = fullscreen ? .landscape : .portrait
        AppDelegate.orientationLock = mask

        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
            return
        }
        scene.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
    }
}
