
import Foundation

enum WADCampaign: String, CaseIterable, Identifiable {
    case phase1 = "phase1"
    case phase2 = "phase2"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .phase1: return "DOOM / Freedoom Phase 1"
        case .phase2: return "DOOM II / Freedoom Phase 2"
        }
    }

    var subtitle: String {
        switch self {
        case .phase1: return "Episode maps · E1M1"
        case .phase2: return "Doom II maps · MAP01"
        }
    }

    var mapLabel: String {
        switch self {
        case .phase1: return "EPISODES"
        case .phase2: return "MAPS"
        }
    }
}

struct WADInfo: Identifiable, Equatable {
    let url: URL
    let byteSize: Int
    let lumpCount: Int
    let episodeMaps: Int
    let isFreedoom: Bool
    let campaign: WADCampaign
    let maxEpisode: Int

    var supportsMods: Bool { campaign == .phase2 || maxEpisode >= 3 }

    var id: String {
        url.standardizedFileURL.path
    }

    var title: String {
        if isFreedoom {
            return campaign == .phase1
                ? "Freedoom: Phase 1"
                : "Freedoom: Phase 2"
        }

        return campaign == .phase1 ? "DOOM" : "DOOM II"
    }
}

enum WADError: LocalizedError {
    case unreadable(String)
    case notIWAD(String)
    case corrupted
    case missingResources
    case noSupportedMaps
    case incompleteMap(String)
    case unsupportedFormat
    case incompatibleMod(String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let reason):
            return "Не удалось прочитать файл: \(reason)"

        case .notIWAD(let magic):
            return """
            НЕТ ПОДДЕРЖКИ

            Файл не является IWAD.
            Заголовок файла: "\(magic)".
            """

        case .corrupted:
            return """
            НЕТ ПОДДЕРЖКИ

            WAD повреждён или имеет неправильный каталог ресурсов.
            """

        case .missingResources:
            return """
            НЕТ ПОДДЕРЖКИ

            В WAD отсутствуют необходимые игровые ресурсы.
            """

        case .noSupportedMaps:
            return """
            НЕТ ПОДДЕРЖКИ

            Не найдена поддерживаемая карта E1M1 или MAP01.
            """

        case .incompleteMap(let name):
            return """
            НЕТ ПОДДЕРЖКИ

            Карта \(name) повреждена или не содержит необходимые игровые данные.
            """

        case .incompatibleMod(let reason):
            return "PWAD: \(reason)"

        case .unsupportedFormat:
            return """
            НЕТ ПОДДЕРЖКИ

            Этот формат WAD не поддерживается движком MontexDOOM.
            """
        }
    }
}

enum WADValidator {

    private static let requiredGlobalLumps: Set<String> = [
        "PLAYPAL",
        "COLORMAP",
        "PNAMES",
        "TEXTURE1"
    ]

    private static let requiredMapLumps: Set<String> = [
        "THINGS",
        "LINEDEFS",
        "SIDEDEFS",
        "VERTEXES",
        "SEGS",
        "SSECTORS",
        "NODES",
        "SECTORS",
        "BLOCKMAP"
    ]

    static func validate(_ url: URL) throws -> WADInfo {
        let handle: FileHandle

        do {
            handle = try FileHandle(forReadingFrom: url)
        } catch {
            throw WADError.unreadable(error.localizedDescription)
        }

        defer {
            try? handle.close()
        }

        let attributes = try? FileManager.default.attributesOfItem(
            atPath: url.path
        )

        let size = (attributes?[.size] as? NSNumber)?.intValue ?? 0

        guard size >= 12 else {
            throw WADError.corrupted
        }

        guard let header = try handle.read(upToCount: 12),
              header.count == 12 else {
            throw WADError.corrupted
        }

        let magic = String(
            decoding: header.prefix(4),
            as: UTF8.self
        )

        guard magic == "IWAD" else {
            throw WADError.notIWAD(magic)
        }

        let countValue = header.readUInt32(at: 4)
        let offsetValue = header.readUInt32(at: 8)

        // Безопасное преобразование UInt32 -> Int.
        // UInt32(Int.max) использовать нельзя.
        guard let count = Int(exactly: countValue),
              let offset = Int(exactly: offsetValue),
              count > 0,
              offset >= 12,
              offset <= size,
              count <= (size - offset) / 16 else {
            throw WADError.corrupted
        }

        let directorySize = count * 16

        try handle.seek(toOffset: UInt64(offset))

        guard let directory = try handle.read(upToCount: directorySize),
              directory.count == directorySize else {
            throw WADError.corrupted
        }

        var names: [String] = []
        names.reserveCapacity(count)

        for index in 0..<count {
            let start = index * 16

            let filePositionValue =
                directory.readUInt32(at: start)

            let lengthValue =
                directory.readUInt32(at: start + 4)

            guard let filePosition = Int(exactly: filePositionValue),
                  let length = Int(exactly: lengthValue),
                  filePosition <= size,
                  length <= size - filePosition else {
                throw WADError.corrupted
            }

            let raw = directory.subdata(
                in: (start + 8)..<(start + 16)
            )

            let name = String(
                decoding: raw.prefix { $0 != 0 },
                as: UTF8.self
            )
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()

            names.append(name)
        }

        let nameSet = Set(names)

        guard requiredGlobalLumps.isSubset(of: nameSet) else {
            throw WADError.missingResources
        }

        let episodeMaps = names.filter {
            isEpisodeMap($0)
        }

        let doom2Maps = names.filter {
            isDoom2Map($0)
        }

        let campaign: WADCampaign
        let firstMap: String
        let mapCount: Int

        if nameSet.contains("E1M1") && !episodeMaps.isEmpty {
            campaign = .phase1
            firstMap = "E1M1"
            mapCount = episodeMaps.count

        } else if nameSet.contains("MAP01") && !doom2Maps.isEmpty {
            campaign = .phase2
            firstMap = "MAP01"
            mapCount = doom2Maps.count

        } else {
            throw WADError.noSupportedMaps
        }

        guard validateMap(firstMap, names: names) else {
            throw WADError.incompleteMap(firstMap)
        }

        return WADInfo(
            url: url,
            byteSize: size,
            lumpCount: count,
            episodeMaps: mapCount,
            isFreedoom: nameSet.contains("FREEDOOM"),
            campaign: campaign,
            maxEpisode: episodeMaps.compactMap { Int(String($0.dropFirst().prefix(1))) }.max() ?? 0
        )
    }

    private static func isEpisodeMap(_ name: String) -> Bool {
        let chars = Array(name)

        return chars.count == 4 &&
            chars[0] == "E" &&
            chars[1].isNumber &&
            chars[2] == "M" &&
            chars[3].isNumber
    }

    private static func isDoom2Map(_ name: String) -> Bool {
        let chars = Array(name)

        return chars.count == 5 &&
            chars[0] == "M" &&
            chars[1] == "A" &&
            chars[2] == "P" &&
            chars[3].isNumber &&
            chars[4].isNumber
    }

    private static func validateMap(
        _ marker: String,
        names: [String]
    ) -> Bool {
        guard let markerIndex = names.firstIndex(of: marker) else {
            return false
        }

        let start = markerIndex + 1
        let end = min(start + 16, names.count)

        guard start < end else {
            return false
        }

        let mapLumps = Set(names[start..<end])

        return requiredMapLumps.isSubset(of: mapLumps)
    }
}

private extension Data {

    func readUInt32(at offset: Int) -> UInt32 {
        guard offset >= 0, offset + 4 <= count else {
            return 0
        }

        return UInt32(self[startIndex + offset])
            | (UInt32(self[startIndex + offset + 1]) << 8)
            | (UInt32(self[startIndex + offset + 2]) << 16)
            | (UInt32(self[startIndex + offset + 3]) << 24)
    }
}

// Classic map add-ons. PWADs must never be treated as standalone IWADs.
struct PWADInfo: Identifiable, Equatable {
    let url: URL
    // A resource-only PWAD has no map markers; let the player choose either full IWAD.
    let campaign: WADCampaign?
    let maps: [String]
    let byteSize: Int
    var id: String { url.standardizedFileURL.path }
    var title: String { url.deletingPathExtension().lastPathComponent }
    var firstMap: String { maps.first ?? "MAIN MENU" }
    var campaignLabel: String {
        switch campaign {
        case .phase1?: return "DOOM I"
        case .phase2?: return "DOOM II"
        case nil: return "RESOURCE MOD"
        }
    }
    var episode: Int {
        campaign == .phase1 ? Int(String(firstMap.dropFirst().prefix(1))) ?? 1 : 0
    }
    var mapNumber: Int {
        guard let first = maps.first else { return 0 }
        return Int(String(campaign == .phase1 ? first.suffix(1) : first.suffix(2))) ?? 0
    }
    func supports(_ wad: WADInfo) -> Bool {
        guard wad.supportsMods else { return false }
        guard let campaign else { return true }
        guard wad.campaign == campaign else { return false }
        if campaign == .phase2 { return true }
        return maps.allSatisfy {
            (Int(String($0.dropFirst().prefix(1))) ?? 99) <= wad.maxEpisode
        }
    }
}

enum PWADValidator {
    private static let order = [
        "THINGS", "LINEDEFS", "SIDEDEFS", "VERTEXES", "SEGS",
        "SSECTORS", "NODES", "SECTORS", "REJECT", "BLOCKMAP"
    ]
    private static let widths = [10, 14, 30, 4, 12, 4, 28, 26, 1, 2]

    static func magic(_ url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let header = try handle.read(upToCount: 4), header.count == 4 else {
            throw WADError.corrupted
        }
        return String(decoding: header, as: UTF8.self)
    }

    static func validate(_ url: URL) throws -> PWADInfo {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attributes[.size] as? NSNumber)?.intValue ?? 0
        guard size >= 12 else { throw WADError.corrupted }
        guard size <= 128 * 1024 * 1024 else {
            throw WADError.incompatibleMod("File exceeds the 128 MB size limit.")
        }
        // Some iOS Files providers omit the type attribute for regular files.
        if let fileType = attributes[.type] as? FileAttributeType, fileType != .typeRegular {
            throw WADError.incompatibleMod("Select a regular .wad file.")
        }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let header = try handle.read(upToCount: 12), header.count == 12,
              String(decoding: header.prefix(4), as: UTF8.self) == "PWAD" else {
            throw WADError.unsupportedFormat
        }
        let count = Int(header.readUInt32(at: 4))
        let offset = Int(header.readUInt32(at: 8))
        guard count > 0, count <= 250_000, offset >= 12, offset <= size,
              count <= (size - offset) / 16 else { throw WADError.corrupted }
        try handle.seek(toOffset: UInt64(offset))
        guard let directory = try handle.read(upToCount: count * 16),
              directory.count == count * 16 else { throw WADError.corrupted }
        var names: [String] = []
        var sizes: [Int] = []
        names.reserveCapacity(count)
        sizes.reserveCapacity(count)
        for index in 0..<count {
            let start = index * 16
            let position = Int(directory.readUInt32(at: start))
            let length = Int(directory.readUInt32(at: start + 4))
            guard position <= size, length <= size - position else { throw WADError.corrupted }
            let raw = directory[(start + 8)..<(start + 16)]
            names.append(String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self).uppercased())
            sizes.append(length)
        }
        // Explain unsupported formats instead of showing the generic WAD error.
        let unsupported: Set<String> = ["BEHAVIOR", "TEXTMAP", "ENDMAP", "ZSCRIPT", "DECORATE", "DEHACKED"]
        let incompatible = unsupported.intersection(names).sorted()
        if !incompatible.isEmpty {
            throw WADError.incompatibleMod("Unsupported engine features: " + incompatible.joined(separator: ", ") + ". Use a classic Doom-format mod.")
        }
        var campaign: WADCampaign?
        var maps = Set<String>()
        for (index, name) in names.enumerated() {
            let chars = Array(name)
            let kind: WADCampaign
            if chars.count == 4, chars[0] == "E", chars[2] == "M",
               let episode = Int(String(chars[1])), let map = Int(String(chars[3])) {
                guard (1...4).contains(episode), (1...9).contains(map) else {
                    throw WADError.unsupportedFormat
                }
                kind = .phase1
            } else if name.count == 5, name.hasPrefix("MAP"),
                      let map = Int(name.suffix(2)) {
                guard (1...32).contains(map) else { throw WADError.unsupportedFormat }
                kind = .phase2
            } else { continue }
            guard campaign == nil || campaign == kind else {
                throw WADError.incompatibleMod("Mixed Doom I and Doom II maps in a single PWAD.")
            }
            campaign = kind
            guard index + order.count < names.count else { throw WADError.incompleteMap(name) }
            for (relative, lump) in order.enumerated() {
                let entry = index + 1 + relative
                guard names[entry] == lump,
                      sizes[entry] % widths[relative] == 0 else {
                    throw WADError.incompleteMap(name)
                }
                if relative < 6 || relative == 7 {
                    guard sizes[entry] > 0 else { throw WADError.incompleteMap(name) }
                }
                if lump == "BLOCKMAP" && sizes[entry] < 8 {
                    throw WADError.incompleteMap(name)
                }
            }
            guard maps.insert(name).inserted else { throw WADError.unsupportedFormat }
        }
        // Texture, sound and graphics patches often contain no level markers.
        // Do not mistake them for malformed map PWADs.
        if maps.isEmpty {
            let mapLumps = Set(order)
            guard mapLumps.isDisjoint(with: names), sizes.contains(where: { $0 > 0 }) else {
                throw WADError.incompatibleMod("Missing map marker or empty PWAD.")
            }
        }
        return PWADInfo(url: url, campaign: campaign, maps: maps.sorted(), byteSize: size)
    }
}
