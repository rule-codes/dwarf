import Product_Macro

extension DWARF.Line {
    @Memberwise
    @frozen public struct Row: Hashable {
        public let address: UInt64
        public let file: UInt64
        public let line: UInt64
        public let column: UInt64
        public let isSequenceEnd: Bool
    }
}
