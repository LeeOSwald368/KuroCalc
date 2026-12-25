import SwiftUI

@main
struct KuroCalcApp: App {
    @State private var model = AppModel()

    init() {
        if CommandLine.arguments.contains("--selftest") {
            SelfTest.run()
        }
    }

    var body: some Scene {
        WindowGroup("库街区养成计算器") {
            ContentView()
                .environment(model)
                .frame(minWidth: 900, minHeight: 600)
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1080, height: 720)

        Settings {
            SettingsView()
                .environment(model)
        }
    }
}
