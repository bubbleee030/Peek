import XCTest
@testable import PeekCore

/// Real-world archives: legacy filename encodings, damage, and extra formats.
final class ArchiveRobustnessTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("peekrob-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    // MARK: Names

    /// Older Windows tools store names in the system code page, unflagged.
    func testDecodesBig5ZipNames() throws {
        let zip = try zipWithRawName([0xB3, 0xF8, 0xA7, 0x69]) // 報告
        let contents = try ArchiveSource(url: zip, preferredLanguages: ["zh-Hant-TW"]).read()
        XCTAssertEqual(contents.items.map(\.name), ["報告.txt"])
    }

    func testDecodesShiftJISZipNamesForJapaneseUsers() throws {
        let zip = try zipWithRawName([0x93, 0xFA, 0x96, 0x7B]) // 日本
        let contents = try ArchiveSource(url: zip, preferredLanguages: ["ja-JP"]).read()
        XCTAssertEqual(contents.items.map(\.name), ["日本.txt"])
    }

    func testKeepsUnicodeNamesInEveryFormat() throws {
        let folder = root.appendingPathComponent("資料夾")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "hi".write(to: folder.appendingPathComponent("報告.txt"), atomically: true, encoding: .utf8)
        for (name, args) in [("u.zip", ["--format", "zip"]), ("u.7z", ["--format", "7zip"]),
                             ("u.tar.gz", ["-z"]), ("u.tar.xz", ["-J"]), ("u.tar.bz2", ["-j"])] {
            let archive = root.appendingPathComponent(name)
            try run("/usr/bin/bsdtar", ["-cf", archive.path] + args + ["-C", root.path, "資料夾"])
            let contents = try ArchiveSource(url: archive).read()
            XCTAssertEqual(contents.items.map(\.name), ["資料夾"], name)
            XCTAssertEqual(contents.items.first?.children?.map(\.name), ["報告.txt"], name)
        }
    }

    // MARK: Damage and cancellation

    func testTruncatedArchiveListsWhatWasReadable() throws {
        let archive = try truncatedTarGz()
        let contents = try ArchiveSource(url: archive).read()
        XCTAssertEqual(contents.items.first?.name, "1-first.txt")
        XCTAssertEqual(contents.stopReason, .damaged)
    }

    func testIntactArchiveIsComplete() throws {
        let zip = try zipWithRawName(Array("abcd".utf8))
        XCTAssertNil(try ArchiveSource(url: zip).read().stopReason)
    }

    func testStopsAtTimeLimit() throws {
        let archive = try truncatedTarGz()
        let contents = try ArchiveSource(url: archive, timeLimit: 0).read()
        XCTAssertEqual(contents.stopReason, .timeLimit)
    }

    func testCancelledReadThrows() async throws {
        let archive = try truncatedTarGz()
        let task = Task { () throws -> PreviewContents in
            while !Task.isCancelled { await Task.yield() }
            return try ArchiveSource(url: archive).read()
        }
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("expected CancellationError")
        } catch { XCTAssertTrue(error is CancellationError, "\(error)") }
    }

    // MARK: Single compressed files

    func testBareXzAndBzip2ListTheDecompressedFile() throws {
        let file = root.appendingPathComponent("notes.txt")
        try "hello\n".write(to: file, atomically: true, encoding: .utf8)
        try run("/usr/bin/bzip2", ["-k", file.path])
        // libarchive's raw writer is the stock way to make a bare .xz on macOS.
        try run("/usr/bin/bsdtar", ["-cJf", root.appendingPathComponent("notes.txt.xz").path,
                                    "--format", "raw", "-C", root.path, "notes.txt"])
        for name in ["notes.txt.bz2", "notes.txt.xz"] {
            let contents = try ArchiveSource(url: root.appendingPathComponent(name)).read()
            XCTAssertEqual(contents.items.map(\.name), ["notes.txt"], name)
            XCTAssertEqual(contents.items.first?.sizeBytes, 6, name)
        }
    }

    // MARK: Fixtures

    /// Zips "AAAA.txt", then swaps the ASCII placeholder for raw code-page bytes.
    private func zipWithRawName(_ bytes: [UInt8]) throws -> URL {
        precondition(bytes.count == 4)
        let file = root.appendingPathComponent("AAAA.txt")
        try "x".write(to: file, atomically: true, encoding: .utf8)
        let zip = root.appendingPathComponent("raw.zip")
        try run("/usr/bin/zip", ["-q", "-j", zip.path, file.path])
        var data = try Data(contentsOf: zip)
        while let range = data.range(of: Data("AAAA".utf8)) { data.replaceSubrange(range, with: bytes) }
        try data.write(to: zip)
        return zip
    }

    /// A small file followed by incompressible data, cut off half way.
    private func truncatedTarGz() throws -> URL {
        try "hi".write(to: root.appendingPathComponent("1-first.txt"), atomically: true, encoding: .utf8)
        let noise = Data((0..<2_000_000).map { _ in UInt8.random(in: 0...255) })
        try noise.write(to: root.appendingPathComponent("2-noise.bin"))
        let archive = root.appendingPathComponent("cut.tar.gz")
        try run("/usr/bin/tar", ["-czf", archive.path, "-C", root.path, "1-first.txt", "2-noise.bin"])
        let whole = try Data(contentsOf: archive)
        try whole.prefix(whole.count / 2).write(to: archive)
        return archive
    }

    private func run(_ tool: String, _ args: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        try p.run()
        p.waitUntilExit()
        XCTAssertEqual(p.terminationStatus, 0, "\(tool) \(args)")
    }
}
