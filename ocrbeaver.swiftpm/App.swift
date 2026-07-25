import SwiftUI

@main
struct App: SwiftUI.App {
    @State private var store = Store()

    var body: some Scene {
        WindowGroup {
            View(store: store)
        }
    }
}
