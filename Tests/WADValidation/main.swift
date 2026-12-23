import Foundation

// Synthetic headers/directory/record sizes only, not playable maps.
func le(_ value: Int) -> Data {
    Data((0..<4).map { UInt8(truncatingIfNeeded: UInt32(value) >> ($0 * 8)) })
}
func fixture(_ magic: String, _ lumps: [(String, Int)]) -> Data {
    var file = Data(magic.utf8)
    file.append(le(lumps.count))
    file.append(le(0))
    var directory = Data()
    for (name, size) in lumps {
        directory.append(le(file.count))
        directory.append(le(size))
        let bytes = Data(name.utf8)
        directory.append(bytes)
        directory.append(Data(repeating: 0, count: 8 - bytes.count))
        file.append(Data(repeating: 0, count: size))
    }
    file.replaceSubrange(8..<12, with: le(file.count))
    file.append(directory)
    return file
}
func map(_ name: String) -> [(String, Int)] {
    [(name, 0), ("THINGS", 10), ("LINEDEFS", 14), ("SIDEDEFS", 30),
     ("VERTEXES", 4), ("SEGS", 12), ("SSECTORS", 4), ("NODES", 0),
     ("SECTORS", 26), ("REJECT", 0), ("BLOCKMAP", 8)]
}
func expect(_ result: Bool, _ message: String) {
    precondition(result, message)
}

func run() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    func write(_ name: String, _ data: Data) throws -> URL {
        let url = dir.appendingPathComponent(name + ".wad")
        try data.write(to: url)
        return url
    }
    func rejects(_ name: String, _ data: Data) throws {
        let url = try write(name, data)
        do {
            _ = try PWADValidator.validate(url)
            fatalError("Expected rejection: " + name)
        } catch { print("Rejected: " + name) }
    }

    let phase2 = try PWADValidator.validate(write("map02", fixture("PWAD", map("MAP02"))))
    expect(phase2.campaign == .phase2 && phase2.episode == 0 && phase2.mapNumber == 2, "Doom II warp")
    let phase1 = try PWADValidator.validate(write("episode", fixture("PWAD", map("E2M3") + map("E1M4"))))
    expect(phase1.campaign == .phase1 && phase1.episode == 1 && phase1.mapNumber == 4, "Episode warp")
    let baseLumps: [(String, Int)] = [("PLAYPAL", 1), ("COLORMAP", 1), ("PNAMES", 1), ("TEXTURE1", 1)]
    let base2 = try WADValidator.validate(write("base2", fixture("IWAD", baseLumps + map("MAP01"))))
    let base1 = try WADValidator.validate(write("base1", fixture("IWAD", baseLumps + map("E1M1") + map("E3M1"))))
    let shareware = try WADValidator.validate(write("shareware", fixture("IWAD", baseLumps + map("E1M1"))))
    expect(phase2.supports(base2) && !phase2.supports(base1), "Doom II compatibility")
    expect(phase1.supports(base1) && !phase1.supports(shareware), "Full Doom I required")
    let resource = try PWADValidator.validate(write("sounds", fixture("PWAD", [("DSPISTOL", 32)])))
    expect(resource.campaign == nil && resource.maps.isEmpty && resource.mapNumber == 0, "Resource mod starts at menu")
    expect(resource.supports(base1) && resource.supports(base2) && !resource.supports(shareware), "Resource mod compatibility")
    try rejects("orphaned-map-lumps", fixture("PWAD", [("THINGS", 10)]))
    try rejects("empty-resource", fixture("PWAD", [("S_START", 0), ("S_END", 0)]))

    try rejects("IWAD-as-mod", fixture("IWAD", map("MAP01")))
    try rejects("missing-map-lump", fixture("PWAD", Array(map("MAP01").dropLast())))
    try rejects("mixed-campaign", fixture("PWAD", map("MAP02") + map("E1M1")))
    try rejects("Hexen", fixture("PWAD", map("MAP01") + [("BEHAVIOR", 4)]))
    try rejects("UDMF", fixture("PWAD", [("MAP01", 0), ("TEXTMAP", 20), ("ENDMAP", 0)]))
    try rejects("extended-map", fixture("PWAD", map("MAP33")))
    try rejects("truncated", Data(fixture("PWAD", map("MAP01")).dropLast()))
    var invalid = fixture("PWAD", map("MAP01"))
    invalid.replaceSubrange(8..<12, with: le(Int(UInt32.max)))
    try rejects("invalid-offset", invalid)
    print("PWAD validation tests passed")
}
try run()
