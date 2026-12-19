
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum Theme {
    static let accent = Color(red: 0.95, green: 0.16, blue: 0.08)
    static let accentDeep = Color(red: 0.42, green: 0.025, blue: 0.015)
    static let background = Color(red: 0.035, green: 0.025, blue: 0.025)
    static let stone = Color(red: 0.12, green: 0.095, blue: 0.085)
    static let stoneLight = Color(red: 0.19, green: 0.15, blue: 0.13)
    static let panel = Color(red: 0.075, green: 0.055, blue: 0.05)
    static let stroke = Color(red: 0.36, green: 0.22, blue: 0.17)
    static let gold = Color(red: 1.0, green: 0.68, blue: 0.25)

    // Если PressStart2P-Regular.ttf добавлен в Resources,
    // будет использоваться настоящий пиксельный шрифт.
    // Иначе используется системный моноширинный шрифт.
    static func pixelFont(_ size: CGFloat) -> Font {
        if let font = UIFont(name: "PressStart2P-Regular", size: size) {
            return Font(font)
        }

        return Font(UIFont.monospacedSystemFont(
            ofSize: size,
            weight: .bold
        ))
    }
}

// MARK: - Main Menu

struct MainMenuView: View {
    @EnvironmentObject private var model: EngineModel

    @State private var showImporter = false
    @State private var selectedWADIndex = 0

    private let visibleWADRows: CGFloat = 3
    private let wadRowHeight: CGFloat = 82
    private let wadRowSpacing: CGFloat = 7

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

    // MARK: - Main Menu

    private var mainMenu: some View {
        GeometryReader { geometry in
            ZStack {
                menuBackground

                HStack(spacing: 16) {
                    leftColumn
                        .frame(maxWidth: .infinity)

                    LogPanel(
                        logs: model.logs,
                        statusText: model.statusText,
                        statusColor: model.statusColor
                    )
                    .frame(width: min(geometry.size.width * 0.31, 330))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
        }
    }

    // MARK: - Background

    private var menuBackground: some View {
        ZStack {
            Theme.background
                .ignoresSafeArea()

            LinearGradient(
                colors: [
                    Color(red: 0.15, green: 0.035, blue: 0.025),
                    .black,
                    Color(red: 0.09, green: 0.025, blue: 0.02)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    Theme.accent.opacity(0.18),
                    .clear
                ],
                center: .topLeading,
                startRadius: 5,
                endRadius: 500
            )
            .ignoresSafeArea()

            // Пиксельные декоративные блоки.
            VStack {
                HStack {
                    pixelBlock(width: 38, height: 8)
                    Spacer()
                    pixelBlock(width: 70, height: 8)
                }

                Spacer()

                HStack {
                    pixelBlock(width: 90, height: 7)
                    Spacer()
                    pixelBlock(width: 35, height: 7)
                }
            }
            .padding(12)
            .opacity(0.35)
            .ignoresSafeArea()
        }
    }

    private func pixelBlock(width: CGFloat, height: CGFloat) -> some View {
        Rectangle()
            .fill(Theme.accent.opacity(0.45))
            .frame(width: width, height: height)
    }

    // MARK: - Left Column

    private var leftColumn: some View {
        HStack(spacing: 16) {
            Image(uiImage: UIImage(named: "cover") ?? UIImage())
                .resizable()
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .frame(maxWidth: 180, maxHeight: .infinity)
                .background(Theme.panel)
                .overlay(
                    Rectangle()
                        .stroke(Theme.stroke, lineWidth: 3)
                )
                .shadow(color: Theme.accent.opacity(0.25), radius: 15)

            VStack(alignment: .leading, spacing: 10) {
                LogoView()

                pixelDivider

                Text("DOOM CAMPAIGNS")
                    .font(Theme.pixelFont(10))
                    .foregroundStyle(Theme.gold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                wadCard

                Spacer(minLength: 2)

                Button(action: model.play) {
                    HStack(spacing: 10) {
                        Image(systemName: "play.fill")

                        Text(
                            model.state == .paused
                                ? "CONTINUE"
                                : "PLAY"
                        )
                    }
                    .font(Theme.pixelFont(13))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 55)
                    .background(
                        LinearGradient(
                            colors: [
                                Theme.accent,
                                Theme.accentDeep
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Rectangle()
                            .stroke(Theme.gold.opacity(0.7), lineWidth: 2)
                    )
                    .shadow(color: Theme.accent.opacity(0.4), radius: 8)
                }
                .buttonStyle(PressScaleStyle())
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
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.down")
                        Text("IMPORT WAD")
                    }
                    .font(Theme.pixelFont(8))
                    .foregroundStyle(Theme.gold)
                    .frame(maxWidth: .infinity, minHeight: 43)
                    .background(Theme.panel)
                    .overlay(
                        Rectangle()
                            .stroke(Theme.stroke, lineWidth: 2)
                    )
                }
                .buttonStyle(PressScaleStyle())
            }
            .frame(maxWidth: 290)
        }
        .foregroundStyle(.white)
    }

    private var pixelDivider: some View {
        Rectangle()
            .fill(Theme.accent.opacity(0.8))
            .frame(height: 3)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Theme.gold.opacity(0.25))
                    .frame(height: 1)
                    .offset(y: 3)
            }
    }

    // MARK: - WAD Card

    private var wadCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("INSTALLED WADS")
                    .font(Theme.pixelFont(7))
                    .foregroundStyle(Theme.gold)

                Spacer()

                Text("\(model.availableWADs.count)")
                    .font(Theme.pixelFont(8))
                    .foregroundStyle(Theme.accent)
            }

            if model.availableWADs.isEmpty {
                Text("NO WAD FOUND")
                    .font(Theme.pixelFont(8))
                    .foregroundStyle(.orange)

                Text("IMPORT A SUPPORTED WAD FILE")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.55))
            } else {
                ForEach(
                    Array(model.availableWADs.prefix(3).enumerated()),
                    id: \.element.id
                ) { index, wad in
                    Button {
                        selectedWADIndex = index
                        model.play()
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "skull.fill")
                                .foregroundStyle(
                                    index == selectedWADIndex
                                        ? Theme.accent
                                        : .white.opacity(0.35)
                                )

                            VStack(alignment: .leading, spacing: 3) {
                                Text(wad.title.uppercased())
                                    .foregroundStyle(.white)
                                    .lineLimit(1)

                                Text(wad.url.lastPathComponent)
                                    .foregroundStyle(.white.opacity(0.45))
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 0)
                        }
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel)
        .overlay(
            Rectangle()
                .stroke(Theme.stroke, lineWidth: 2)
        )
    }

    // MARK: - Campaign Selection

    private var campaignSelection: some View {
        ZStack {
            menuBackground

            VStack(spacing: 12) {
                HStack {
                    Button {
                        model.cancelCampaignSelection()
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "chevron.left")
                            Text("BACK")
                        }
                        .font(Theme.pixelFont(8))
                        .foregroundStyle(Theme.gold)
                    }

                    Spacer()

                    Text("GAME SELECT")
                        .font(Theme.pixelFont(9))
                        .foregroundStyle(.white)
                }

                LogoView()

                Text("CHOOSE YOUR GAME")
                    .font(Theme.pixelFont(10))
                    .foregroundStyle(Theme.gold)

                pixelDivider

                if model.availableWADs.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 35))
                            .foregroundStyle(.orange)

                        Text("NO SUPPORTED IWAD")
                            .font(Theme.pixelFont(8))
                            .foregroundStyle(.orange)

                        Text("IMPORT A SUPPORTED WAD FILE")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    selectorPanel
                }

                Text("MOVE THE SKULL AND PRESS ACTION")
                    .font(Theme.pixelFont(7))
                    .foregroundStyle(.white.opacity(0.5))

                Spacer(minLength: 0)
            }
            .frame(maxWidth: 520)
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
        }
    }

    // MARK: - Skull Selector

    private var selectorPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Text("AVAILABLE GAMES")
                    .font(Theme.pixelFont(7))
                    .foregroundStyle(Theme.gold)

                Spacer()

                Text("\(model.availableWADs.count) FILES")
                    .font(Theme.pixelFont(7))
                    .foregroundStyle(.white.opacity(0.5))
            }

            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    LazyVStack(spacing: wadRowSpacing) {
                        ForEach(
                            Array(model.availableWADs.enumerated()),
                            id: \.element.id
                        ) { index, wad in
                            wadSelectorRow(wad, index: index)
                                .id(wad.id)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .frame(
                    height: visibleWADRows * wadRowHeight +
                    (visibleWADRows - 1) * wadRowSpacing
                )
                .scrollIndicators(.hidden)
                .onChange(of: selectedWADIndex) { newIndex in
                    guard model.availableWADs.indices.contains(newIndex) else {
                        return
                    }

                    withAnimation(.easeInOut(duration: 0.16)) {
                        proxy.scrollTo(
                            model.availableWADs[newIndex].id,
                            anchor: .center
                        )
                    }
                }
                .onAppear {
                    guard model.availableWADs.indices.contains(selectedWADIndex) else {
                        return
                    }

                    proxy.scrollTo(
                        model.availableWADs[selectedWADIndex].id,
                        anchor: .center
                    )
                }
            }

            selectorControls

            selectedWADInfo
        }
        .padding(12)
        .background(Theme.panel)
        .overlay(
            Rectangle()
                .stroke(Theme.stroke, lineWidth: 3)
        )
    }

    private func wadSelectorRow(
        _ wad: WADInfo,
        index: Int
    ) -> some View {
        let isSelected = index == selectedWADIndex

        return Button {
            withAnimation(.easeOut(duration: 0.12)) {
                selectedWADIndex = index
            }
        } label: {
            HStack(spacing: 10) {
                // Череп указывает выбранный WAD.
                Image(systemName: "skull.fill")
                    .font(.system(size: 25, weight: .black))
                    .foregroundStyle(
                        isSelected ? Theme.accent : .clear
                    )
                    .frame(width: 36)

                VStack(alignment: .leading, spacing: 6) {
                    Text(wad.title.uppercased())
                        .font(Theme.pixelFont(9))
                        .foregroundStyle(
                            isSelected ? Theme.gold : .white
                        )
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)

                    Text(wad.url.lastPathComponent)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)

                    Text("\(wad.episodeMaps) MAPS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(.green.opacity(0.85))
                }

                Spacer(minLength: 2)

                if isSelected {
                    Text("SELECTED")
                        .font(Theme.pixelFont(6))
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(.horizontal, 9)
            .frame(height: wadRowHeight)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected
                    ? Theme.accent.opacity(0.16)
                    : Theme.stone.opacity(0.85)
            )
            .overlay(
                Rectangle()
                    .stroke(
                        isSelected ? Theme.accent : Theme.stroke.opacity(0.55),
                        lineWidth: isSelected ? 2 : 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Selector Controls

    private var selectorControls: some View {
        HStack(spacing: 12) {
            selectorButton(
                symbol: "arrow.up",
                title: "UP",
                enabled: selectedWADIndex > 0
            ) {
                moveSkull(by: -1)
            }

            selectorButton(
                symbol: "arrow.down",
                title: "DOWN",
                enabled: selectedWADIndex < model.availableWADs.count - 1
            ) {
                moveSkull(by: 1)
            }

            selectorButton(
                symbol: "hand.tap.fill",
                title: "ACTION",
                enabled: selectedWAD != nil,
                isAction: true
            ) {
                confirmSelection()
            }
        }
    }

    private func selectorButton(
        symbol: String,
        title: String,
        enabled: Bool,
        isAction: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: isAction ? 22 : 20, weight: .black))

                Text(title)
                    .font(Theme.pixelFont(6))
            }
            .foregroundStyle(
                enabled
                    ? (isAction ? Theme.gold : .white)
                    : .white.opacity(0.2)
            )
            .frame(maxWidth: .infinity)
            .frame(height: 65)
            .background(
                isAction
                    ? Theme.accentDeep
                    : Theme.stoneLight
            )
            .overlay(
                Rectangle()
                    .stroke(
                        enabled
                            ? (isAction ? Theme.accent : Theme.stroke)
                            : Theme.stroke.opacity(0.25),
                        lineWidth: 2
                    )
            )
        }
        .buttonStyle(PressScaleStyle())
        .disabled(!enabled)
    }

    private func moveSkull(by amount: Int) {
        guard !model.availableWADs.isEmpty else {
            return
        }

        let newIndex = selectedWADIndex + amount

        guard model.availableWADs.indices.contains(newIndex) else {
            return
        }

        withAnimation(.easeInOut(duration: 0.15)) {
            selectedWADIndex = newIndex
        }
    }

    private func confirmSelection() {
        guard let wad = selectedWAD else {
            return
        }

        model.startWAD(wad)
    }

    // MARK: - Selected WAD Information

    private var selectedWADInfo: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("CURRENT SELECTION")
                .font(Theme.pixelFont(7))
                .foregroundStyle(Theme.gold)

            if let wad = selectedWAD {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "skull.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Theme.accent)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(wad.title.uppercased())
                            .font(Theme.pixelFont(8))
                            .foregroundStyle(.white)

                        Text(wad.campaign.subtitle)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.6))

                        Text(wad.url.lastPathComponent)
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundStyle(.green.opacity(0.85))
                            .lineLimit(1)
                    }

                    Spacer()
                }
            } else {
                Text("NO GAME SELECTED")
                    .font(Theme.pixelFont(7))
                    .foregroundStyle(.orange)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Theme.stone)
        .overlay(
            Rectangle()
                .stroke(Theme.stroke, lineWidth: 1)
        )
    }

    // MARK: - Unsupported WAD Window

    private func unsupportedOverlay(_ message: String) -> some View {
        ZStack {
            Color.black.opacity(0.88)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 65, weight: .regular))
                    .foregroundStyle(Theme.accent)
                    .shadow(color: Theme.accent.opacity(0.65), radius: 18)

                Text("NO SUPPORT")
                    .font(Theme.pixelFont(12))
                    .foregroundStyle(.white)

                Text(message)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    model.dismissUnsupportedWAD()
                } label: {
                    Text("CLOSE")
                        .font(Theme.pixelFont(9))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Theme.accentDeep)
                        .overlay(
                            Rectangle()
                                .stroke(Theme.accent, lineWidth: 2)
                        )
                }
                .buttonStyle(PressScaleStyle())
            }
            .padding(24)
            .frame(maxWidth: 390)
            .background(Theme.panel)
            .overlay(
                Rectangle()
                    .stroke(Theme.accent, lineWidth: 3)
            )
            .padding(24)
        }
        .transition(.opacity)
        .zIndex(100)
    }
}

// MARK: - Logo

struct LogoView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("MONTEX")
                .font(Theme.pixelFont(9))
                .foregroundStyle(Theme.gold)

            Text("DOOM")
                .font(
                    .system(
                        size: 48,
                        weight: .black,
                        design: .serif
                    )
                )
                .italic()
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color(red: 1, green: 0.65, blue: 0.25),
                            Theme.accent,
                            Theme.accentDeep
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(color: Theme.accent.opacity(0.8), radius: 10)
        }
    }
}

// MARK: - Engine Log

struct LogPanel: View {
    let logs: [LogLine]
    let statusText: String
    let statusColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("ENGINE LOG")
                    .font(Theme.pixelFont(8))

                Spacer()

                StatusIndicator(
                    text: statusText,
                    color: statusColor
                )
            }

            Rectangle()
                .fill(Theme.accent.opacity(0.7))
                .frame(height: 2)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(
                        alignment: .leading,
                        spacing: 4
                    ) {
                        ForEach(logs) { line in
                            Text(line.text)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(
                                    line.isError
                                        ? Color.red.opacity(0.95)
                                        : Color.white.opacity(0.75)
                                )
                                .frame(
                                    maxWidth: .infinity,
                                    alignment: .leading
                                )
                                .id(line.id)
                        }
                    }
                }
                .onChange(of: logs.last?.id) { id in
                    if let id {
                        proxy.scrollTo(id, anchor: .bottom)
                    }
                }
            }
        }
        .padding(12)
        .background(Color.black.opacity(0.65))
        .overlay(
            Rectangle()
                .stroke(Theme.stroke, lineWidth: 2)
        )
        .foregroundStyle(.white)
    }
}

// MARK: - Status Indicator

struct StatusIndicator: View {
    let text: String
    let color: Color

    @State private var pulse = false

    var body: some View {
        HStack(spacing: 6) {
            Rectangle()
                .fill(color)
                .frame(width: 7, height: 7)
                .shadow(color: color, radius: pulse ? 6 : 1)
                .onAppear {
                    withAnimation(
                        .easeInOut(duration: 0.9)
                            .repeatForever()
                    ) {
                        pulse = true
                    }
                }

            Text(text)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .background(color.opacity(0.12))
        .overlay(
            Rectangle()
                .stroke(color.opacity(0.35), lineWidth: 1)
        )
    }
}

// MARK: - Button Animation

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(
                .easeOut(duration: 0.12),
                value: configuration.isPressed
            )
    }
}
