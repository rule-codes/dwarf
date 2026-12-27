extension DWARF.Line.Header {
    internal struct Range {
        private let last: UInt8

        init(_ count: UInt8) throws(DWARF.Error) {
            guard count > 0 else { throw .range }
            self.last = count - 1
        }
    }
}

extension DWARF.Line.Header.Range {
    var count: UInt32 { UInt32(last) + 1 }
}
