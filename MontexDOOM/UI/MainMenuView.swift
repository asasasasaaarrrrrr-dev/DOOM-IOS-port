import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum Theme {
    static let accent = Color(red: 0.88, green: 0.16, blue: 0.12)
    static let background = Color(red: 0.025, green: 0.025, blue: 0.03)
    static let panel = Color(red: 0.065, green: 0.065, blue: 0.075)
    static let border = Color.white.opacity(0.12)
    static let secondary = Color.white.opacity(0.48)
}

struct MainMenuView: View {
    @EnvironmentObject private var model: EngineModel

    @State private var showImporter = false
    @State private var showSettings = true
    @State private var selectedWADIndex = 0

    private var wadType: UTType {
        UTType(filenameExtension: "wad", conformingTo: .data) ?? .data
    }

    private var selectedWAD: WADInfo? {
        guard model.availableWADs.indices.contains(selectedWADIndex) else {
            return nil
        }
        return model.availableWADs[selectedWADIndex]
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
        .onChange(of: model.availableWADs.count) { count in
            if count == 0 {
                selectedWADIndex = 0
            } else if selectedWADIndex >= count {
                selectedWADIndex = count - 1
            }
        }
    }

    private var mainMenu: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 13)
                                    .fill(Theme.accent.opacity(0.16))
                                    .frame(width: 62, height: 62)

                                Image(systemName: "flame.fill")
                                    .font(.system(size: 30, weight: .black))
                                    .foregroundColor(Theme.accent)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text("MONTEX")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundColor(Theme.secondary)

                                Text("DOOM")
                                    .font(.system(size: 38, weight: .black, design: .serif))
                                    .foregroundColor(.white)
                            }
                        }

                        Text("DOOM ENGINE FOR iOS")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(Theme.secondary)

                        Rectangle()
                            .fill(Theme.border)
                            .frame(height: 1)

                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("ИГРЫ")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)

                                Spacer()

                                Text("\(model.availableWADs.count)")
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                                    .foregroundColor(Theme.secondary)
                            }

                            if model.availableWADs.isEmpty {
                                Text("WAD-файлы не найдены")
                                    .font(.system(size: 13))
                                    .foregroundColor(Theme.secondary)
                                    .padding(.vertical, 12)
                            } else {
                                ForEach(
                                    Array(model.availableWADs.enumerated()),
                                    id: \.element.id
                                ) { index, wad in
                                    Button {
                                        selectedWADIndex = index
                                        model.play()
                                    } label: {
                                        HStack(spacing: 12) {
                                            RoundedRectangle(cornerRadius: 2)
                                                .fill(
                                                    selectedWADIndex == index
                                                        ? Theme.accent
                                                        : Color.white.opacity(0.16)
                                                )
                                                .frame(width: 3, height: 35)

                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(wad.title)
                                                    .font(.system(size: 14, weight: .semibold))
                                                    .foregroundColor(.white)

                                                Text(wad.url.lastPathComponent)
                                                    .font(.system(size: 10, design: .monospaced))
                                                    .foregroundColor(Theme.secondary)
                                                    .lineLimit(1)
                                            }

                                            Spacer()

                                            if selectedWADIndex == index {
                                                Image(systemName: "checkmark")
                                                    .foregroundColor(Theme.accent)
                                            }
                                        }
                                        .padding(12)
                                        .background(
                                            selectedWADIndex == index
                                                ? Color.white.opacity(0.07)
                                                : Color.clear
                                        )
                                        .cornerRadius(8)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        Button {
                            model.play()
                        } label: {
                            HStack {
                                Image(systemName: "play.fill")
                                Text(model.state == .paused ? "ПРОДОЛЖИТЬ" : "ИГРАТЬ")
                                Spacer()
                                Image(systemName: "arrow.right")
                            }
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 18)
                            .frame(height: 54)
                            .background(Theme.accent)
                            .cornerRadius(9)
                        }
                        .disabled(
                            !model.hasAnyWAD &&
                            !model.isInGame &&
                            model.state == .idle
                        )
                        .opacity(
                            !model.hasAnyWAD &&
                            !model.isInGame &&
                            model.state == .idle ? 0.45 : 1
                        )

                        Button {
                            showImporter = true
                        } label: {
                            HStack {
                                Image(systemName: "square.and.arrow.down")
                                Text("ИМПОРТИРОВАТЬ WAD")
                                Spacer()
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.8))
                            .padding(.horizontal, 18)
                            .frame(height: 48)
                            .background(Theme.panel)
                            .overlay(
                                RoundedRectangle(cornerRadius: 9)
                                    .stroke(Theme.border, lineWidth: 1)
                            )
                        }

                        Text("VERSION \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")")
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundColor(Theme.secondary)
                    }
                    .padding(24)
                }
                .frame(maxWidth: .infinity)

                Rectangle()
                    .fill(Theme.border)
                    .frame(width: 1)

                if showSettings {
                    settingsPanel
                        .frame(width: min(geo.size.width * 0.34, 310))
                        .transition(.move(edge: .trailing))
                }
            }
            .overlay(alignment: .topTrailing) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showSettings.toggle()
                    }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white.opacity(0.75))
                        .padding(13)
                }
                .offset(x: showSettings ? -310 : 0)
            }
        }
    }

    private var settingsPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("НАСТРОЙКИ")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)

                settingToggle(
                    "Показывать FPS",
                    subtitle: "Счётчик кадров в игре",
                    value: $model.showFPS
                )

                VStack(alignment: .leading, spacing: 10) {
                    Text("ЧУВСТВИТЕЛЬНОСТЬ ОБЗОРА")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.8))

                    Slider(value: $model.lookSensitivity, in: 0.3...2.5)
                        .tint(Theme.accent)

                    Text(String(format: "%.1fx", model.lookSensitivity))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(Theme.secondary)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("ПРОЗРАЧНОСТЬ КНОПОК")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.8))

                    Slider(value: $model.controlOpacity, in: 0.25...1)
                        .tint(Theme.accent)

                    Text("\(Int(model.controlOpacity * 100))%")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(Theme.secondary)
                }

                settingToggle(
                    "Автопауза",
                    subtitle: "При сворачивании приложения",
                    value: $model.autoPause
                )

                Rectangle()
                    .fill(Theme.border)
                    .frame(height: 1)

                VStack(alignment: .leading, spacing: 8) {
                    Text("СОСТОЯНИЕ ДВИЖКА")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Theme.secondary)

                    Text(model.statusText)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(model.statusColor)
                }
            }
            .padding(20)
        }
        .background(Theme.panel)
    }

    private func settingToggle(
        _ title: String,
        subtitle: String,
        value: Binding<Bool>
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Toggle(title, isOn: value)
                .font(.system(size: 12, weight: .medium))
                .tint(Theme.accent)

            Text(subtitle)
                .font(.system(size: 10))
                .foregroundColor(Theme.secondary)
        }
    }

    private var campaignSelection: some View {
        VStack(spacing: 18) {
            HStack {
                Button {
                    model.cancelCampaignSelection()
                } label: {
                    Label("НАЗАД", systemImage: "chevron.left")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.7))
                }

                Spacer()

                Text("ВЫБОР ИГРЫ")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
            }

            Text("DOOM")
                .font(.system(size: 42, weight: .black, design: .serif))
                .foregroundColor(Theme.accent)

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(model.availableWADs) { wad in
                        Button {
                            model.startWAD(wad)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(wad.title)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(.white)

                                    Text("\(wad.url.lastPathComponent) · \(wad.episodeMaps) карт")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(Theme.secondary)
                                }

                                Spacer()

                                Image(systemName: "chevron.right")
                                    .foregroundColor(Theme.secondary)
                            }
                            .padding(15)
                            .background(Theme.panel)
                            .cornerRadius(9)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(24)
        .background(Theme.background.ignoresSafeArea())
    }

    private func unsupportedOverlay(_ message: String) -> some View {
        ZStack {
            Color.black.opacity(0.9)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "xmark.circle")
                    .font(.system(size: 48))
                    .foregroundColor(Theme.accent)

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
                .cornerRadius(8)
            }
            .padding(25)
            .background(Theme.panel)
            .cornerRadius(14)
            .padding(20)
        }
    }
}