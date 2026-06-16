import SwiftUI

@main
struct BranchbeatApp: App {
    @StateObject private var session = JamSessionViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(session)
                .preferredColorScheme(.dark)
        }
    }
}
