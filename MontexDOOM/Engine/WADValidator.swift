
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

    var id: String {
        url.standardizedFileURL.path
    }

    var title: String {
        if isFreedoom {
            return campaign == .phase1
                ? "Freedoom: Phase 1"
                : "Freedoom: Phase 2"
        }

        return campaign == .phase1
            ? "DOOM"
            : "DOOM II"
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

        guard countValue > 0,
              countValue <= UInt32(Int.max),
              offsetValue <= UInt32(Int.max) else {
            throw WADError.corrupted
        }

        let count = Int(countValue)
        let offset = Int(offsetValue)

        guard offset >= 12,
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

            let filePosition = Int(
                directory.readUInt32(at: start)
            )

            let length = Int(
                directory.readUInt32(at: start + 4)
            )

            guard filePosition >= 0,
                  length >= 0,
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

            guard !name.isEmpty else {
                names.append("")
                continue
            }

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

        guard validateMap(
            firstMap,
            names: names
        ) else {
            throw WADError.incompleteMap(firstMap)
        }

        return WADInfo(
            url: url,
            byteSize: size,
            lumpCount: count,
            episodeMaps: mapCount,
            isFreedoom: nameSet.contains("FREEDOOM"),
            campaign: campaign
        )
    }

    private static func isEpisodeMap(_ name: String) -> Bool {
        let chars = Array(name)

        guard chars.count == 4,
              chars[0] == "E",
              chars[1].isNumber,
              chars[2] == "M",
              chars[3].isNumber else {
            return false
        }

        return true
    }

    private static func isDoom2Map(_ name: String) -> Bool {
        let chars = Array(name)

        guard chars.count == 5,
              chars[0] == "M",
              chars[1] == "A",
              chars[2] == "P",
              chars[3].isNumber,
              chars[4].isNumber else {
            return false
        }

        return true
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
        guard offset >= 0,
              offset + 4 <= count else {
            return 0
        }

        return UInt32(self[startIndex + offset])
            | (UInt32(self[startIndex + offset + 1]) << 8)
            | (UInt32(self[startIndex + offset + 2]) << 16)
            | (UInt32(self[startIndex + offset + 3]) << 24)
    }
}
