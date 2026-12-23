
import Foundation
import SwiftUI
import CryptoKit
import Compression

struct LogLine: Identifiable, Equatable {
    let id = UUID()
    let time: Date
    let text: String
    let isError: Bool
}

@MainActor
final class EngineModel: ObservableObject {

    @Published private(set) var availableWADs: [WADInfo] = []
    @Published private(set) var availableMods: [PWADInfo] = []
    @Published var selectedModID: String?

    var selectedMod: PWADInfo? {
        availableMods.first { $0.id == selectedModID }
    }

    @Published private(set) var state: MXState = .idle
    @Published private(set) var logs: [LogLine] = []
    @Published private(set) var menuActive = false
    @Published private(set) var fps = 0

    @Published var isInGame = false
    @Published var showCampaignSelection = false
    @Published var alertMessage: String?
    @Published var unsupportedWADMessage: String?
    @Published private(set) var isDownloadingWADs = false
    @Published private(set) var wadDownloadStatus: String?
    @Published private(set) var wadDownloadError: String?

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
    private var didAttemptAutomaticRecovery = false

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

    private var modsURL: URL {
        documentsURL.appendingPathComponent("Mods", isDirectory: true)
    }

    private func locateMods() {
        let manager = FileManager.default
        let directories = (try? manager.contentsOfDirectory(
            at: modsURL, includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        var found: [PWADInfo] = []
        for directory in directories {
            guard UUID(uuidString: directory.lastPathComponent) != nil,
                  (try? directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { continue }
            let candidates = (try? manager.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            )) ?? []
            for file in candidates where file.pathExtension.lowercased() == "wad" {
                do { found.append(try PWADValidator.validate(file)) }
                catch { append("PWAD rejected: \(file.lastPathComponent): \(error.localizedDescription)", isError: true) }
            }
        }
        availableMods = found.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        if selectedMod == nil { selectedModID = nil }
    }

    private func importMod(_ source: URL) throws {
        let manager = FileManager.default
        // Validate the actual local copy; a Files provider may not expose normal
        // filesystem attributes on the security-scoped source URL.
        if let sourceSize = try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize,
           sourceSize > 128 * 1024 * 1024 {
            throw WADError.incompatibleMod("File exceeds the 128 MB size limit.")
        }
        let directory = modsURL.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent(source.lastPathComponent)
        do {
            try manager.copyItem(at: source, to: destination)
            let copied = try PWADValidator.validate(destination)

            locateMods()
            selectedModID = copied.id
            append("PWAD imported: \(copied.title), \(copied.maps.joined(separator: ", "))")
            alertMessage = "PWAD imported. Select a compatible IWAD to play."
        } catch {
            // Only remove the new, unique directory created by this import.
            try? manager.removeItem(at: directory)
            throw error
        }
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
        locateMods()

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
        locateMods()

        // Always open the library, including the empty state with import/recovery.
        showCampaignSelection = true

        if !hasAnyWAD && !didAttemptAutomaticRecovery {
            didAttemptAutomaticRecovery = true
            downloadMissingFreedoom()
        }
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
            let mod = try selectedMod.map { try PWADValidator.validate($0.url) }
            if let mod, !mod.supports(wad) {
                alertMessage = "Choose a compatible full DOOM or DOOM II IWAD for this mod."
                return
            }

            var dataPath = documentsURL
            if let mod {
                // Mod saves/config must not overwrite normal game saves.
                let folder = "Run-" + wad.campaign.rawValue + "-" + wad.url.lastPathComponent
                dataPath = mod.url.deletingLastPathComponent().appendingPathComponent(folder, isDirectory: true)
                try FileManager.default.createDirectory(at: dataPath, withIntermediateDirectories: true)
            }
            try bridge.start(withWADPath: wad.url.path,
                             modPath: mod?.url.path,
                             episode: mod?.episode ?? 0,
                             mapNumber: mod?.mapNumber ?? 0,
                             dataPath: dataPath.path)
            if let mod {
                append("PWAD: \(mod.title) / \(mod.firstMap)")
            }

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

    // MARK: - Freedoom recovery

    var canRecoverWADs: Bool {
        phase1WAD == nil || phase2WAD == nil
    }

    func downloadMissingFreedoom() {
        guard !isDownloadingWADs, canRecoverWADs else { return }

        isDownloadingWADs = true
        wadDownloadError = nil
        wadDownloadStatus = "Подготовка загрузки…"

        Task {
            await recoverFreedoom()
        }
    }

    private func recoverFreedoom() async {
        defer {
            isDownloadingWADs = false
            wadDownloadStatus = nil
        }

        let assets = FreedoomRelease.assets.filter { asset in
            !availableWADs.contains { $0.campaign == asset.campaign }
        }
        guard !assets.isEmpty else { return }

        do {
            wadDownloadStatus = "Загрузка Freedoom 0.13.0…"
            var request = URLRequest(url: FreedoomRelease.url)
            request.timeoutInterval = 90

            let (temporary, response) = try await URLSession.shared.download(for: request)
            defer { try? FileManager.default.removeItem(at: temporary) }

            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }

            // Only the pinned, official free release is accepted.
            let archive = try Data(contentsOf: temporary, options: .mappedIfSafe)
            guard archive.count == FreedoomRelease.archiveSize,
                  FreedoomRelease.digest(archive) == FreedoomRelease.archiveSHA256 else {
                throw WADError.corrupted
            }

            let manager = FileManager.default
            try manager.createDirectory(at: documentsURL, withIntermediateDirectories: true)
            var failures: [String] = []

            for (index, asset) in assets.enumerated() {
                if availableWADs.contains(where: { $0.campaign == asset.campaign }) {
                    continue
                }

                wadDownloadStatus = "Проверка \(index + 1)/\(assets.count): \(asset.name)"

                do {
                    let wad = try FreedoomRelease.extract(asset, from: archive)
                    let staging = documentsURL.appendingPathComponent(".recovery-\(UUID().uuidString).tmp")
                    defer { try? manager.removeItem(at: staging) }
                    try wad.write(to: staging, options: .atomic)

                    let info = try WADValidator.validate(staging)
                    guard info.isFreedoom, info.campaign == asset.campaign else {
                        throw WADError.unsupportedFormat
                    }

                    // Never overwrite an existing user-imported or bundled WAD.
                    var destination = documentsURL.appendingPathComponent(asset.name)
                    if manager.fileExists(atPath: destination.path) {
                        destination = documentsURL.appendingPathComponent(
                            "recovered-\(UUID().uuidString)-\(asset.name)"
                        )
                    }

                    try manager.moveItem(at: staging, to: destination)
                    append("Freedoom восстановлен: \(asset.name)")
                    locateWADs()
                } catch {
                    failures.append(asset.name)
                    append("Ошибка восстановления \(asset.name): \(error.localizedDescription)", isError: true)
                }
            }

            if !failures.isEmpty && canRecoverWADs {
                wadDownloadError = "Не удалось восстановить все кампании. Попробуйте ещё раз или импортируйте WAD вручную."
            }
        } catch {
            append("Ошибка загрузки Freedoom: \(error.localizedDescription)", isError: true)
            if canRecoverWADs {
                wadDownloadError = "Не удалось скачать Freedoom. Проверьте интернет или импортируйте WAD вручную."
            }
        }

        locateWADs()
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

                if try PWADValidator.magic(source) == "PWAD" {
                    try importMod(source)
                    return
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
                if !canRecoverWADs { wadDownloadError = nil }

                if bridge.hasStarted {
                    alertMessage =
                        "WAD успешно сохранён. Чтобы запустить его, перезапустите приложение."
                } else {
                    alertMessage =
                        "\(validatedInfo.title) успешно добавлен. Выберите игру в списке."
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


// MARK: - Official Freedoom 0.13.0 release
// These offsets identify the raw DEFLATE streams of the two official release
// entries. They are used only after the entire ZIP's exact SHA-256 is verified.
// No arbitrary ZIP paths are extracted and no third-party package is required.
private enum FreedoomRelease {
    struct Asset {
        let campaign: WADCampaign
        let name: String
        let offset: Int
        let compressedSize: Int
        let size: Int
        let sha256: String
    }

    static let url = URL(string: "https://github.com/freedoom/freedoom/releases/download/v0.13.0/freedoom-0.13.0.zip")!
    static let archiveSize = 24_143_781
    static let archiveSHA256 = "3f9b264f3e3ce503b4fb7f6bdcb1f419d93c7b546f4df3e874dd878db9688f59"

    static let assets: [Asset] = [
        Asset(
            campaign: .phase1, name: "freedoom1.wad",
            offset: 2_767_275, compressedSize: 10_366_530,
            size: 28_795_076,
            sha256: "7323bcc168c5a45ff10749b339960e98314740a734c30d4b9f3337001f9e703d"
        ),
        Asset(
            campaign: .phase2, name: "freedoom2.wad",
            offset: 13_133_864, compressedSize: 11_009_062,
            size: 28_787_748,
            sha256: "a8772e088847032510d97ba2312406a6998f21cbab44d4ff10696faa9c0ecd4b"
        )
    ]

    static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func extract(_ asset: Asset, from archive: Data) throws -> Data {
        guard asset.offset >= 0,
              asset.compressedSize > 0,
              asset.offset <= archive.count,
              asset.compressedSize <= archive.count - asset.offset,
              asset.size > 0 else {
            throw WADError.corrupted
        }

        let compressed = archive.subdata(in: asset.offset..<(asset.offset + asset.compressedSize))
        let capacity = asset.size
        var decoded = Data(count: capacity)
        let count = decoded.withUnsafeMutableBytes { (destination: UnsafeMutableRawBufferPointer) in
            compressed.withUnsafeBytes { (source: UnsafeRawBufferPointer) in
                guard let dst = destination.bindMemory(to: UInt8.self).baseAddress,
                      let src = source.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(
                    dst, capacity,
                    src, asset.compressedSize,
                    nil, COMPRESSION_ZLIB
                )
            }
        }

        guard count == capacity, digest(decoded) == asset.sha256 else {
            throw WADError.corrupted
        }
        return decoded
    }
}
