import SwiftUI

@main
struct ShelfLifeApp: App {
    @StateObject private var store = FoodStore()

    var body: some Scene {
        WindowGroup {
            HomeView(store: store)
                .environment(\.locale, Locale(identifier: "zh_Hans_CN"))
        }
    }
}
