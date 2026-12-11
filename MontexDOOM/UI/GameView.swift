import SwiftUI

struct EngineScreen: UIViewRepresentable {
    @EnvironmentObject private var model: EngineModel

    func makeUIView(context: Context) -> MXRenderView {
        let view = MXRenderView(frame: .zero)

        view.fpsHandler = { [weak model] value in
            model?.updateFPS(Int(value))
        }

        return view
    }

    func updateUIView(_ uiView: MXRenderView, context: Context) {
        uiView.fpsHandler = { [weak model] value in
            model?.updateFPS(Int(value))
        }
    }
}

struct GameView: View {
    @EnvironmentObject private var model: EngineModel

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()

            EngineScreen()
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .ignoresSafeArea()

            HStack(spacing: 0) {
                VirtualStick(label: "MOVE") {
                    model.setMove($0)
                }
                .frame(maxWidth: .infinity)

                Color.clear
                    .frame(maxWidth: .infinity)

                VirtualStick(label: "LOOK") {
                    model.setLook($0)
                }
                .frame(maxWidth: .infinity)

                actionColumn
                    .frame(width: 104)
            }
            .padding(.top, 56)
            .ignoresSafeArea(edges: .bottom)

            VStack {
                topBar
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .statusBarHidden(true)
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 10) {
            Button(action: model.returnToMenu) {
                Image(systemName: "pause.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 34)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.12))
                    )
            }

            KeyCapsule(title: "MENU") {
                tap(.escape)
            }

            KeyCapsule(title: "MAP") {
                tap(.map)
            }

            fpsBadge

            Spacer()

            if model.menuActive {
                KeyCapsule(title: "OK") {
                    tap(.enter)
                }

                KeyCapsule(title: "YES") {
                    tap(.yes)
                }

                KeyCapsule(title: "NO") {
                    tap(.no)
                }
            }
        }
    }

    // MARK: - FPS

    private var fpsBadge: some View {
        HStack(spacing: 5) {
            Image(systemName: "speedometer")
                .font(.system(size: 11, weight: .bold))

            Text(
                model.fps > 0
                    ? "\(model.fps) FPS"
                    : "FPS —"
            )
            .font(
                .system(
                    size: 11,
                    weight: .bold,
                    design: .monospaced
                )
            )
        }
        .foregroundStyle(
            model.fps >= 50
                ? Color.green
                : Color.white.opacity(0.9)
        )
        .padding(.horizontal, 9)
        .frame(height: 30)
        .background(Color.black.opacity(0.65))
        .overlay(
            Capsule()
                .stroke(
                    Color.white.opacity(0.14),
                    lineWidth: 1
                )
        )
        .clipShape(Capsule())
    }

    // MARK: - Action Buttons

    private var actionColumn: some View {
        VStack(spacing: 14) {
            ActionButton(
                title: "WPN",
                systemImage: "arrow.triangle.2.circlepath",
                size: 52
            ) { pressed in
                model.key(.nextWeapon, pressed: pressed)
            }

            ActionButton(
                title: "USE",
                systemImage: "hand.raised.fill",
                size: 60,
                tint: Color(
                    red: 0.5,
                    green: 0.85,
                    blue: 1
                )
            ) { pressed in
                model.key(
                    model.menuActive ? .enter : .use,
                    pressed: pressed
                )
            }

            ActionButton(
                title: "FIRE",
                systemImage: "scope",
                size: 84,
                tint: Theme.accent
            ) { pressed in
                model.key(
                    model.menuActive ? .enter : .fire,
                    pressed: pressed
                )
            }
        }
        .padding(.trailing, 8)
    }

    // MARK: - Key Tap

    private func tap(_ key: MXKey) {
        model.key(key, pressed: true)

        DispatchQueue.main.asyncAfter(
            deadline: .now() + 0.08
        ) {
            model.key(key, pressed: false)
        }
    }
}