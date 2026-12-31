import XCTest

final class PlannerFilesTests: XCTestCase {
    private var root: URL!
    private var files: PlannerFiles { PlannerFiles(root: root) }

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private func json(_ text: String) throws -> JSON {
        try JSONDecoder().decode(JSON.self, from: Data(text.utf8))
    }

    func testMergeKeepsFieldsThePatchDoesNotName() throws {
        let old = try json(#"{"mood":"good","habits":{"h1":true},"journal":"Hi"}"#)
        let patch = try json(#"{"mood":null,"habits":{"h2":true}}"#)
        XCTAssertEqual(old.merged(with: patch), try json(#"{"mood":null,"habits":{"h1":true,"h2":true},"journal":"Hi"}"#))
    }

    func testWriteThenReadGivesTheSameThing() throws {
        let doc = try json(#"{"title":"A \"quoted\" é 🎉","value":0.025,"done":false,"order":1799244013972,"list":[1,"a",null]}"#)
        try PlannerFiles.write(doc, to: files.url("goals", "g1"))
        XCTAssertEqual(files.readAll(), ["goals": ["g1": doc]])
        let text = try String(contentsOf: files.url("goals", "g1"), encoding: .utf8)
        XCTAssertTrue(text.contains("1799244013972"), "whole numbers stay whole: \(text)")
    }

    func testNamesThatLeaveTheFolderAreRefused() {
        for bad in ["..", "a/b", "", ".hidden", "a b", "é", String(repeating: "a", count: 121)] {
            XCTAssertThrowsError(try files.url("goals", bad), bad)
            XCTAssertThrowsError(try files.url(bad, "g1"), bad)
        }
        XCTAssertNoThrow(try files.url("days", "2027-01-05"))
    }

    func testAFileStillDownloadingKeepsItsLastKnownValue() throws {
        let doc = try json(#"{"title":"Known"}"#)
        let folder = root.appendingPathComponent("goals")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data().write(to: folder.appendingPathComponent(".g1.json.icloud"))
        try Data("{half".utf8).write(to: folder.appendingPathComponent("g2.json"))
        XCTAssertEqual(files.readAll(known: ["goals": ["g1": doc, "g2": doc, "g3": doc]]), ["goals": ["g1": doc, "g2": doc]])
        XCTAssertEqual(files.readAll(), [:])
    }

    func testImport() throws {
        let good = Data(#"{"goals/g1":{"value":1},"settings/main":{"word":"Test"}}"#.utf8)
        XCTAssertEqual(try PlannerFiles.parseImport(good)["settings"]?["main"]?["word"]?.text, "Test")
        for bad in ["{}", "[]", "nonsense", #"{"goals/../x":{}}"#, #"{"goals":{}}"#, #"{"goals/g1":3}"#] {
            XCTAssertThrowsError(try PlannerFiles.parseImport(Data(bad.utf8)), bad)
        }
    }

    func testChanges() throws {
        let one = try json("{}"), two = try json(#"{"a":1}"#)
        XCTAssertEqual(PlannerFiles.changes(from: ["a": ["1": one], "b": ["1": one]], to: ["a": ["1": one], "b": ["1": two], "c": ["1": one]]), ["b", "c"])
        XCTAssertEqual(PlannerFiles.changes(from: ["a": ["1": one]], to: [:]), ["a"])
    }
}
