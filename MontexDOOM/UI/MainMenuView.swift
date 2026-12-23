import SwiftUI
import UIKit
import UniformTypeIdentifiers
import SafariServices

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
    @State private var showSettings = false
    @State private var showYouTube = false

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
        .fullScreenCover(isPresented: $showYouTube) {
            YouTubeBrowserView(isPresented: $showYouTube)
                .ignoresSafeArea()
        }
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

    private var menuBackdrop: some View {
        ZStack {
            Theme.background
            RadialGradient(
                colors: [Theme.accent.opacity(0.20), Theme.background],
                center: .leading,
                startRadius: 12,
                endRadius: 510
            )
            LinearGradient(
                colors: [.clear, Color.black.opacity(0.48)],
                startPoint: .top,
                endPoint: .bottomTrailing
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var mainMenu: some View {
        GeometryReader { geo in
            ZStack {
                menuBackdrop
                SnowfallView()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        platformMenu

                        Text("MONTEX")
                            .font(.system(size: 11, weight: .heavy, design: .monospaced))
                            .tracking(3)

                        Spacer()
                        engineBadge
                        settingsButton
                    }
                    .padding(.horizontal, 4)

                    HStack(spacing: 18) {
                        if !showSettings || geo.size.width >= 620 {
                            mainContent
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }

                        if showSettings {
                            settingsPanel
                                .frame(width: geo.size.width >= 620 ? min(330, geo.size.width * 0.40) : max(0, geo.size.width - 36))
                                .transition(.move(edge: .trailing).combined(with: .opacity))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
            }
            .animation(.spring(response: 0.38, dampingFraction: 0.86), value: showSettings)
        }
    }

    private var platformMenu: some View {
        Menu {
            Button {
                model.play()
            } label: {
                Label("DOOM", systemImage: "gamecontroller.fill")
            }

            Button {
                showYouTube = true
            } label: {
                Label("YouTube", systemImage: "play.rectangle.fill")
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 18, weight: .semibold))
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
            }
            .foregroundColor(Theme.accent)
            .frame(width: 48, height: 44)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.panel)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Theme.border, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Platforms")
        .accessibilityHint("Choose DOOM or YouTube")
    }

    private var engineBadge: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(model.statusColor)
                .frame(width: 7, height: 7)
            Text(model.statusText)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .lineLimit(1)
        }
        .foregroundColor(.white.opacity(0.8))
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
    }

    private var mainContent: some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)

            Text("MONTEX ENGINE / iOS")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(2.5)
                .foregroundColor(Theme.accent.opacity(0.9))

            Text("DOOM")
                .font(.system(size: 66, weight: .black, design: .rounded))
                .tracking(-3)
                .foregroundColor(.white)
                .shadow(color: Theme.accent.opacity(0.28), radius: 24)
                .minimumScaleFactor(0.55)
                .lineLimit(1)

            HStack(spacing: 7) {
                Image(systemName: "square.stack.fill")
                Text("Кампании: \(model.availableWADs.count)")
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(.white.opacity(0.64))

            Button {
                model.play()
            } label: {
                HStack(spacing: 13) {
                    Image(systemName: "play.fill")
                    Text("PLAY")
                        .tracking(2)
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 22)
                .frame(width: 230, height: 54)
                .background(
                    LinearGradient(
                        colors: [Color(red: 0.24, green: 0.57, blue: 1), Theme.accent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .stroke(Color.white.opacity(0.23), lineWidth: 1)
                )
                .shadow(color: Theme.accent.opacity(0.35), radius: 18, y: 6)
            }
            .buttonStyle(.plain)
            .padding(.top, 5)

            Spacer(minLength: 0)

            HStack {
                Text("V\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")")
                Spacer()
                Text("BY MONTEX (REMAKE)")
            }
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .foregroundColor(Color.white.opacity(0.36))
            .padding(.horizontal, 10)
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
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    model.cancelCampaignSelection()
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "chevron.left")
                        Text("НАЗАД")
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text("CAMPAIGN SELECT")
                        .font(.system(size: 14, weight: .black, design: .monospaced))
                        .tracking(1)
                    Text("Доступно: \(model.availableWADs.count)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Theme.secondary)
                }

                engineBadge
            }
            .padding(.horizontal, 20)

            ScrollView {
                VStack(spacing: 12) {
                    if model.availableWADs.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "externaldrive.badge.exclamationmark")
                                .font(.system(size: 30, weight: .light))
                                .foregroundColor(Theme.accent)
                            Text("WAD-файлы не найдены")
                                .font(.system(size: 19, weight: .bold))
                            Text("Восстанови бесплатные кампании или импортируй свой IWAD.")
                                .font(.system(size: 12))
                                .foregroundColor(.white.opacity(0.65))
                                .multilineTextAlignment(.center)
                        }
                        .padding(22)
                        .frame(maxWidth: .infinity)
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.border))
                    }

                    if model.isDownloadingWADs || model.wadDownloadError != nil {
                        recoveryStatus
                    }

                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 235), spacing: 12)],
                        spacing: 12
                    ) {
                        ForEach(model.availableWADs) { wad in
                            campaignCard(wad)
                                .disabled(model.selectedMod.map { !$0.supports(wad) } ?? false)
                                .opacity((model.selectedMod.map { !$0.supports(wad) } ?? false) ? 0.4 : 1)
                        }
                    }
                    modLibrary
                }
                .frame(maxWidth: 780)
                .padding(.horizontal, 20)
                .padding(.vertical, 3)
                .frame(maxWidth: .infinity)
            }

            HStack(spacing: 10) {
                importButton
                if model.canRecoverWADs {
                    recoverButton
                }
            }
            .padding(.horizontal, 12)
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(menuBackdrop)
    }

    private var modLibrary: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("MODS / PWAD", systemImage: "square.stack.3d.up")
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundColor(Theme.accent)
                Spacer()
                Text("\(model.availableMods.count)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(Theme.secondary)
            }
            Text("Select a mod, then tap a compatible IWAD above. Classic DOOM maps only.")
                .font(.system(size: 11))
                .foregroundColor(Theme.secondary)

            Button {
                model.selectedModID = nil
            } label: {
                HStack {
                    Image(systemName: model.selectedModID == nil ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(Theme.accent)
                    Text("Original game (no mods)")
                        .font(.system(size: 13, weight: .medium))
                    Spacer()
                }
                .foregroundColor(.white)
                .padding(10)
                .background(Theme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            ForEach(model.availableMods) { mod in
                Button {
                    model.selectedModID = mod.id
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: model.selectedModID == mod.id ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(Theme.accent)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(mod.title)
                                .font(.system(size: 13, weight: .bold))
                                .lineLimit(1)
                            Text("\(mod.campaign == .phase1 ? "DOOM I" : "DOOM II") / \(mod.maps.count) maps / \(mod.firstMap)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(Theme.secondary)
                        }
                        Spacer()
                    }
                    .foregroundColor(.white)
                    .padding(10)
                    .background(Theme.panel)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .stroke(model.selectedModID == mod.id ? Theme.accent : Theme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            if model.availableMods.isEmpty {
                Text("No mods yet. Import a classic .wad file using the button below.")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.secondary)
            } else if let mod = model.selectedMod,
                      !model.availableWADs.contains(where: { mod.supports($0) }) {
                Text("No compatible full IWAD found for this mod.")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.orange)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.border, lineWidth: 1))
    }

    private func campaignCard(_ wad: WADInfo) -> some View {
        let phaseColor = wad.campaign == .phase1 ? Theme.accent : Color.cyan

        return Button {
            model.startWAD(wad)
        } label: {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 15)
                        .fill(phaseColor.opacity(0.18))
                    Text(wad.campaign == .phase1 ? "I" : "II")
                        .font(.system(size: 28, weight: .black, design: .monospaced))
                        .foregroundColor(phaseColor)
                }
                .frame(width: 53, height: 60)

                VStack(alignment: .leading, spacing: 5) {
                    Text(wad.title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text("\(wad.episodeMaps) карт • \(wad.isFreedoom ? "FREEDOOM" : "IWAD")")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.55))
                        .lineLimit(1)

                    Text(wad.campaign == .phase1 ? "EPISODE MAPS" : "DOOM II MAPS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(phaseColor)
                }

                Spacer(minLength: 0)
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 24))
                    .foregroundColor(.white.opacity(0.85))
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(
                    colors: [phaseColor.opacity(0.13), Color.white.opacity(0.035)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19).stroke(phaseColor.opacity(0.30), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var recoveryStatus: some View {
        HStack(spacing: 12) {
            if model.isDownloadingWADs {
                ProgressView()
                    .tint(Theme.accent)
            } else {
                Image(systemName: "wifi.exclamationmark")
                    .foregroundColor(.orange)
            }

            Text(model.wadDownloadStatus ?? model.wadDownloadError ?? "")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white.opacity(0.85))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var recoverButton: some View {
        Button {
            model.downloadMissingFreedoom()
        } label: {
            Label(
                model.isDownloadingWADs ? "ЗАГРУЗКА…" : "СКАЧАТЬ FREEDOOM",
                systemImage: "icloud.and.arrow.down"
            )
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 15)
            .frame(height: 45)
            .background(Theme.accent.opacity(model.isDownloadingWADs ? 0.4 : 1))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(model.isDownloadingWADs)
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

// Opens the official YouTube website only after the user selects it.
private struct YouTubeBrowserView: UIViewControllerRepresentable {
    @Binding var isPresented: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(isPresented: $isPresented)
    }

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(
            url: URL(string: "https://www.youtube.com/")!
        )
        controller.delegate = context.coordinator
        controller.dismissButtonStyle = .close
        controller.preferredBarTintColor = .black
        controller.preferredControlTintColor = .white
        controller.overrideUserInterfaceStyle = .dark
        return controller
    }

    func updateUIViewController(
        _ uiViewController: SFSafariViewController,
        context: Context
    ) {}

    final class Coordinator: NSObject, SFSafariViewControllerDelegate {
        @Binding var isPresented: Bool

        init(isPresented: Binding<Bool>) {
            _isPresented = isPresented
        }

        func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
            isPresented = false
        }
    }
}
