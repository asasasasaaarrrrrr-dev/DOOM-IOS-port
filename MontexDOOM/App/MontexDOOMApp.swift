import SwiftUI
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                      supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        .landscape
    }
}

@main
struct MontexDOOMApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = EngineModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
        }
        .onChange(of: scenePhase) { phase in
            model.scenePhaseChanged(phase)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var model: EngineModel

    var body: some View {
        ZStack {
            if model.isInGame {
                GameView().transition(.opacity)
            } else {
                MainMenuView().transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: model.isInGame)
        .onAppear { model.bootstrap() }
    }
}
