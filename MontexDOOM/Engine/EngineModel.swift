import Foundation
import SwiftUI

struct LogLine: Identifiable, Equatable {
    let id = UUID()
    let time: Date
    let text: String
    let isError: Bool
}

@MainActor
final class EngineModel: ObservableObject {

    @Published private(set) var phase1WAD: WADInfo?
    @Published private(set) var phase2WAD: WADInfo?

    @Published private(set) var phase1WADSource = ""
    @Published private(set) var phase2WADSource = ""

    @Published private(set) var state: MXState = .idle
    @Published private(set) var logs: [LogLine] = []
    @Published private(set) var menuActive = false
    @Published private(set) var fps = 0

    @Published var isInGame = false
    @Published var showCampaignSelection = false
    @Published var alertMessage: String?

    @Published private(set) var selectedCampaign: WADCampaign?

    private let bridge = MXEngineBridge.shared

    private var pollTimer: Timer?
    private var bootstrapped = false

    private var documentsURL: URL {
        FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]
    }

    // MARK: - Compatibility

    var wad: WADInfo? {
        phase1WAD
    }

    var wadSource: String {
        phase1WADSource
    }

    var hasAnyWAD: Bool {
        phase1WAD != nil || phase2WAD != nil
    }

    // MARK: - Startup

    func bootstrap() {
        guard !bootstrapped else { return }

        bootstrapped = true

        bridge.logHandler = { [weak self] line in
            Task { @MainActor in
                self?.append(line)
            }
        }

        append(
            "Montex DOOM \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") — engine: doomgeneric (Chocolate Doom codebase)"
        )

        locateWADs()

        pollTimer = Timer.scheduledTimer(
            withTimeInterval: 0.15,
            repeats: true
        ) { [weak self] _ in
            Task { @MainActor in
                self?.poll()
            }
        }
    }

    // MARK: - WAD Detection

    private func locateWADs() {
        phase1WAD = nil
        phase2WAD = nil

        phase1WADSource = ""
        phase2WADSource = ""

        for campaign in WADCampaign.allCases {
            let candidates: [(URL?, String)] = [
                (
                    documentsURL.appendingPathComponent(campaign.fileName),
                    "импортирован"
                ),
                (
                    Bundle.main.url(
                        forResource: campaign.rawValue,
                        withExtension: "wad"
                    ),
                    "встроен в приложение"
                )
            ]

            for (url, source) in candidates {
                guard let url,
                      FileManager.default.fileExists(atPath: url.path)
                else {
                    continue
                }

                do {
                    let info = try WADValidator.validate(url)

                    guard info.campaign == campaign else {
                        append(
                            "WAD \(url.lastPathComponent) содержит другую кампанию.",
                            isError: true
                        )
                        continue
                    }

                    switch campaign {
                    case .phase1:
                        phase1WAD = info
                        phase1WADSource = source

                    case .phase2:
                        phase2WAD = info
                        phase2WADSource = source
                    }

                    append(
                        "WAD OK: \(url.lastPathComponent) — \(info.title), \(info.episodeMaps) карт (\(source))"
                    )

                    break

                } catch {
                    append(
                        "WAD отклонён (\(url.lastPathComponent)): \(error.localizedDescription)",
                        isError: true
                    )
                }
            }
        }

        if phase1WAD == nil {
            append(
                "Freedoom Phase 1 не найден.",
                isError: true
            )
        }

        if phase2WAD == nil {
            append(
                "Freedoom Phase 2 не найден. Добавьте freedoom2.wad.",
                isError: true
            )
        }
    }

    // MARK: - Campaign Selection

    func play() {
        if bridge.hasStarted {
            switch bridge.state {
            case .stopped:
                alertMessage =
                    "Игра была закрыта через меню DOOM. Перезапустите приложение, чтобы начать снова."

            case .error:
                alertMessage =
                    "Ошибка движка: \(bridge.lastError)\nПерезапустите приложение."

            default:
                bridge.resume()
                isInGame = true
            }

            return
        }

        guard hasAnyWAD else {
            alertMessage =
                "Не найдено ни одного WAD. Импортируйте freedoom1.wad или freedoom2.wad."
            return
        }

        showCampaignSelection = true
    }

    func cancelCampaignSelection() {
        showCampaignSelection = false
    }

    func startCampaign(_ campaign: WADCampaign) {
        guard !bridge.hasStarted else {
            alertMessage =
                "Движок уже запущен. Для смены кампании перезапустите приложение."
            return
        }

        let selectedWAD: WADInfo?

        switch campaign {
        case .phase1:
            selectedWAD = phase1WAD

        case .phase2:
            selectedWAD = phase2WAD
        }

        guard let selectedWAD else {
            alertMessage =
                "\(campaign.title) не найден. Добавьте \(campaign.fileName) в Resources или импортируйте его."
            return
        }

        do {
            try bridge.start(withWADPath: selectedWAD.url.path)

            selectedCampaign = campaign
            showCampaignSelection = false
            isInGame = true

            append("Запуск \(campaign.title)…")
            append("IWAD: \(selectedWAD.url.lastPathComponent)")

        } catch {
            alertMessage = error.localizedDescription

            append(
                "Не удалось запустить: \(error.localizedDescription)",
                isError: true
            )
        }
    }

    // MARK: - Import WAD

    func importWAD(from result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            append(
                "Импорт отменён: \(error.localizedDescription)",
                isError: true
            )

        case .success(let urls):
            guard let source = urls.first else { return }

            let scoped =
                source.startAccessingSecurityScopedResource()

            defer {
                if scoped {
                    source.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let info = try WADValidator.validate(source)
                let campaign = info.campaign

                let destination =
                    documentsURL.appendingPathComponent(campaign.fileName)

                let temp =
                    documentsURL.appendingPathComponent(
                        ".import-\(campaign.rawValue).wad"
                    )

                try? FileManager.default.removeItem(at: temp)

                try FileManager.default.copyItem(
                    at: source,
                    to: temp
                )

                if FileManager.default.fileExists(
                    atPath: destination.path
                ) {
                    try FileManager.default.removeItem(at: destination)
                }

                try FileManager.default.moveItem(
                    at: temp,
                    to: destination
                )

                append(
                    "Импортирован \(source.lastPathComponent) как \(campaign.title)"
                )

                locateWADs()

                if bridge.hasStarted {
                    alertMessage =
                        "WAD сохранён. Чтобы запустить другую кампанию, перезапустите приложение."
                } else {
                    alertMessage =
                        "\(campaign.title) успешно импортирован. Теперь нажмите PLAY и выберите кампанию."
                }

            } catch {
                alertMessage = error.localizedDescription

                append(
                    "Импорт не прошёл проверку: \(error.localizedDescription)",
                    isError: true
                )
            }
        }
    }

    // MARK: - Game Navigation

    func returnToMenu() {
        bridge.pause()
        isInGame = false
    }

    func scenePhaseChanged(_ phase: ScenePhase) {
        guard bridge.hasStarted else { return }

        switch phase {
        case .background, .inactive:
            if bridge.state == .running {
                bridge.pause()
            }

        case .active:
            if isInGame && bridge.state == .paused {
                bridge.resume()
            }

        @unknown default:
            break
        }
    }

    // MARK: - FPS

    func updateFPS(_ value: Int) {
        fps = max(0, value)
    }

    // MARK: - Input

    func setMove(_ value: CGPoint) {
        bridge.setMoveX(
            Float(value.x),
            y: Float(value.y)
        )
    }

    func setLook(_ value: CGPoint) {
        bridge.setLookX(Float(value.x))
    }

    func key(_ key: MXKey, pressed: Bool) {
        bridge.send(key, pressed: pressed)
    }

    // MARK: - Status

    private func poll() {
        let newState = bridge.state

        if newState != state {
            state = newState

            if newState == .error {
                append(
                    "ОШИБКА ДВИЖКА: \(bridge.lastError)",
                    isError: true
                )

                isInGame = false
                alertMessage = "Ошибка движка: \(bridge.lastError)"

            } else if newState == .stopped {
                isInGame = false
            }
        }

        let menu = bridge.menuActive

        if menu != menuActive {
            menuActive = menu
        }
    }

    private func append(
        _ text: String,
        isError: Bool = false
    ) {
        let error =
            isError ||
            text.localizedCaseInsensitiveContains("error") ||
            text.contains("FATAL")

        logs.append(
            LogLine(
                time: Date(),
                text: text,
                isError: error
            )
        )

        if logs.count > 400 {
            logs.removeFirst(logs.count - 400)
        }
    }

    // MARK: - UI Status

    var statusText: String {
        switch state {
        case .idle:
            return hasAnyWAD ? "ГОТОВ" : "НЕТ WAD"

        case .starting:
            return "ЗАПУСК"

        case .running:
            return "РАБОТАЕТ"

        case .paused:
            return "ПАУЗА"

        case .stopped:
            return "ВЫКЛЮЧЕН"

        case .error:
            return "ОШИБКА"

        @unknown default:
            return "—"
        }
    }

    var statusColor: Color {
        switch state {
        case .running:
            return .green

        case .paused, .starting:
            return .yellow

        case .error:
            return .red

        case .stopped:
            return .gray

        default:
            return hasAnyWAD
                ? Color(red: 0.4, green: 0.8, blue: 1)
                : .orange
        }
    }
}