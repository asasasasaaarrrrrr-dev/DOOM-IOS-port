
import SwiftUI

@main
struct MontexDOOMApp: App {
    var body: some Scene {
        WindowGroup {
            MainMenuView()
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
