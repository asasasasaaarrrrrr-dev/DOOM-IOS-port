
import SwiftUI
import UIKit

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

    @State private var showSettings = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()

                EngineScreen()
                    .aspectRatio(4.0 / 3.0, contentMode: .fit)
                    .frame(maxWidth: geo.size.width * 0.58)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                HStack {
                    leftControls
                    Spacer(minLength: 10)
                    rightControls
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .opacity(model.controlOpacity)

                VStack {
                    topControls
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                if showSettings {
                    settingsOverlay
                }
            }
            .statusBarHidden(true)
        }
    }

    private var topControls: some View {
        HStack(spacing: 9) {
            Button {
                model.returnToMenu()
            } label: {
                Image(systemName: "pause.fill")
                    .font(.system(size: 14, weight: .bold))
                    .frame(width: 42, height: 34)
                    .background(controlBackground)
                    .overlay(Capsule().stroke(controlBorder, lineWidth: 1))
            }

            shoulderButton("L", key: .no)
            shoulderButton("ZL", key: .yes)

            Spacer()

            if model.showFPS {
                Text("\(model.fps) FPS")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
            }

            Spacer()

            shoulderButton("ZR", key: .map)
            shoulderButton("R", key: .enter)
        }
        .foregroundColor(.white)
    }

    private var leftControls: some View {
        VStack(spacing: 24) {
            VirtualStick(label: "") {
                model.setMove($0)
            }
            .frame(width: 112, height: 112)

            dPad
        }
        .frame(width: 130)
    }

    private var dPad: some View {
        VStack(spacing: 3) {
            dpadButton("chevron.up", vector: CGPoint(x: 0, y: -1))

            HStack(spacing: 3) {
                dpadButton("chevron.left", vector: CGPoint(x: -1, y: 0))

                RoundedRectangle(cornerRadius: 7)
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 34, height: 34)

                dpadButton("chevron.right", vector: CGPoint(x: 1, y: 0))
            }

            dpadButton("chevron.down", vector: CGPoint(x: 0, y: 1))
        }
    }

    private func dpadButton(
        _ symbol: String,
        vector: CGPoint
    ) -> some View {
        Button {
            model.setMove(vector)

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                model.setMove(.zero)
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 36, height: 36)
                .background(controlBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(controlBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private var rightControls: some View {
        VStack(spacing: 22) {
            HStack(spacing: 10) {
                shoulderButtonPlaceholder("−")

                Button {
                    showSettings.toggle()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 14, weight: .medium))
                        .frame(width: 36, height: 36)
                        .background(controlBackground)
                        .overlay(Circle().stroke(controlBorder, lineWidth: 1))
                }

                shoulderButton("+", key: .nextWeapon)
            }

            VStack(spacing: 5) {
                HStack(spacing: 28) {
                    gameButton("Y", key: .yes)
                    gameButton("X", key: .nextWeapon)
                }

                HStack(spacing: 28) {
                    gameButton("B", key: .use)
                    gameButton("A", key: .fire)
                }
            }
        }
        .foregroundColor(.white)
    }

    private func shoulderButtonPlaceholder(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .bold, design: .monospaced))
            .foregroundColor(.white.opacity(0.45))
            .frame(minWidth: 34, minHeight: 34)
            .padding(.horizontal, 3)
            .background(controlBackground)
            .overlay(Capsule().stroke(controlBorder.opacity(0.5), lineWidth: 1))
    }

    private func gameButton(_ title: String, key: MXKey) -> some View {
        Button {
            press(key)
        } label: {
            Text(title)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.9))
                .frame(width: 52, height: 52)
                .background(controlBackground)
                .overlay(Circle().stroke(controlBorder, lineWidth: 1.2))
        }
        .buttonStyle(.plain)
    }

    private func shoulderButton(_ title: String, key: MXKey) -> some View {
        Button {
            press(key)
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(.white.opacity(0.85))
                .frame(minWidth: 34, minHeight: 34)
                .padding(.horizontal, 3)
                .background(controlBackground)
                .overlay(Capsule().stroke(controlBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var settingsOverlay: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                HStack {
                    Text("ИГРОВЫЕ НАСТРОЙКИ")
                        .font(.system(size: 13, weight: .bold))

                    Spacer()

                    Button {
                        showSettings = false
                    } label: {
                        Image(systemName: "xmark")
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Показывать FPS", isOn: $model.showFPS)
                        .tint(Theme.accent)

                    Text("ЧУВСТВИТЕЛЬНОСТЬ ОБЗОРА")
                        .font(.system(size: 10, weight: .bold))

                    Slider(value: $model.lookSensitivity, in: 0.3...2.5)
                        .tint(Theme.accent)

                    Text("ПРОЗРАЧНОСТЬ КНОПОК")
                        .font(.system(size: 10, weight: .bold))

                    Slider(value: $model.controlOpacity, in: 0.25...1)
                        .tint(Theme.accent)
                }

                Button("ГОТОВО") {
                    showSettings = false
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 28)
                .padding(.vertical, 12)
                .background(Theme.accent)
                .cornerRadius(7)
            }
            .padding(22)
            .frame(maxWidth: 340)
            .background(Color(red: 0.08, green: 0.08, blue: 0.09))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.white.opacity(0.16), lineWidth: 1)
            )
        }
    }

    private var controlBackground: Color {
        Color.white.opacity(0.09)
    }

    private var controlBorder: Color {
        Color.white.opacity(0.34)
    }

    private func press(_ key: MXKey) {
        model.key(key, pressed: true)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
            model.key(key, pressed: false)
        }
    }
}
