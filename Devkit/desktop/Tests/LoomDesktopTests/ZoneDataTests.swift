#if os(Linux) || os(Windows)
import XCTest
@testable import LoomDesktop

final class ZoneDataTests: XCTestCase {
    private var root = URL(fileURLWithPath: "")

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("zoneinfo"), withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    func testAFolderCountsOnlyWithAllFourFiles() throws {
        let program = root.appendingPathComponent("LoomDesktop")
        for file in ZoneData.files {
            XCTAssertNil(ZoneData.folder(for: program))
            try Data([0]).write(to: root.appendingPathComponent("zoneinfo/" + file))
        }
        XCTAssertEqual(ZoneData.folder(for: program)?.path, root.appendingPathComponent("zoneinfo").path)
    }

    func testTheFilesAreNewerThanFoundation() throws {
        try XCTSkipIf(ProcessInfo.processInfo.environment.keys.contains(where: ZoneData.names), "the user has set newer data")
        XCTAssertLessThan(TimeZone.timeZoneDataVersion, "2026f")
        ZoneData.install()
        XCTAssertFalse(ProcessInfo.processInfo.environment.keys.contains(where: ZoneData.names))
    }

    #if os(Windows)
    func testAFolderThatICUCannotFindIsNotUsed() throws {
        try XCTSkipIf(ProcessInfo.processInfo.environment.keys.contains(where: ZoneData.names), "the user has set newer data")
        defer { ZoneData.set(nil) }
        ZoneData.set("\\")
        XCTAssertTrue(ZoneData.icuFindsFolder)
        ZoneData.set(root.appendingPathComponent("missing").path)
        XCTAssertFalse(ZoneData.icuFindsFolder)
        ZoneData.set(nil)
        XCTAssertFalse(ZoneData.icuFindsFolder)
    }
    #endif

    #if LOOM_CAPTURE && DEBUG
    func testTheProgramUsesTheFilesUnlessTheUserNamesAFolder() throws {
        let screen = root.appendingPathComponent("zone.loom")
        try Data("Text(formatDatePattern(1719792000, \"HH:mm\", \"en_US\", \"Asia/Almaty\"))".utf8).write(to: screen)
        XCTAssertTrue(try inspect(screen, folder: nil).contains("05:00"))
        XCTAssertFalse(try inspect(screen, folder: root.path).contains("05:00"))
    }

    private func inspect(_ screen: URL, folder: String?) throws -> String {
        let process = Process(), output = Pipe()
        #if os(Windows)
        let name = "LoomDesktop.exe"
        #else
        let name = "LoomDesktop"
        #endif
        let tests = try XCTUnwrap(CommandLine.arguments.first { $0.hasSuffix(".xctest") })
        process.executableURL = URL(fileURLWithPath: tests).deletingLastPathComponent().appendingPathComponent(name)
        process.arguments = [screen.path, "--inspect"]
        var environment = ProcessInfo.processInfo.environment.filter { !ZoneData.names($0.key) }
        environment[ZoneData.variable] = folder
        process.environment = environment
        process.standardOutput = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
        return String(decoding: data, as: UTF8.self)
    }
    #endif
}
#endif
