extension DWARF.Line {
    internal struct Machine {
        let header: Header
        var address: UInt64 = 0
        var file: UInt64 = 1
        var line: UInt64 = 1
        var column: UInt64 = 0
        var rows: [Row] = []

        init(_ header: Header) {
            self.header = header
        }
    }
}

extension DWARF.Line.Machine {
    mutating func append(isSequenceEnd: Bool = false) {
        rows.append(
            DWARF.Line.Row(
                address: address,
                file: file,
                line: line,
                column: column,
                isSequenceEnd: isSequenceEnd
            )
        )
    }

    mutating func reset() {
        address = 0
        file = 1
        line = 1
        column = 0
    }

    mutating func advance(operations: UInt64) {
        address &+= operations &* UInt64(header.minimumInstructionLength)
    }

    mutating func run(
        _ reader: inout DWARF.Reader,
        files: inout [DWARF.Line.File]
    ) throws(DWARF.Error) {
        while !reader.isEmpty {
            let opcode = try reader.byte()
            if opcode >= header.opcodeBase {
                let adjusted = UInt32(opcode - header.opcodeBase)
                advance(operations: UInt64(adjusted / header.lineRange.count))
                line &+= UInt64(bitPattern: Int64(header.lineBase) + Int64(adjusted % header.lineRange.count))
                append()
            } else if opcode == 0 {
                try extended(&reader, files: &files)
            } else {
                try standard(opcode, &reader)
            }
        }
    }

    private mutating func standard(_ opcode: UInt8, _ reader: inout DWARF.Reader) throws(DWARF.Error) {
        switch opcode {
        case 1:
            append()

        case 2:
            advance(operations: try reader.unsigned())

        case 3:
            line &+= UInt64(bitPattern: try reader.signed())

        case 4:
            file = try reader.unsigned()

        case 5:
            column = try reader.unsigned()

        case 8:
            advance(operations: UInt64(UInt32(255 - header.opcodeBase) / header.lineRange.count))

        case 9:
            address &+= try reader.integer(width: 2)

        case 6, 7, 10, 11:
            break

        default:
            for count in header.operands.prefix(Int(opcode)).suffix(1) {
                for _ in 0..<count { _ = try reader.unsigned() }
            }
        }
    }

    private mutating func extended(
        _ reader: inout DWARF.Reader,
        files: inout [DWARF.Line.File]
    ) throws(DWARF.Error) {
        let length = try reader.unsigned()
        guard length > 0 else { return }
        switch try reader.byte() {
        case 1:
            append(isSequenceEnd: true)
            reset()
            try reader.skip(length - 1)

        case 2:
            address = try reader.integer(width: length - 1)

        case 3:
            var entry = reader
            let name = try entry.string()
            files.append(DWARF.Line.File(name: name, directory: try entry.unsigned()))
            try reader.skip(length - 1)

        default:
            try reader.skip(length - 1)
        }
    }
}
