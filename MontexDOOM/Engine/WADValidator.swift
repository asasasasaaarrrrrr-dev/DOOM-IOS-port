import Foundation

enum WADCampaign: String, CaseIterable, Identifiable {
    case phase1 = "freedoom1"
    case phase2 = "freedoom2"

    var id: String { rawValue }

    var fileName: String {
        "\(rawValue).wad"
    }

    var title: String {
        switch self {
        case .phase1:
            return "Freedoom: Phase 1"
        case .phase2:
            return "Freedoom: Phase 2"
        }
    }

    var subtitle: String {
        switch self {
        case .phase1:
            return "DOOM-style campaign · E1M1"
        case .phase2:
            return "DOOM II-style campaign · MAP01"
        }
    }

    var mapLabel: String {
        switch self {
        case .phase1:
            return "EPISODES"
        case .phase2:
            return "MAPS"
        }
    }
}

struct WADInfo: Equatable {
    let url: URL
    let byteSize: Int
    let lumpCount: Int
    let episodeMaps: Int
    let isFreedoom: Bool
    let campaign: WADCampaign

    var title: String {
        isFreedoom
            ? campaign.title
            : "DOOM-совместимый IWAD"
    }
}

enum WADError: LocalizedError {
    case unreadable(String)
    case notIWAD(String)
    case corrupted
    case noMaps

    var errorDescription: String? {
        switch self {
        case .unreadable(let reason):
            return "Не удалось прочитать файл: \(reason)"

        case .notIWAD(let magic):
            return """
            Это не IWAD (заголовок "\(magic)").
            Нужен Freedoom Phase 1 или Freedoom Phase 2.
            """

        case .corrupted:
            return "Каталог лампов WAD повреждён или обрезан."

        case .noMaps:
            return """
            В WAD не найдены карты E1M1 или MAP01.
            Файл не подходит для Montex DOOM.
            """
        }
    }
}

enum WADValidator {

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

        let attributes =
            try? FileManager.default.attributesOfItem(atPath: url.path)

        let size =
            (attributes?[.size] as? NSNumber)?.intValue ?? 0

        guard size >= 12,
              let header = try handle.read(upToCount: 12),
              header.count == 12 else {
            throw WADError.corrupted
        }

        let magic =
            String(decoding: header.prefix(4), as: UTF8.self)

        guard magic == "IWAD" else {
            throw WADError.notIWAD(magic)
        }

        let count = Int(header.readUInt32(at: 4))
        let offset = Int(header.readUInt32(at: 8))

        guard count > 0,
              offset >= 12,
              offset <= size,
              count <= (size - offset) / 16 else {
            throw WADError.corrupted
        }

        try handle.seek(toOffset: UInt64(offset))

        let directorySize = count * 16

        guard let directory =
                try handle.read(upToCount: directorySize),
              directory.count == directorySize else {
            throw WADError.corrupted
        }

        var names = Set<String>()

        for index in 0..<count {
            let start = index * 16

            let filePosition =
                Int(directory.readUInt32(at: start))

            let length =
                Int(directory.readUInt32(at: start + 4))

            guard filePosition >= 0,
                  length >= 0,
                  filePosition <= size,
                  length <= size - filePosition else {
                throw WADError.corrupted
            }

            let raw =
                directory.subdata(in: (start + 8)..<(start + 16))

            let name =
                String(
                    decoding: raw.prefix { $0 != 0 },
                    as: UTF8.self
                ).uppercased()

            names.insert(name)
        }

        guard names.contains("PLAYPAL") else {
            throw WADError.noMaps
        }

        let episodeMaps = names.filter { name in
            name.count == 4 &&
            name.hasPrefix("E") &&
            name.dropFirst(2).hasPrefix("M")
        }.count

        let doom2Maps = names.filter { name in
            guard name.count == 5,
                  name.hasPrefix("MAP") else {
                return false
            }

            return Int(name.suffix(2)) != nil
        }.count

        let campaign: WADCampaign
        let mapCount: Int

        if names.contains("E1M1") && episodeMaps > 0 {
            campaign = .phase1
            mapCount = episodeMaps

        } else if names.contains("MAP01") && doom2Maps > 0 {
            campaign = .phase2
            mapCount = doom2Maps

        } else {
            throw WADError.noMaps
        }

        return WADInfo(
            url: url,
            byteSize: size,
            lumpCount: count,
            episodeMaps: mapCount,
            isFreedoom: names.contains("FREEDOOM"),
            campaign: campaign
        )
    }
}

private extension Data {

    func readUInt32(at offset: Int) -> UInt32 {
        var value: UInt32 = 0

        for index in 0..<4 {
            value |= UInt32(self[self.startIndex + offset + index])
                << (8 * index)
        }

        return value
    }
}