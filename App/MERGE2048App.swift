import SwiftUI

@main
struct MERGE2048App: App {
    @State private var environment = AppEnvironment.live()

    var body: some Scene {
        WindowGroup {
            LauncherView()
                .environment(environment)
                .preferredColorScheme(.dark)
        }
    }
}
