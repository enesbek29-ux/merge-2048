import DesignSystem
import SwiftUI

@main
struct MERGE2048App: App {
    @State private var environment = AppEnvironment.live()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(environment)
                .themed(by: environment.settings)
                .task { environment.startGameCenter() }
        }
    }
}
