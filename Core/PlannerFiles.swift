import Foundation

/// How the planner is laid out on disk: one small JSON file for each item,
/// `<folder>/<collection>/<id>.json`, for example `goals/g1.json`.
/// Separate files mean that two devices only clash when they change the same item.
struct PlannerFiles: Sendable {
    let root: URL

    struct BadName: Error {}
    struct BadImport: Error {}

    /// Names come from the page and from imported files, so nothing that could leave the folder is let through.
    static func isSafe(_ name: String) -> Bool {
        !name.isEmpty && name.count <= 120 && name.unicodeScalars.allSatisfy {
            ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) || $0 == "-" || $0 == "_"
        }
    }

    func url(_ collection: String, _ id: String) throws -> URL {
        guard Self.isSafe(collection), Self.isSafe(id) else { throw BadName() }
        return root.appendingPathComponent(collection).appendingPathComponent(id + ".json")
    }

    static func read(_ url: URL) throws -> JSON {
        try JSONDecoder().decode(JSON.self, from: Data(contentsOf: url))
    }

    static func write(_ doc: JSON, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(doc).write(to: url, options: .atomic)
    }

    /// Reads every item. A file that is there but cannot be read yet (iCloud is still
    /// fetching it) keeps the value from `known`, so nothing vanishes from the page.
    func readAll(known: PlannerDocs = [:]) -> PlannerDocs {
        var docs: PlannerDocs = [:]
        let files = FileManager.default
        for folder in (try? files.contentsOfDirectory(atPath: root.path)) ?? [] where Self.isSafe(folder) {
            let place = root.appendingPathComponent(folder)
            for name in (try? files.contentsOfDirectory(atPath: place.path)) ?? [] {
                guard let id = Self.id(fromFile: name) else { continue }
                if let doc = (try? Self.read(place.appendingPathComponent(id + ".json"))) ?? known[folder]?[id] {
                    docs[folder, default: [:]][id] = doc
                }
            }
        }
        return docs
    }

    /// `g1.json`, or `.g1.json.icloud` for a file that iCloud has not downloaded yet.
    static func id(fromFile name: String) -> String? {
        var name = name
        if name.hasPrefix("."), name.hasSuffix(".icloud") { name = String(name.dropFirst().dropLast(7)) }
        guard name.hasSuffix(".json") else { return nil }
        let id = String(name.dropLast(5))
        return isSafe(id) ? id : nil
    }

    /// The export from the Claude planner: `{"goals/g1": {...}, "settings/main": {...}}`.
    static func parseImport(_ data: Data) throws -> PlannerDocs {
        var docs: PlannerDocs = [:]
        for (path, doc) in try JSONDecoder().decode([String: JSON].self, from: data) {
            let parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 2, parts.allSatisfy(isSafe), case .object = doc else { throw BadImport() }
            docs[parts[0], default: [:]][parts[1]] = doc
        }
        guard !docs.isEmpty else { throw BadImport() }
        return docs
    }

    /// The names of the collections that differ, so the page only redraws what changed.
    static func changes(from old: PlannerDocs, to new: PlannerDocs) -> Set<String> {
        Set(old.keys).union(new.keys).filter { (old[$0] ?? [:]) != (new[$0] ?? [:]) }
    }
}
