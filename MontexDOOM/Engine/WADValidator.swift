import Foundation

/// Reads a WAD directory and checks that it is a playable DOOM 1 style IWAD (Freedoom Phase 1).
struct WADInfo: Equatable {
    let url: URL
    let byteSize: Int
    let lumpCount: Int
    let episodeMaps: Int
    let isFreedoom: Bool

    var title: String { isFreedoom ? "Freedoom: Phase 1" : "DOOM-совместимый IWAD" }
}

enum WADError: LocalizedError {
    case unreadable(String)
    case notIWAD(String)
    case corrupted
    case phase2
    case noMaps

    var errorDescription: String? {
        switch self {
        case .unreadable(let reason): return "Не удалось прочитать файл: \(reason)"
        case .notIWAD(let magic): return "Это не IWAD (заголовок \"\(magic)\"). Нужен freedoom1.wad."
        case .corrupted: return "Каталог лампов WAD повреждён или обрезан."
        case .phase2: return "Это Freedoom Phase 2 / DOOM II (карты MAPxx). Нужен Freedoom Phase 1 (freedoom1.wad)."
        case .noMaps: return "В WAD нет карт E1M1… — файл не подходит."
        }
    }
}

enum WADValidator {
    static func validate(_ url: URL) throws -> WADInfo {
        let handle: FileHandle
        do { handle = try FileHandle(forReadingFrom: url) } catch { throw WADError.unreadable(error.localizedDescription) }
        defer { try? handle.close() }

        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        guard size >= 12, let header = try handle.read(upToCount: 12), header.count == 12 else { throw WADError.corrupted }
        let magic = String(decoding: header.prefix(4), as: UTF8.self)
        guard magic == "IWAD" else { throw WADError.notIWAD(magic) }

        let count = Int(header.readInt32(at: 4))
        let offset = Int(header.readInt32(at: 8))
        guard count > 0, offset >= 12, offset + count * 16 <= size else { throw WADError.corrupted }

        try handle.seek(toOffset: UInt64(offset))
        guard let dir = try handle.read(upToCount: count * 16), dir.count == count * 16 else { throw WADError.corrupted }

        var names = Set<String>()
        for i in 0..<count {
            let start = i * 16
            let filePos = Int(dir.readInt32(at: start)), length = Int(dir.readInt32(at: start + 4))
            guard filePos >= 0, length >= 0, filePos + length <= size else { throw WADError.corrupted }
            let raw = dir.subdata(in: (start + 8)..<(start + 16))
            names.insert(String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self).uppercased())
        }
        let episodeMaps = names.filter { $0.count == 4 && $0.hasPrefix("E") && $0.dropFirst(2).hasPrefix("M") }.count
        if episodeMaps == 0 { throw names.contains("MAP01") ? WADError.phase2 : WADError.noMaps }
        guard names.contains("PLAYPAL"), names.contains("E1M1") else { throw WADError.noMaps }

        return WADInfo(url: url, byteSize: size, lumpCount: count, episodeMaps: episodeMaps,
                       isFreedoom: names.contains("FREEDOOM"))
    }
}

private extension Data {
    func readInt32(at offset: Int) -> Int32 {
        var value: Int32 = 0
        for i in 0..<4 { value |= Int32(self[self.startIndex + offset + i]) << (8 * i) }
        return value
    }
}
