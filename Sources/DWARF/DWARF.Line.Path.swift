extension DWARF.Line {
    @frozen public struct Path: Sendable, Hashable {
        public let text: String

        public init(_ text: String) {
            self.text = text
        }
    }
}

extension DWARF.Line.Path: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) {
        self.init(value)
    }
}

extension DWARF.Line.Path: CustomStringConvertible {
    public var description: String { text }
}
