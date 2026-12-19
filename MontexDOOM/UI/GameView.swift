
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
    @State private var showLogs = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()

                EngineScreen()
                    .aspectRatio(4.0 / 3.0, contentMode: .fit)
                    .frame(maxWidth: geo.size.width * 0.58)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                controls
                    .opacity(model.controlOpacity)

                VStack {
                    topBar
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                if showSettings {
                    settingsOverlay
                        .zIndex(10)
                }

                if showLogs {
                    logsOverlay
                        .zIndex(20)
                }
            }
            .statusBarHidden(true)
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 9) {
            topButton("MENU", icon: "pause.fill") {
                model.returnToMenu()
            }

            topButton("LOG", icon: "terminal") {
                showLogs = true
            }

            Spacer()

            if model.showFPS {
                Text("\(model.fps) FPS")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .glassBackground()
            }

            Spacer()

            Button {
                press(.nextWeapon)
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                    Text("WEAPON")
                }
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(1)
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .frame(height: 38)
                .glassBackground()
            }
            .buttonStyle(.plain)
        }
    }

    private func topButton(
        _ title: String,
        icon: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .tracking(1)
            .foregroundStyle(.white)
            .padding(.horizontal, 13)
            .frame(height: 38)
            .glassBackground()
        }
        .buttonStyle(.plain)
    }

    // MARK: - Controls

    private var controls: some View {
        GeometryReader { geo in
            ZStack {
                VirtualStick(label: "MOVE") {
                    model.setMove($0)
                }
                .frame(width: 150, height: 150)
                .position(
                    x: 100,
                    y: geo.size.height - 105
                )

                VirtualStick(label: "LOOK") {
                    model.setLook($0)
                }
                .frame(width: 150, height: 150)
                .position(
                    x: geo.size.width - 100,
                    y: geo.size.height - 105
                )

                HStack(spacing: 14) {
                    actionButton(
                        "USE",
                        icon: "hand.raised.fill",
                        key: .use
                    )

                    actionButton(
                        "FIRE",
                        icon: "scope",
                        key: .fire
                    )
                }
                .position(
                    x: geo.size.width - 115,
                    y: geo.size.height - 235
                )
            }
        }
        .ignoresSafeArea()
    }

    private func actionButton(
        _ title: String,
        icon: String,
        key: MXKey
    ) -> some View {
        Button {
            press(key)
        } label: {
            VStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .medium))

                Text(title)
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .tracking(1.5)
            }
            .foregroundStyle(.white.opacity(0.9))
            .frame(width: 65, height: 65)
            .glassBackground(cornerRadius: 22)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Logs

    private var logsOverlay: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
                .onTapGesture {
                    showLogs = false
                }

            VStack(spacing: 0) {
                HStack {
                    HStack(spacing: 9) {
                        Image(systemName: "terminal.fill")
                            .foregroundStyle(.white.opacity(0.8))

                        Text("ENGINE LOG")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .tracking(2)
                    }

                    Spacer()

                    Text("\(model.logs.count) RECORDS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.4))

                    Button {
                        showLogs = false
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.09), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)

                Rectangle()
                    .fill(Color.white.opacity(0.12))
                    .frame(height: 1)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 9) {
                            ForEach(model.logs) { log in
                                HStack(alignment: .top, spacing: 10) {
                                    Text(log.time, format: .dateTime.hour().minute().second())
                                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.35))
                                        .fixedSize()

                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(log.isError ? Color.red : Color.white.opacity(0.3))
                                        .frame(width: 3)

                                    Text(log.text)
                                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                                        .foregroundStyle(
                                            log.isError
                                            ? Color.red.opacity(0.95)
                                            : Color.white.opacity(0.82)
                                        )
                                        .textSelection(.enabled)

                                    Spacer(minLength: 0)
                                }
                                .fixedSize(horizontal: false, vertical: true)
                                .id(log.id)
                            }
                        }
                        .padding(14)
                    }
                    .onChange(of: model.logs.count) { _ in
                        guard let last = model.logs.last else { return }
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                    .onAppear {
                        if let last = model.logs.last {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }

                Rectangle()
                    .fill(Color.white.opacity(0.12))
                    .frame(height: 1)

                HStack {
                    Circle()
                        .fill(model.state == .error ? Color.red : Color.green)
                        .frame(width: 7, height: 7)

                    Text(model.statusText)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))

                    Spacer()

                    Text("MONТEX DOOM")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.25))
                }
                .padding(14)
            }
            .frame(maxWidth: 620)
            .frame(maxHeight: 440)
            .background(.ultraThinMaterial)
            .background(Color.black.opacity(0.65))
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .overlay {
                RoundedRectangle(cornerRadius: 22)
                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
            }
            .padding(24)
        }
    }

    // MARK: - Settings

    private var settingsOverlay: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                HStack {
                    Text("GAME SETTINGS")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .tracking(2)

                    Spacer()

                    Button {
                        showSettings = false
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundStyle(.white)
                    }
                }

                Toggle("Показывать FPS", isOn: $model.showFPS)
                    .tint(.white)

                VStack(alignment: .leading, spacing: 10) {
                    Text("ЧУВСТВИТЕЛЬНОСТЬ LOOK")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(.white.opacity(0.55))

                    Slider(value: $model.lookSensitivity, in: 0.3...2.5)
                        .tint(.white)

                    Text(String(format: "%.1f", model.lookSensitivity))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("ПРОЗРАЧНОСТЬ КОНТРОЛОВ")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(.white.opacity(0.55))

                    Slider(value: $model.controlOpacity, in: 0.25...1)
                        .tint(.white)
                }

                Toggle("Автопауза", isOn: $model.autoPause)
                    .tint(.white)

                Button {
                    showSettings = false
                } label: {
                    Text("ГОТОВО")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.white, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(22)
            .frame(maxWidth: 360)
            .foregroundStyle(.white)
            .background(.ultraThinMaterial)
            .background(Color.black.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .overlay {
                RoundedRectangle(cornerRadius: 22)
                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
            }
            .padding(24)
        }
    }

    // MARK: - Helpers

    private func press(_ key: MXKey) {
        model.key(key, pressed: true)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
            model.key(key, pressed: false)
        }
    }
}

private struct GlassBackground: View {
    var cornerRadius: CGFloat = 18

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(.ultraThinMaterial)
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color.white.opacity(0.045))
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.38),
                                .white.opacity(0.08),
                                .white.opacity(0.2)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: .black.opacity(0.25), radius: 12, y: 5)
    }
}

private extension View {
    func glassBackground(cornerRadius: CGFloat = 18) -> some View {
        background(GlassBackground(cornerRadius: cornerRadius))
    }
}
