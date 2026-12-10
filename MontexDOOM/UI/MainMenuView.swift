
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

                Text("FREEDOOM PHASE 1")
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
                    model.wad == nil &&
                    model.state == .idle
                )
                .opacity(
                    model.wad == nil &&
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
        VStack(alignment: .leading, spacing: 4) {
            if let wad = model.wad {
                Label(
                    wad.url.lastPathComponent,
                    systemImage: "checkmark.seal.fill"
                )
                .foregroundStyle(.green)

                Text(
                    "\(wad.title) · \(wad.episodeMaps) карт · \(ByteCountFormatter.string(fromByteCount: Int64(wad.byteSize), countStyle: .file))"
                )

                Text("Источник: \(model.wadSource)")
                    .foregroundStyle(.white.opacity(0.5))
            } else {
                Label(
                    "WAD не найден",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .foregroundStyle(.orange)

                Text("Импортируйте freedoom1.wad через Файлы")
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .font(
            .system(
                size: 12,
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
