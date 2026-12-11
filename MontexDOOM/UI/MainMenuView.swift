import SwiftUI
import UniformTypeIdentifiers

enum Theme {
    static let accent = Color(red: 0.89, green: 0.14, blue: 0.10)
    static let accentDeep = Color(red: 0.45, green: 0.03, blue: 0.03)
    static let panel = Color.white.opacity(0.05)
    static let stroke = Color.white.opacity(0.10)
}

struct MainMenuView: View {
    @EnvironmentObject private var model: EngineModel
    @State private var showImporter = false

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
            allowedContentTypes: [.data],
            allowsMultipleSelection: false
        ) {
            model.importWAD(from: $0)
        }
        .alert(
            "Montex DOOM",
            isPresented: Binding(
                get: { model.alertMessage != nil },
                set: { if !$0 { model.alertMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.alertMessage ?? "")
        }
        .onAppear {
            model.bootstrap()
        }
    }

    // MARK: - Main Menu

    private var mainMenu: some View {
        ZStack {
            menuBackground

            HStack(spacing: 18) {
                leftColumn

                LogPanel(
                    logs: model.logs,
                    statusText: model.statusText,
                    statusColor: model.statusColor
                )
                .frame(maxWidth: 330)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
    }

    // MARK: - Background

    private var menuBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.02, blue: 0.02),
                    .black,
                    Color(red: 0.08, green: 0.01, blue: 0.01)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [Theme.accent.opacity(0.22), .clear],
                center: .topLeading,
                startRadius: 10,
                endRadius: 520
            )
            .ignoresSafeArea()
        }
    }

    // MARK: - Left Column

    private var leftColumn: some View {
        HStack(spacing: 20) {
            Image(uiImage: UIImage(named: "cover") ?? UIImage())
                .resizable()
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: 14,
                        style: .continuous
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Theme.stroke)
                )
                .shadow(
                    color: Theme.accent.opacity(0.35),
                    radius: 24
                )
                .frame(maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 12) {
                LogoView()

                Text("FREEDOOM CAMPAIGNS")
                    .font(
                        .system(
                            size: 15,
                            weight: .heavy,
                            design: .rounded
                        )
                    )
                    .foregroundStyle(.white.opacity(0.85))

                wadCard

                Spacer(minLength: 4)

                Button(action: model.play) {
                    HStack(spacing: 10) {
                        Image(systemName: "play.fill")

                        Text(
                            model.state == .paused
                                ? "CONTINUE"
                                : "PLAY"
                        )
                    }
                    .font(
                        .system(
                            size: 24,
                            weight: .black,
                            design: .rounded
                        )
                    )
                    .frame(
                        maxWidth: .infinity,
                        minHeight: 58
                    )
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
                    .clipShape(
                        RoundedRectangle(
                            cornerRadius: 16,
                            style: .continuous
                        )
                    )
                    .shadow(
                        color: Theme.accent.opacity(0.6),
                        radius: 16,
                        y: 4
                    )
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
                    Label(
                        "IMPORT WAD",
                        systemImage: "square.and.arrow.down"
                    )
                    .font(
                        .system(
                            size: 15,
                            weight: .bold,
                            design: .rounded
                        )
                    )
                    .frame(
                        maxWidth: .infinity,
                        minHeight: 42
                    )
                    .background(Theme.panel)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.stroke)
                    )
                    .clipShape(
                        RoundedRectangle(
                            cornerRadius: 12,
                            style: .continuous
                        )
                    )
                }
                .buttonStyle(PressScaleStyle())
            }
            .frame(maxWidth: 280)
        }
        .foregroundStyle(.white)
    }

    // MARK: - WAD Card

    private var wadCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            campaignStatusRow(
                campaign: .phase1,
                wad: model.phase1WAD,
                source: model.phase1WADSource
            )

            Divider()
                .overlay(Theme.stroke)

            campaignStatusRow(
                campaign: .phase2,
                wad: model.phase2WAD,
                source: model.phase2WADSource
            )
        }
        .font(
            .system(
                size: 11,
                weight: .medium,
                design: .monospaced
            )
        )
        .padding(10)
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .background(Theme.panel)
        .clipShape(
            RoundedRectangle(
                cornerRadius: 10,
                style: .continuous
            )
        )
    }

    private func campaignStatusRow(
        campaign: WADCampaign,
        wad: WADInfo?,
        source: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if let wad {
                Label(
                    campaign.title,
                    systemImage: "checkmark.seal.fill"
                )
                .foregroundStyle(.green)

                Text(
                    "\(wad.episodeMaps) карт · \(ByteCountFormatter.string(fromByteCount: Int64(wad.byteSize), countStyle: .file))"
                )
                .foregroundStyle(.white.opacity(0.8))

                Text("Источник: \(source)")
                    .foregroundStyle(.white.opacity(0.5))
            } else {
                Label(
                    "\(campaign.title) — НЕ НАЙДЕН",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .foregroundStyle(.orange)

                Text(campaign.fileName)
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
    }

    // MARK: - Campaign Selection

    private var campaignSelection: some View {
        ZStack {
            menuBackground

            VStack(spacing: 18) {
                HStack {
                    Button {
                        model.cancelCampaignSelection()
                    } label: {
                        Label("BACK", systemImage: "chevron.left")
                            .font(
                                .system(
                                    size: 13,
                                    weight: .bold,
                                    design: .rounded
                                )
                            )
                            .foregroundStyle(.white.opacity(0.8))
                    }

                    Spacer()

                    Text("CAMPAIGN SELECT")
                        .font(
                            .system(
                                size: 13,
                                weight: .heavy,
                                design: .rounded
                            )
                        )
                        .foregroundStyle(.white.opacity(0.7))
                }

                Spacer(minLength: 4)

                LogoView()

                Text("CHOOSE YOUR CAMPAIGN")
                    .font(
                        .system(
                            size: 16,
                            weight: .black,
                            design: .rounded
                        )
                    )
                    .foregroundStyle(.white.opacity(0.85))

                campaignButton(
                    campaign: .phase1,
                    wad: model.phase1WAD
                )

                campaignButton(
                    campaign: .phase2,
                    wad: model.phase2WAD
                )

                Spacer(minLength: 4)

                Text("Select a campaign to start the game.")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .frame(maxWidth: 520)
            .padding(24)
        }
    }

    private func campaignButton(
        campaign: WADCampaign,
        wad: WADInfo?
    ) -> some View {
        Button {
            model.startCampaign(campaign)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "skull.fill")
                    .font(.system(size: 25, weight: .black))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 48, height: 48)
                    .background(Theme.accent.opacity(0.12))
                    .clipShape(
                        RoundedRectangle(cornerRadius: 12)
                    )

                VStack(alignment: .leading, spacing: 5) {
                    Text(campaign.title.uppercased())
                        .font(
                            .system(
                                size: 17,
                                weight: .black,
                                design: .rounded
                            )
                        )
                        .foregroundStyle(.white)

                    Text(campaign.subtitle)
                        .font(
                            .system(
                                size: 10,
                                weight: .medium,
                                design: .monospaced
                            )
                        )
                        .foregroundStyle(.white.opacity(0.55))

                    if let wad {
                        Text(
                            "\(wad.episodeMaps) MAPS · \(wad.url.lastPathComponent)"
                        )
                        .font(
                            .system(
                                size: 10,
                                weight: .medium,
                                design: .monospaced
                            )
                        )
                        .foregroundStyle(.green)
                    } else {
                        Text("WAD NOT FOUND · \(campaign.fileName)")
                            .font(
                                .system(
                                    size: 10,
                                    weight: .bold,
                                    design: .monospaced
                                )
                            )
                            .foregroundStyle(.orange)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .padding(15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [
                        Theme.accent.opacity(wad == nil ? 0.04 : 0.22),
                        Color.white.opacity(0.04)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15)
                    .stroke(
                        wad == nil
                            ? Theme.stroke
                            : Theme.accent.opacity(0.55),
                        lineWidth: 1
                    )
            )
            .clipShape(
                RoundedRectangle(
                    cornerRadius: 15,
                    style: .continuous
                )
            )
        }
        .buttonStyle(PressScaleStyle())
        .disabled(wad == nil)
        .opacity(wad == nil ? 0.48 : 1)
    }
}

// MARK: - Logo

struct LogoView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: -6) {
            Text("MONTEX")
                .font(
                    .system(
                        size: 16,
                        weight: .heavy,
                        design: .rounded
                    )
                )
                .foregroundStyle(.white.opacity(0.7))

            Text("DOOM")
                .font(
                    .system(
                        size: 50,
                        weight: .black,
                        design: .default
                    )
                )
                .italic()
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color(red: 1, green: 0.55, blue: 0.2),
                            Theme.accent,
                            Theme.accentDeep
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(
                    color: Theme.accent.opacity(0.7),
                    radius: 12
                )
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
                    .font(
                        .system(
                            size: 12,
                            weight: .heavy,
                            design: .rounded
                        )
                    )

                Spacer()

                StatusIndicator(
                    text: statusText,
                    color: statusColor
                )
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(
                        alignment: .leading,
                        spacing: 3
                    ) {
                        ForEach(logs) { line in
                            Text(line.text)
                                .font(
                                    .system(
                                        size: 10.5,
                                        design: .monospaced
                                    )
                                )
                                .foregroundStyle(
                                    line.isError
                                        ? Color.red.opacity(0.9)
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
                        proxy.scrollTo(
                            id,
                            anchor: .bottom
                        )
                    }
                }
            }
        }
        .padding(12)
        .background(Color.black.opacity(0.45))
        .background(.ultraThinMaterial)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Theme.stroke)
        )
        .clipShape(
            RoundedRectangle(
                cornerRadius: 16,
                style: .continuous
            )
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
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
                .shadow(
                    color: color,
                    radius: pulse ? 6 : 1
                )
                .onAppear {
                    withAnimation(
                        .easeInOut(duration: 0.9)
                            .repeatForever()
                    ) {
                        pulse = true
                    }
                }

            Text(text)
                .font(
                    .system(
                        size: 11,
                        weight: .bold,
                        design: .monospaced
                    )
                )
                .foregroundStyle(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.12))
        .clipShape(Capsule())
    }
}

// MARK: - Button Animation

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(
                configuration.isPressed ? 0.96 : 1
            )
            .animation(
                .easeOut(duration: 0.12),
                value: configuration.isPressed
            )
    }
}