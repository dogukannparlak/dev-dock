public struct ReleaseVersion: Comparable, Sendable, CustomStringConvertible {
    private let parts: [Int]

    public init?(_ text: String) {
        let value = text.hasPrefix("v") ? text.dropFirst() : text[...]
        let components = value.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = components.compactMap { component -> Int? in
            guard component.utf8.allSatisfy({ (48...57).contains($0) }),
                  component == "0" || component.first != "0" else { return nil }
            return Int(component)
        }
        guard numbers.count == 3, components.count == 3 else { return nil }
        parts = numbers
    }

    public var description: String { parts.map(String.init).joined(separator: ".") }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.parts.lexicographicallyPrecedes(rhs.parts)
    }
}
