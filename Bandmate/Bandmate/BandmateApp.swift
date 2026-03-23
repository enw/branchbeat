import SwiftUI

@main
struct BandmateApp: App {
    @StateObject private var session = JamSessionViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(session)
        }
    }
}
