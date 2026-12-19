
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

    @Published private(set) var availableWADs: [WADInfo] = []

    @Published private(set) var state: MXState = .idle
    @Published private(set) var logs: [LogLine] = []
    @Published private(set) var menuActive = false
    @Published private(set) var fps = 0

    @Published var isInGame = false
    @Published var showCampaignSelection = false
    @Published var alertMessage: String?
    @Published var unsupportedWADMessage: String?

    @Published private(set) var selectedCampaign: WADCampaign?

    @Published var showFPS: Bool {
        didSet {
            UserDefaults.standard.set(showFPS, forKey: "settings.showFPS")
        }
    }

    @Published var lookSensitivity: Double {
        didSet {
            UserDefaults.standard.set(lookSensitivity, forKey: "settings.lookSensitivity")
        }
    }

    @Published var controlOpacity: Double {
        didSet {
            UserDefaults.standard.set(controlOpacity, forKey: "settings.controlOpacity")
        }
    }

    @Published var autoPause: Bool {
        didSet {
            UserDefaults.standard.set(autoPause, forKey: "settings.autoPause")
        }
    }

    private let bridge = MXEngineBridge.shared

    private var pollTimer: Timer?
    private var bootstrapped = false

    init() {
        let defaults = UserDefaults.standard

        showFPS = defaults.object(forKey: "settings.showFPS") as? Bool ?? true
        lookSensitivity = defaults.object(forKey: "settings.lookSensitivity") as? Double ?? 1.0
        controlOpacity = defaults.object(forKey: "settings.controlOpacity") as? Double ?? 0.85
        autoPause = defaults.object(forKey: "settings.autoPause") as? Bool ?? true
    }

    private var documentsURL: URL {
        FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]
    }

    // MARK: - Compatibility

    var hasAnyWAD: Bool {
        !availableWADs.isEmpty
    }

    var phase1WAD: WADInfo? {
        availableWADs.first { $0.campaign == .phase1 }
    }

    var phase2WAD: WADInfo? {
        availableWADs.first { $0.campaign == .phase2 }
    }

    var phase1WADSource: String {
        phase1WAD.map { sourceDescription(for: $0) } ?? ""
    }

    var phase2WADSource: String {
        phase2WAD.map { sourceDescription(for: $0) } ?? ""
    }

    var wad: WADInfo? {
        phase1WAD
    }

    var wadSource: String {
        phase1WADSource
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
            "Montex DOOM \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") — doomgeneric engine"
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
        var found: [WADInfo] = []
        var checkedPaths = Set<String>()

        let fileManager = FileManager.default

        let importedFiles =
            (try? fileManager.contentsOfDirectory(
                at: documentsURL,
                includingPropertiesForKeys: [.fileSizeKey],
                options: [.skipsHiddenFiles]
            )) ?? []

        let bundledFiles: [URL] = [
            Bundle.main.url(forResource: "freedoom1", withExtension: "wad"),
            Bundle.main.url(forResource: "freedoom2", withExtension: "wad")
        ].compactMap { $0 }

        let candidates = importedFiles.filter {
            $0.pathExtension.lowercased() == "wad"
        } + bundledFiles

        for url in candidates {
            let path = url.standardizedFileURL.path

            guard checkedPaths.insert(path).inserted else {
                continue
            }

            do {
                let info = try WADValidator.validate(url)
                found.append(info)

                append(
                    "WAD OK: \(url.lastPathComponent) — \(info.title), \(info.episodeMaps) карт"
                )
            } catch {
                append(
                    "WAD отклонён (\(url.lastPathComponent)): \(error.localizedDescription)",
                    isError: true
                )
            }
        }

        availableWADs = found.sorted {
            if $0.campaign != $1.campaign {
                return $0.campaign == .phase1
            }

            return $0.url.lastPathComponent.localizedCaseInsensitiveCompare(
                $1.url.lastPathComponent
            ) == .orderedAscending
        }

        if availableWADs.isEmpty {
            append("Не найдено поддерживаемых WAD-файлов.", isError: true)
        } else {
            append("Найдено поддерживаемых WAD: \(availableWADs.count)")
        }
    }

    private func sourceDescription(for wad: WADInfo) -> String {
        wad.url.deletingLastPathComponent().standardizedFileURL ==
            documentsURL.standardizedFileURL
            ? "импортирован"
            : "встроен в приложение"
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

        locateWADs()

        guard hasAnyWAD else {
            alertMessage =
                "Нет поддерживаемых WAD-файлов. Импортируйте DOOM IWAD или Freedoom IWAD."
            return
        }

        showCampaignSelection = true
    }

    func cancelCampaignSelection() {
        showCampaignSelection = false
    }

    func startCampaign(_ campaign: WADCampaign) {
        guard let wad = availableWADs.first(
            where: { $0.campaign == campaign }
        ) else {
            alertMessage = "Для этой кампании не найден WAD-файл."
            return
        }

        startWAD(wad)
    }

    func startWAD(_ wad: WADInfo) {
        guard !bridge.hasStarted else {
            alertMessage =
                "Движок уже запущен. Для смены WAD перезапустите приложение."
            return
        }

        guard FileManager.default.fileExists(atPath: wad.url.path) else {
            alertMessage =
                "Файл WAD больше не существует. Импортируйте его заново."
            locateWADs()
            return
        }

        do {
            try bridge.start(withWADPath: wad.url.path)

            selectedCampaign = wad.campaign
            showCampaignSelection = false
            isInGame = true

            append("Запуск: \(wad.title)")
            append("IWAD: \(wad.url.lastPathComponent)")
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
            guard let source = urls.first else {
                return
            }

            let scoped = source.startAccessingSecurityScopedResource()

            defer {
                if scoped {
                    source.stopAccessingSecurityScopedResource()
                }
            }

            do {
                guard source.pathExtension.lowercased() == "wad" else {
                    throw WADError.unsupportedFormat
                }

                let validatedInfo = try WADValidator.validate(source)
                let fileManager = FileManager.default

                try fileManager.createDirectory(
                    at: documentsURL,
                    withIntermediateDirectories: true
                )

                let destination = documentsURL.appendingPathComponent(
                    UUID().uuidString + ".wad"
                )

                let temporary = documentsURL.appendingPathComponent(
                    ".import-\(UUID().uuidString).tmp"
                )

                do {
                    try fileManager.copyItem(at: source, to: temporary)

                    let copiedInfo = try WADValidator.validate(temporary)

                    guard copiedInfo.campaign == validatedInfo.campaign else {
                        throw WADError.unsupportedFormat
                    }

                    try fileManager.moveItem(at: temporary, to: destination)
                } catch {
                    try? fileManager.removeItem(at: temporary)
                    throw error
                }

                append(
                    "Импортирован \(source.lastPathComponent) — \(validatedInfo.title)"
                )

                locateWADs()

                if bridge.hasStarted {
                    alertMessage =
                        "WAD успешно сохранён. Чтобы запустить его, перезапустите приложение."
                } else {
                    alertMessage =
                        "\(validatedInfo.title) успешно добавлен. Нажмите PLAY для выбора игры."
                }
            } catch {
                let message = error.localizedDescription
                unsupportedWADMessage = message

                append(
                    "WAD не поддерживается: \(message)",
                    isError: true
                )
            }
        }
    }

    func dismissUnsupportedWAD() {
        unsupportedWADMessage = nil
    }

    // MARK: - Game Navigation

    func returnToMenu() {
        bridge.pause()
        isInGame = false
    }

    func scenePhaseChanged(_ phase: ScenePhase) {
        guard bridge.hasStarted, autoPause else {
            return
        }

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
        bridge.setLookX(
            Float(value.x * lookSensitivity)
        )
    }

    func key(_ key: MXKey, pressed: Bool) {
        let isActionKey = key == .use || key == .fire

        let resolvedKey: MXKey =
            menuActive && isActionKey ? .enter : key

        let keyName: String

        switch key {
        case .use:
            keyName = "USE"
        case .fire:
            keyName = "FIRE"
        case .enter:
            keyName = "ENTER"
        case .nextWeapon:
            keyName = "NEXT WEAPON"
        case .escape:
            keyName = "ESCAPE"
        case .map:
            keyName = "MAP"
        case .yes:
            keyName = "YES"
        case .no:
            keyName = "NO"
        @unknown default:
            keyName = "KEY"
        }

        append(
            "INPUT: \(keyName) \(pressed ? "DOWN" : "UP")"
            + (menuActive && isActionKey ? " → ENTER" : "")
        )

        bridge.send(resolvedKey, pressed: pressed)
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
            return "ДВИЖОК ВЫКЛЮЧЕН"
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
