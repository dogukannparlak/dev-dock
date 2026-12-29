import Foundation

struct RedactedLog {
    private let patterns: [UInt8: [[UInt8]]]
    private let mask = Array("••••••".utf8)
    private var pending: [UInt8] = []
    private var bytes: [UInt8] = []
    private(set) var lineTimes: [Date] = []
    private let limit = 64 * 1024

    init(values: Set<String>) {
        let encoded = values.filter { !$0.isEmpty }.map { Array($0.utf8) }
        self.patterns = Dictionary(grouping: encoded.sorted { $0.count > $1.count }) { $0[0] }
    }

    var text: String {
        var start = bytes.startIndex
        while start < bytes.endIndex && bytes[start] & 0xC0 == 0x80 { start += 1 }
        // Çocuk süreç geçersiz UTF-8 yazsa bile kalan çıktı görünür.
        // swiftlint:disable:next optional_data_string_conversion
        return String(decoding: bytes[start...], as: UTF8.self)
    }

    mutating func clear() {
        bytes.removeAll(keepingCapacity: true)
        lineTimes.removeAll(keepingCapacity: true)
    }

    mutating func append(_ chunk: [UInt8], finished: Bool = false, at time: Date = .now) {
        let previous = bytes.count
        let input = pending + chunk
        pending.removeAll()
        var index = 0
        while index < input.count {
            let tail = input[index...]
            if let candidates = patterns[input[index]] {
                if !finished && candidates.contains(where: { $0.count > tail.count && $0.starts(with: tail) }) {
                    pending = Array(tail)
                    break
                }
                if let match = candidates.first(where: { tail.starts(with: $0) }) {
                    bytes.append(contentsOf: mask)
                    index += match.count
                    continue
                }
            }
            bytes.append(input[index])
            index += 1
        }
        guard bytes.count > previous else { return }
        for offset in previous..<bytes.count where offset == 0 || bytes[offset - 1] == 10 {
            lineTimes.append(time)
        }
        if bytes.count > limit {
            let excess = bytes.count - limit
            lineTimes.removeFirst(bytes.prefix(excess).count(where: { $0 == 10 }))
            bytes.removeFirst(excess)
        }
    }
}
