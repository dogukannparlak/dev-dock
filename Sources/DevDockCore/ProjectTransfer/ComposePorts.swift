import Foundation

/// Compose ports listelerinde açıkça yazılmış TCP ana makine portlarını okur.
enum ComposePorts {
    static func parse(_ text: String) -> [Int] {
        var level: Int?
        var entries: [String] = []
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.prefix { $0 != "#" }.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            let indent = raw.prefix(while: \.isWhitespace).count
            if line.hasPrefix("ports:") {
                level = indent
                let value = line.dropFirst(6).trimmingCharacters(in: .whitespaces)
                if value.hasPrefix("["), value.hasSuffix("]") {
                    entries += value.dropFirst().dropLast().split(separator: ",").map(String.init)
                }
            } else if let depth = level {
                if indent < depth || (indent == depth && !line.hasPrefix("-")) {
                    level = nil
                } else if line.hasPrefix("-") {
                    entries.append(String(line.dropFirst()))
                } else if !entries.isEmpty {
                    entries[entries.count - 1] += " " + line
                }
            }
        }
        var seen = Set<Int>()
        return entries.compactMap { entry -> Int? in
            let item = entry.trimmingCharacters(in: CharacterSet(charactersIn: " \t\"'"))
            guard !item.contains(/protocol:\s*["']?(udp|sctp)/) else { return nil }
            let short = item.firstMatch(of: /(?:^|:)([0-9]{1,5}):[0-9]{1,5}(?:\/tcp)?$/)
            let long = item.firstMatch(of: /\bpublished:\s*["']?([0-9]{1,5})(?=["'\s,}]|$)/)
            guard let number = short?.1 ?? long?.1, let port = Int(number),
                  (1...65535).contains(port), seen.insert(port).inserted else { return nil }
            return port
        }
    }
}
