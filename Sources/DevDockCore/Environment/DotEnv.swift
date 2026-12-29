import Foundation

public enum DotEnv {
    public struct InvalidLine: Error, Equatable, Sendable {
        public let line: Int
    }

    public static func parse(_ contents: String) throws -> [String: String] {
        var variables: [String: String] = [:]
        let lines = contents.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        for (index, line) in lines.enumerated() {
            let text = line.trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty, !text.hasPrefix("#") else { continue }
            let parts = text.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            let key = parts[0].trimmingCharacters(in: .whitespaces)
            guard parts.count == 2, isValidKey(key), let value = parseValue(parts[1]) else {
                throw InvalidLine(line: index + 1)
            }
            variables[key] = value
        }
        return variables
    }

    public static func isValidKey(_ key: String) -> Bool {
        guard let first = key.utf8.first, isLetter(first) else { return false }
        return key.utf8.allSatisfy { isLetter($0) || (48...57).contains($0) }
    }

    private static func isLetter(_ byte: UInt8) -> Bool {
        byte == 95 || (65...90).contains(byte) || (97...122).contains(byte)
    }

    private static func parseValue(_ raw: Substring) -> String? {
        let text = raw.trimmingCharacters(in: .whitespaces)
        guard !text.utf8.contains(0) else { return nil }
        guard let first = text.first, first == "\"" || first == "'" else {
            let commentStart = text.indices.first {
                text[$0] == "#" && ($0 == text.startIndex || text[text.index(before: $0)].isWhitespace)
            }
            return text[..<(commentStart ?? text.endIndex)].trimmingCharacters(in: .whitespaces)
        }
        let body = text.dropFirst()
        var cursor = body.startIndex
        var value = ""
        while cursor < body.endIndex {
            let character = body[cursor]
            cursor = body.index(after: cursor)
            if character == first {
                let remainder = body[cursor...].trimmingCharacters(in: .whitespaces)
                return remainder.isEmpty || remainder.hasPrefix("#") ? value : nil
            }
            if first == "\"", character == "\\", cursor < body.endIndex,
               body[cursor] == "\"" || body[cursor] == "\\" {
                value.append(body[cursor])
                cursor = body.index(after: cursor)
            } else {
                value.append(character)
            }
        }
        return nil
    }
}
