import SwiftUI

@main
struct AV123App: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage("age_confirmed") private var ageConfirmed = false

    var body: some Scene {
        WindowGroup {
            Group {
                if ageConfirmed {
                    MainTabView()
                } else {
                    AgeGateView()
                }
            }
            .preferredColorScheme(.dark)
            .tint(Theme.accent)
        }
    }
}
