import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum Theme {
    static let accent = Color(red: 0.12, green: 0.43, blue: 1.0)
    static let background = Color(red: 0.025, green: 0.03, blue: 0.045)
    static let panel = Color.white.opacity(0.055)
    static let border = Color.white.opacity(0.13)
    static let secondary = Color.white.opacity(0.48)
}

struct MainMenuView: View {
    @EnvironmentObject private var model: EngineModel

    @State private var showImporter = false
    @State private var showSettings = true

    private var wadType: UTType {
        UTType(filenameExtension: "wad", conformingTo: .data) ?? .data
    }

    var body: some View {
        Group {
            if model.isInGame {
                GameView()
            } else if model.showCampaignSelection {
                campaignSelection
            } else {
                mainMenu
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [wadType],
            allowsMultipleSelection: false
        ) {
            model.importWAD(from: $0)
        }
        .alert(
            "MONTEX DOOM",
            isPresented: Binding(
                get: { model.alertMessage != nil },
                set: {
                    if !$0 {
                        model.alertMessage = nil
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.alertMessage ?? "")
        }
        .overlay {
            if let message = model.unsupportedWADMessage {
                unsupportedOverlay(message)
            }
        }
        .onAppear {
            model.bootstrap()
        }
    }

    // MARK: - Main menu

    private var mainMenu: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                mainContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if showSettings {
                    settingsPanel
                        .frame(width: min(max(geo.size.width * 0.34, 260), 330))
                        .padding(.vertical, 18)
                        .padding(.trailing, 18)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .overlay(alignment: .topTrailing) {
                settingsButton
                    .padding(.top, 18)
                    .padding(.trailing, showSettings ? 350 : 18)
            }
            .animation(.spring(response: 0.38, dampingFraction: 0.86), value: showSettings)
            .overlay {
                SnowfallView()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private var mainContent: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 18) {
                VStack(spacing: 4) {
                    Text("MONTEX")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(Theme.secondary)

                    Text("DOOM")
                        .font(.system(size: 68, weight: .black, design: .rounded))
                        .foregroundColor(.white)

                    Text("DOOM ENGINE FOR iOS")
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundColor(Theme.secondary)
                }

                Button {
                    model.play()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 15, weight: .bold))

                        Text("PLAY")
                            .font(.system(size: 14, weight: .bold))

                        Spacer()

                        Image(systemName: "arrow.right")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 22)
                    .frame(width: 230, height: 56)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 0.20, green: 0.53, blue: 1.0),
                                Color(red: 0.08, green: 0.34, blue: 0.91)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
                    .shadow(color: Theme.accent.opacity(0.3), radius: 18, y: 7)
                }
                .buttonStyle(.plain)
                .padding(.top, 12)
            }

            Spacer()

            HStack {
                Text("VERSION \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")")
                Spacer()
                Text("MONTEX")
            }
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .foregroundColor(Color.white.opacity(0.28))
            .padding(.horizontal, 26)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Settings button

    private var settingsButton: some View {
        Button {
            withAnimation {
                showSettings.toggle()
            }
        } label: {
            Image(systemName: showSettings ? "xmark" : "slider.horizontal.3")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 42, height: 42)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.17), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Liquid Glass settings

    private var settingsPanel: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 25) {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("PREFERENCES")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(Theme.secondary)

                        Text("Настройки")
                            .font(.system(size: 23, weight: .bold))
                            .foregroundColor(.white)
                    }

                    Spacer()

                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundColor(.white.opacity(0.7))
                }

                glassDivider

                VStack(alignment: .leading, spacing: 15) {
                    Text("ИНТЕРФЕЙС")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(Theme.secondary)

                    settingToggle(
                        "Показывать FPS",
                        subtitle: "Счётчик кадров в игре",
                        value: $model.showFPS
                    )

                    settingToggle(
                        "Автопауза",
                        subtitle: "При сворачивании приложения",
                        value: $model.autoPause
                    )
                }

                glassDivider

                VStack(alignment: .leading, spacing: 12) {
                    Text("УПРАВЛЕНИЕ")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(Theme.secondary)

                    VStack(alignment: .leading, spacing: 9) {
                        HStack {
                            Text("Чувствительность обзора")
                            Spacer()
                            Text(String(format: "%.1fx", model.lookSensitivity))
                                .monospacedDigit()
                                .foregroundColor(Theme.secondary)
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)

                        Slider(value: $model.lookSensitivity, in: 0.3...2.5)
                            .tint(Theme.accent)
                    }

                    VStack(alignment: .leading, spacing: 9) {
                        HStack {
                            Text("Прозрачность кнопок")
                            Spacer()
                            Text("\(Int(model.controlOpacity * 100))%")
                                .monospacedDigit()
                                .foregroundColor(Theme.secondary)
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)

                        Slider(value: $model.controlOpacity, in: 0.25...1)
                            .tint(Theme.accent)
                    }
                }

                glassDivider

                VStack(alignment: .leading, spacing: 9) {
                    Text("СТАТУС ДВИЖКА")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(Theme.secondary)

                    HStack(spacing: 9) {
                        Circle()
                            .fill(model.statusColor)
                            .frame(width: 7, height: 7)

                        Text(model.statusText)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.9))
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.opacity(0.055))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(22)
        }
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(Color.white.opacity(0.035))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.25),
                                    Color.white.opacity(0.055),
                                    Color.white.opacity(0.12)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
        }
        .shadow(color: .black.opacity(0.25), radius: 25, y: 12)
    }

    private var glassDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.11))
            .frame(height: 1)
    }

    private func settingToggle(
        _ title: String,
        subtitle: String,
        value: Binding<Bool>
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white)

                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundColor(Theme.secondary)
            }

            Spacer(minLength: 4)

            Toggle("", isOn: value)
                .labelsHidden()
                .tint(Theme.accent)
                .scaleEffect(0.85, anchor: .trailing)
        }
    }

    // MARK: - WAD selection

    private var campaignSelection: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    model.cancelCampaignSelection()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.left")
                        Text("НАЗАД")
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.7))
                    .padding(.vertical, 12)
                    .padding(.horizontal, 15)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Spacer()

                Text("SELECT GAME")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(Theme.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)

            Spacer()

            VStack(spacing: 8) {
                Text("DOOM")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .foregroundColor(.white)

                Text("WAD-ФАЙЛ")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(Theme.secondary)
            }
            .padding(.bottom, 25)

            if model.availableWADs.isEmpty {
                VStack(spacing: 15) {
                    Image(systemName: "doc.badge.plus")
                        .font(.system(size: 34))
                        .foregroundColor(.white.opacity(0.5))

                    Text("WAD-файлы не найдены")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)

                    Text("Импортируй совместимый WAD-файл, чтобы начать игру.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 260)

                    importButton
                        .padding(.top, 8)
                }
                .padding(25)
                .frame(maxWidth: .infinity)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .overlay(
                    RoundedRectangle(cornerRadius: 22)
                        .stroke(Theme.border, lineWidth: 1)
                )
                .padding(.horizontal, 24)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(model.availableWADs) { wad in
                            Button {
                                model.startWAD(wad)
                            } label: {
                                HStack(spacing: 14) {
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color.white.opacity(0.08))
                                        .frame(width: 44, height: 44)
                                        .overlay {
                                            Image(systemName: "gamecontroller.fill")
                                                .font(.system(size: 18))
                                                .foregroundColor(.white.opacity(0.8))
                                        }

                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(wad.title)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.white)

                                        Text("\(wad.url.lastPathComponent) · \(wad.episodeMaps) карт")
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundColor(Theme.secondary)
                                            .lineLimit(1)
                                    }

                                    Spacer()

                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(Theme.secondary)
                                }
                                .padding(13)
                                .background(.ultraThinMaterial)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(Theme.border, lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 24)
                }
                .frame(maxWidth: 520)
            }

            importButton
                .padding(.top, 15)
                .padding(.bottom, 20)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background.ignoresSafeArea())
    }

    private var importButton: some View {
        Button {
            showImporter = true
        } label: {
            HStack(spacing: 9) {
                Image(systemName: "square.and.arrow.down")
                Text("ИМПОРТИРОВАТЬ WAD")
            }
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(.white.opacity(0.85))
            .padding(.horizontal, 19)
            .frame(height: 45)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Unsupported WAD

    private func unsupportedOverlay(_ message: String) -> some View {
        ZStack {
            Color.black.opacity(0.88)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "xmark.circle")
                    .font(.system(size: 48))
                    .foregroundColor(.white)

                Text("WAD НЕ ПОДДЕРЖИВАЕТСЯ")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)

                Text(message)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.secondary)
                    .multilineTextAlignment(.center)

                Button("ЗАКРЫТЬ") {
                    model.dismissUnsupportedWAD()
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 35)
                .padding(.vertical, 13)
                .background(Theme.accent)
                .clipShape(Capsule())
            }
            .padding(28)
            .frame(maxWidth: 360)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24)
                    .stroke(Theme.border, lineWidth: 1)
            )
            .padding(20)
        }
    }
}

// MARK: - Snowfall

private struct SnowfallView: View {
    private let startDate = Date()
    private let flakeCount = 64

    // Новая партия стартует, пока предыдущая ещё падает.
    private let batchDuration: TimeInterval = 8.0
    private let batchInterval: TimeInterval = 6.2

    var body: some View {
        TimelineView(
            .animation(minimumInterval: 1.0 / 30.0, paused: false)
        ) { timeline in
            Canvas { context, size in
                guard size.width > 0, size.height > 0 else {
                    return
                }

                let elapsed = max(
                    0,
                    timeline.date.timeIntervalSince(startDate)
                )

                let currentBatch = Int(elapsed / batchInterval)

                // Одновременно отображаются только активные партии.
                for batch in max(0, currentBatch - 1)...currentBatch {
                    let age = elapsed - Double(batch) * batchInterval

                    guard age >= 0, age < batchDuration else {
                        continue
                    }

                    let progress = age / batchDuration

                    for index in 0..<flakeCount {
                        let seed = Double(batch * flakeCount + index + 1)

                        let xUnit = randomValue(seed * 12.9898)
                        let startOffset = randomValue(seed * 78.233)
                            * size.height * 0.42

                        let radius = 0.8
                            + randomValue(seed * 39.425) * 1.5

                        let drift = sin(age * 0.8 + seed)
                            * (5 + randomValue(seed * 4.17) * 9)

                        let x = xUnit * size.width + drift

                        // Снежинки появляются выше верхнего края
                        // и уходят за нижний край экрана.
                        let y = -startOffset
                            + progress * (size.height + size.height * 0.48)

                        guard y >= -radius * 2,
                              y <= size.height + radius * 2 else {
                            continue
                        }

                        let rect = CGRect(
                            x: x - radius,
                            y: y - radius,
                            width: radius * 2,
                            height: radius * 2
                        )

                        let opacity = 0.42
                            + randomValue(seed * 91.7) * 0.48

                        context.fill(
                            Path(ellipseIn: rect),
                            with: .color(.white.opacity(opacity))
                        )
                    }
                }
            }
        }
    }

    private func randomValue(_ value: Double) -> Double {
        let raw = sin(value) * 43758.5453
        return raw - floor(raw)
    }
}