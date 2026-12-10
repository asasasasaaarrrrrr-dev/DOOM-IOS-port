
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
    @Published private(set) var wad: WADInfo?
    @Published private(set) var wadSource = ""
    @Published private(set) var state: MXState = .idle
    @Published private(set) var logs: [LogLine] = []
    @Published private(set) var menuActive = false
    @Published var isInGame = false
    @Published var alertMessage: String?

    private let bridge = MXEngineBridge.shared
    private var pollTimer: Timer?
    private var bootstrapped = false

    static let wadFileName = "freedoom1.wad"

    private var documentsURL: URL {
        FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]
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

        locateWAD()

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

    /// 1. Imported WAD from Documents.
    /// 2. Bundled WAD inside the application.

    private func locateWAD() {
        let candidates: [(URL?, String)] = [
            (
                documentsURL.appendingPathComponent(Self.wadFileName),
                "импортирован"
            ),
            (
                Bundle.main.url(
                    forResource: "freedoom1",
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

                wad = info
                wadSource = source

                append(
                    "WAD OK: \(url.lastPathComponent) — \(info.title), \(info.lumpCount) lumps, \(info.episodeMaps) карт (\(source))"
                )

                return
            } catch {
                append(
                    "WAD отклонён (\(url.lastPathComponent)): \(error.localizedDescription)",
                    isError: true
                )
            }
        }

        wad = nil
        wadSource = ""

        append(
            "freedoom1.wad не найден — нажмите IMPORT WAD",
            isError: true
        )
    }

    // MARK: - Actions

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

        guard let wad else {
            alertMessage = "Сначала импортируйте freedoom1.wad."
            return
        }

        do {
            try bridge.start(withWADPath: wad.url.path)

            append("Запуск движка…")
            isInGame = true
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

            let scoped = source.startAccessingSecurityScopedResource()

            defer {
                if scoped {
                    source.stopAccessingSecurityScopedResource()
                }
            }

            do {
                _ = try WADValidator.validate(source)

                let destination = documentsURL.appendingPathComponent(
                    Self.wadFileName
                )

                let temp = documentsURL.appendingPathComponent(
                    ".import.wad"
                )

                try? FileManager.default.removeItem(at: temp)

                try FileManager.default.copyItem(
                    at: source,
                    to: temp
                )

                if FileManager.default.fileExists(
                    atPath: destination.path
                ) {
                    _ = try FileManager.default.replaceItemAt(
                        destination,
                        withItemAt: temp
                    )
                } else {
                    try FileManager.default.moveItem(
                        at: temp,
                        to: destination
                    )
                }

                append("Импортирован \(source.lastPathComponent)")

                locateWAD()

                if bridge.hasStarted {
                    alertMessage =
                        "WAD сохранён. Он будет использован после перезапуска приложения."
                } else {
                    play()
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
            return wad == nil ? "НЕТ WAD" : "ГОТОВ"

        case .starting:
            return "ЗАПУСК"

        case .running:
            return "РАБОТАЕТ"

        case .paused:
            return "ПАУЗА"

        case .stopped:
            return "ОСТАНОВЛЕН"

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
            return wad == nil
                ? .orange
                : Color(red: 0.4, green: 0.8, blue: 1)
        }
    }
}
