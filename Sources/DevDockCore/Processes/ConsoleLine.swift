import Foundation

public struct ConsoleLine: Sendable {
    public struct Span: Sendable {
        public let text: String
        public let color: Int?
    }

    public let time: Date?
    public let spans: [Span]

    public var text: String { spans.map(\.text).joined() }

    public static func filtered(
        _ output: String, times: [Date], search: String, severity: String
    ) -> [Self] {
        var color: Int?
        let lines = output.replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
        var result: [Self] = []
        for (index, line) in lines.enumerated() {
            let spans = parse(String(line), color: &color)
            if spans.isEmpty && index == lines.count - 1 { continue }
            let entry = Self(time: index < times.count ? times[index] : nil, spans: spans)
            guard search.isEmpty || entry.text.range(of: search, options: .caseInsensitive) != nil,
                  severity.isEmpty || entry.text.range(of: severity, options: .caseInsensitive) != nil else { continue }
            result.append(entry)
        }
        return result
    }

    private static func parse(_ line: String, color: inout Int?) -> [Span] {
        var spans: [Span] = []
        var start = line.startIndex
        for match in line.matches(of: /\u{1B}\[([0-9;?]*)([a-zA-Z])/) {
            if start < match.range.lowerBound {
                spans.append(Span(text: String(line[start..<match.range.lowerBound]), color: color))
            }
            start = match.range.upperBound
            guard match.2 == "m" else { continue }
            let codes = match.1.split(separator: ";", omittingEmptySubsequences: false)
            for code in codes {
                switch Int(code) ?? 0 {
                case 0, 39: color = nil
                case 30...37: color = (Int(code) ?? 30) - 30
                case 90...97: color = (Int(code) ?? 90) - 90
                default: break
                }
            }
        }
        if start < line.endIndex {
            spans.append(Span(text: String(line[start...]), color: color))
        }
        return spans
    }

    public static func localURLs(in value: String) -> [(Range<String.Index>, URL)] {
        value.matches(of: /http:\/\/localhost:[0-9]{1,5}(?:[\/?#][^\s<>"']*)?(?=$|[\s,;)>\]])/)
            .compactMap { match in
                guard let url = URL(string: String(match.output)), url.host == "localhost",
                      let port = url.port, (1...65535).contains(port) else { return nil }
                return (match.range, url)
            }
    }
}
