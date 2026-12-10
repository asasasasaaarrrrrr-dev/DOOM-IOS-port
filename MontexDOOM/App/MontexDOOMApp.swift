
import SwiftUI

@main
struct MontexDOOMApp: App {
    @StateObject private var model = EngineModel()

    var body: some Scene {
        WindowGroup {
            MainMenuView()
                .environmentObject(model)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
                .modifier(HideSystemOverlaysCompat())
        }
    }
}

private struct HideSystemOverlaysCompat: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.persistentSystemOverlays(.hidden)
        } else {
            content
        }
    }
}
