extension DWARF.Line {
    internal struct Header {
        let minimumInstructionLength: UInt8
        let lineBase: Int8
        let lineRange: Range
        let opcodeBase: UInt8
        let operands: [UInt8]
    }
}
