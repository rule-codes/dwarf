extension DWARF {
    internal struct Reader {
        private(set) var rest: ArraySlice<UInt8>

        init(_ bytes: ArraySlice<UInt8>) {
            self.rest = bytes
        }
    }
}

extension DWARF.Reader {
    var isEmpty: Bool { rest.isEmpty }

    @inline(__always)
    mutating func take(_ count: UInt64) throws(DWARF.Error) -> ArraySlice<UInt8> {
        guard count <= UInt64(rest.count) else { throw .truncated }
        defer { rest = rest.dropFirst(Int(count)) }
        return rest.prefix(Int(count))
    }

    @inline(__always)
    mutating func skip(_ count: UInt64) throws(DWARF.Error) {
        guard count <= UInt64(rest.count) else { throw .truncated }
        rest = rest.dropFirst(Int(count))
    }

    @inline(__always)
    mutating func byte() throws(DWARF.Error) -> UInt8 {
        guard let byte = rest.popFirst() else { throw .truncated }
        return byte
    }

    mutating func integer(width: UInt64) throws(DWARF.Error) -> UInt64 {
        var value: UInt64 = 0
        var left = width
        for shift in stride(from: 0, to: 64, by: 8) {
            guard left > 0 else { return value }
            value |= UInt64(try byte()) << shift
            left -= 1
        }
        try skip(left)
        return value
    }

    mutating func integer<Value: FixedWidthInteger & UnsignedInteger>(_: Value.Type) throws(DWARF.Error) -> Value {
        Value(truncatingIfNeeded: try integer(width: UInt64(MemoryLayout<Value>.size)))
    }

    mutating func unsigned() throws(DWARF.Error) -> UInt64 {
        var value: UInt64 = 0
        var shift: UInt64 = 0
        while true {
            let byte = try byte()
            if shift < 64 {
                value |= UInt64(byte & 0x7F) << shift
                shift += 7
            }
            if byte & 0x80 == 0 { return value }
        }
    }

    mutating func signed() throws(DWARF.Error) -> Int64 {
        var value: UInt64 = 0
        var shift: UInt64 = 0
        while true {
            let byte = try byte()
            if shift < 64 {
                value |= UInt64(byte & 0x7F) << shift
                shift += 7
            }
            if byte & 0x80 == 0 {
                if shift < 64, byte & 0x40 != 0 { value |= ~0 << shift }
                return Int64(bitPattern: value)
            }
        }
    }

    @inline(__always)
    mutating func string() throws(DWARF.Error) -> String {
        let text = rest.prefix { $0 != 0 }
        guard text.count < rest.count else { throw .truncated }
        rest = rest.dropFirst(text.count + 1)
        return String(decoding: text, as: UTF8.self)
    }

    mutating func count() throws(DWARF.Error) -> Int {
        guard let count = Int(exactly: try unsigned()), count <= rest.count else { throw .truncated }
        return count
    }

    static func string(in table: [UInt8], at offset: UInt64) throws(DWARF.Error) -> String {
        var reader = DWARF.Reader(table.dropFirst(Int(min(offset, UInt64(table.count)))))
        return try reader.string()
    }
}
