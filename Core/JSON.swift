import Foundation

/// Any value the planner page can save. Kept as a plain value so it can move safely between tasks.
enum JSON: Codable, Sendable, Equatable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSON])
    case object([String: JSON])

    init(from decoder: Decoder) throws {
        let box = try decoder.singleValueContainer()
        if box.decodeNil() { self = .null }
        else if let value = try? box.decode(Bool.self) { self = .bool(value) }
        else if let value = try? box.decode(Double.self) { self = .number(value) }
        else if let value = try? box.decode(String.self) { self = .string(value) }
        else if let value = try? box.decode([JSON].self) { self = .array(value) }
        else { self = .object(try box.decode([String: JSON].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var box = encoder.singleValueContainer()
        switch self {
        case .null: try box.encodeNil()
        case .bool(let value): try box.encode(value)
        case .number(let value): try box.encode(value)
        case .string(let value): try box.encode(value)
        case .array(let value): try box.encode(value)
        case .object(let value): try box.encode(value)
        }
    }

    subscript(key: String) -> JSON? {
        if case .object(let fields) = self { return fields[key] }
        return nil
    }

    var text: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    /// Lays `patch` over this value. Fields that the patch does not name are kept.
    func merged(with patch: JSON) -> JSON {
        guard case .object(var fields) = self, case .object(let changes) = patch else { return patch }
        for (key, value) in changes {
            fields[key] = fields[key]?.merged(with: value) ?? value
        }
        return .object(fields)
    }
}

/// Everything saved: collection name, then item id, then the item.
typealias PlannerDocs = [String: [String: JSON]]
