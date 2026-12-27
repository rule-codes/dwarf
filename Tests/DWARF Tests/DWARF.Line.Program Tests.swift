import DWARF
import DWARF_Test_Support
import Testing

enum `DWARF.Line.Program Tests` {}

extension `DWARF.Line.Program Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }
}

extension `DWARF.Line.Program Tests` {
    static func le(_ value: UInt64, _ width: Int) -> [UInt8] {
        (0..<width).map { UInt8(truncatingIfNeeded: value >> (8 * $0)) }
    }

    static func cstring(_ text: String) -> [UInt8] { Array(text.utf8) + [0] }
    static func unit(version: UInt16, prefix: [UInt8] = [], header: [UInt8], program: [UInt8]) -> [UInt8] {
        let body = le(UInt64(version), 2) + prefix + le(UInt64(header.count), 4) + header + program
        return le(UInt64(body.count), 4) + body
    }
    static func fields(minimum: UInt8, version: UInt16) -> [UInt8] {
        [minimum] + (version >= 4 ? [1] : []) + [1, 0xFB, 14, 13, 0, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 1]
    }
    static var four: [UInt8] {
        let tables = cstring("src") + [0] + cstring("a.swift") + [1, 0, 0] + [0]
        let program: [UInt8] =
            [0, 9, 2] + le(0x1000, 8)
            + [19]
            + [3, 3, 32]
            + [5, 7, 1]
            + [2, 2]
            + [0, 1, 1]
        return unit(version: 4, header: fields(minimum: 4, version: 4) + tables, program: program)
    }
    static let lineStrings: [UInt8] = cstring("/src") + cstring("lib")
    static func five(directories: [UInt8], files: [UInt8]) -> [UInt8] {
        let program: [UInt8] = [0, 9, 2] + le(0x20, 8) + [1] + [0, 1, 1]
        return unit(version: 5, prefix: [8, 0], header: fields(minimum: 1, version: 5) + directories + files, program: program)
    }

    static var five: [UInt8] {
        let directories: [UInt8] = [1, 1, 0x1F, 2] + le(0, 4) + le(5, 4)
        let files: [UInt8] = [3, 1, 0x08, 2, 0x0B, 5, 0x1E, 1] + cstring("b.swift") + [1] + [UInt8](repeating: 0, count: 16)
        let program: [UInt8] = [4, 0] + [0, 9, 2] + le(0x20, 8) + [1] + [2, 4] + [0, 1, 1]
        return unit(version: 5, prefix: [8, 0], header: fields(minimum: 1, version: 5) + directories + files, program: program)
    }
}

extension `DWARF.Line.Program Tests`.Test.Unit {
    @Test
    func `a version 4 program gives its tables and rows`() throws {
        let programs = try DWARF.Line.Program.all(in: `DWARF.Line.Program Tests`.four)
        let program = try #require(programs.first)
        #expect(programs.count == 1)
        #expect(program.version == 4)
        #expect(program.directories == ["", "src"])
        #expect(program.files == [.init(name: "", directory: 0), .init(name: "a.swift", directory: 1)])
        #expect(program.rows.map(\.address) == [0x1000, 0x1004, 0x1004, 0x100C])
        #expect(program.rows.map(\.line) == [2, 5, 5, 5])
        #expect(program.rows.map(\.column) == [0, 0, 7, 7])
        #expect(program.rows.map(\.file) == [1, 1, 1, 1])
        #expect(program.rows.map(\.isSequenceEnd) == [false, false, false, true])
    }

    @Test
    func `a version 5 program reads its tables through their forms`() throws {
        let programs = try DWARF.Line.Program.all(
            in: `DWARF.Line.Program Tests`.five,
            lineStrings: `DWARF.Line.Program Tests`.lineStrings
        )
        let program = try #require(programs.first)
        #expect(program.version == 5)
        #expect(program.directories == ["/src", "lib"])
        #expect(program.files == [.init(name: "b.swift", directory: 1)])
        #expect(program.rows.map(\.address) == [0x20, 0x24])
        #expect(program.rows.map(\.file) == [0, 0])
        #expect(program.rows.map(\.line) == [1, 1])
    }

    @Test
    func `the programs of a section are read one after another`() throws {
        let section = `DWARF.Line.Program Tests`.four + `DWARF.Line.Program Tests`.five
        let programs = try DWARF.Line.Program.all(in: section, lineStrings: `DWARF.Line.Program Tests`.lineStrings)
        #expect(programs.map(\.version) == [4, 5])
    }
}

extension `DWARF.Line.Program Tests`.Test.Unit {
    @Test
    func `a version 5 header may hold empty tables`() throws {
        let programs = try DWARF.Line.Program.all(in: `DWARF.Line.Program Tests`.five(directories: [0, 0], files: [0, 0]))
        let program = try #require(programs.first)
        #expect(program.directories.isEmpty)
        #expect(program.files.isEmpty)
        #expect(program.rows.map(\.address) == [0x20, 0x20])
    }
}

extension `DWARF.Line.Program Tests`.Test.Unit {
    static var sections: [(section: [UInt8], lineStrings: [UInt8])] {
        let four = `DWARF.Line.Program Tests`.four
        let five = `DWARF.Line.Program Tests`.five
        let strings = `DWARF.Line.Program Tests`.lineStrings
        var version = four
        version[4] = 6
        var reserved = four
        reserved.replaceSubrange(0..<4, with: [0xF0, 0xFF, 0xFF, 0xFF])
        return [(four, []), (five, strings), (four + five, strings), (version, []), (reserved, []), (five, [0]), ([], [])]
    }

    @Test
    func `every version read is 2 to 5, and every refusal names why`() {
        for (section, lineStrings) in Self.sections {
            let holds = DWARF.Line.Program.Laws.versions(of: section, lineStrings: lineStrings)
            #expect(holds)
        }
    }

    @Test
    func `before version 5 entry 0 of directories and files is empty`() {
        for (section, lineStrings) in Self.sections {
            let holds = DWARF.Line.Program.Laws.legacy(of: section, lineStrings: lineStrings)
            #expect(holds)
        }
    }

    @Test
    func `no section gives more rows and files than it has bytes`() {
        for (section, lineStrings) in Self.sections {
            let holds = DWARF.Line.Program.Laws.bounded(section, lineStrings: lineStrings)
            #expect(holds)
        }
    }

    @Test
    func `every prefix of a unit is refused as truncated`() {
        let four = DWARF.Line.Program.Laws.truncation(of: `DWARF.Line.Program Tests`.four)
        let five = DWARF.Line.Program.Laws.truncation(
            of: `DWARF.Line.Program Tests`.five,
            lineStrings: `DWARF.Line.Program Tests`.lineStrings
        )
        #expect(four)
        #expect(five)
    }

    @Test
    func `a section reads as its units one after another`() {
        let holds = DWARF.Line.Program.Laws.concatenation(
            `DWARF.Line.Program Tests`.four,
            `DWARF.Line.Program Tests`.five,
            lineStrings: `DWARF.Line.Program Tests`.lineStrings
        )
        #expect(holds)
    }

    @Test(arguments: [UInt8(1), 4], [Int8(-5), -1, 0, 3])
    func `a special opcode advances address and line as section 6.2.5.1 says`(minimum: UInt8, lineBase: Int8) {
        for lineRange in [UInt8(1), 4, 14] {
            for opcodeBase in [UInt8(1), 10, 13] {
                let holds = (opcodeBase...255).allSatisfy { opcode in
                    DWARF.Line.Program.Laws.special(
                        opcode: opcode,
                        minimum: minimum,
                        lineBase: lineBase,
                        lineRange: lineRange,
                        opcodeBase: opcodeBase
                    )
                }
                #expect(holds)
            }
        }
    }

    @Test(arguments: [UInt8(13), 20, 254], [[], [0], [1, 300], [UInt64.max, 0, 127]] as [[UInt64]])
    func `an unknown standard opcode is skipped by its operand count`(opcode: UInt8, operands: [UInt64]) {
        let holds = DWARF.Line.Program.Laws.skipped(opcode: opcode, operands: operands)
        #expect(holds)
    }

    @Test(arguments: [UInt64(0), 0x1000, .max], [Int32(0), 1, -1, 63, 64, -65, .max, .min])
    func `an end of sequence appends its row and resets the registers`(address: UInt64, advance: Int32) {
        let holds = DWARF.Line.Program.Laws.sequence(address: address, advance: advance)
        #expect(holds)
    }
}

extension `DWARF.Line.Program Tests`.Test.`Edge Case` {
    @Test
    func `entries without an entry format are refused`() {
        #expect(throws: DWARF.Error.truncated) {
            try DWARF.Line.Program.all(in: `DWARF.Line.Program Tests`.five(directories: [0, 1], files: [0, 0]))
        }
    }
}

extension `DWARF.Line.Program Tests`.Test.`Edge Case` {
    @Test
    func `a program cut short is refused`() {
        #expect(throws: DWARF.Error.truncated) {
            try DWARF.Line.Program.all(in: Array(`DWARF.Line.Program Tests`.four.dropLast()))
        }
    }

    @Test
    func `an unknown version is refused`() {
        var bytes = `DWARF.Line.Program Tests`.four
        bytes[4] = 6
        #expect(throws: DWARF.Error.version(6)) { try DWARF.Line.Program.all(in: bytes) }
    }

    @Test
    func `a line range of zero is refused`() {
        var bytes = `DWARF.Line.Program Tests`.four
        bytes[14] = 0
        #expect(throws: DWARF.Error.range) { try DWARF.Line.Program.all(in: bytes) }
    }

    @Test
    func `a string offset past the string section is refused`() {
        #expect(throws: DWARF.Error.truncated) {
            try DWARF.Line.Program.all(in: `DWARF.Line.Program Tests`.five, lineStrings: [0])
        }
    }

    @Test
    func `a file count past the header is refused, not allocated`() {
        var bytes = `DWARF.Line.Program Tests`.five
        let count = 4 + 2 + 2 + 4 + 18 + 4 + 8 + 7
        bytes.replaceSubrange(count..<(count + 1), with: [0xFF, 0xFF, 0xFF, 0xFF, 0x0F])
        bytes.replaceSubrange(0..<4, with: `DWARF.Line.Program Tests`.le(UInt64(bytes.count - 4), 4))
        #expect(throws: DWARF.Error.truncated) {
            try DWARF.Line.Program.all(in: bytes, lineStrings: `DWARF.Line.Program Tests`.lineStrings)
        }
    }
}

extension `DWARF.Line.Program Tests`.Test.`Edge Case` {
    @Test
    func `a section whose length is more than is left is refused`() {
        let section = [UInt8](repeating: 0xFF, count: 12)
        #expect(throws: DWARF.Error.truncated) {
            try DWARF.Line.Program.all(in: section)
        }
    }
}

extension `DWARF.Line.Program Tests`.Test.Unit {
    @Test(
        arguments: [
            (0, "main.swift"), (1, "src/a.swift"), (2, "/lib/b.swift"), (3, "c.swift"), (4, nil), (.max, nil),
        ] as [(UInt64, DWARF.Line.Path?)]
    )
    func `the path of a row is its file below its directory`(file: UInt64, path: DWARF.Line.Path?) {
        let program = DWARF.Line.Program(
            version: 4,
            directories: ["", "src"],
            files: [
                .init(name: "main.swift", directory: 0), .init(name: "a.swift", directory: 1),
                .init(name: "/lib/b.swift", directory: 1), .init(name: "c.swift", directory: 2),
            ],
            rows: []
        )
        let row = DWARF.Line.Row(address: 0, file: file, line: 1, column: 0, isSequenceEnd: false)
        #expect(program.path(of: row) == path)
    }
}

extension `DWARF.Line.Program Tests` {
    static func file(format: [UInt8], entry: [UInt8], strings: [UInt8] = []) throws -> DWARF.Line.File? {
        let section = five(directories: [0, 0], files: format + [1] + entry)
        return try DWARF.Line.Program.all(in: section, lineStrings: lineStrings, strings: strings).first?.files.first
    }
}

extension `DWARF.Line.Program Tests` {
    static func section(_ program: [UInt8], tables: [UInt8] = [0, 0]) -> [UInt8] {
        unit(version: 4, header: fields(minimum: 4, version: 4) + tables, program: program)
    }
}

extension `DWARF.Line.Program Tests`.Test.Unit {
    @Test(
        arguments: [
            (0x0B, [0xFE], 0xFE),
            (0x05, [0x01, 0x02], 0x0201),
            (0x06, [0x01, 0x02, 0x03, 0x04], 0x0403_0201),
            (0x07, [0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08], 0x0807_0605_0403_0201),
            (0x0F, [0xE5, 0x8E, 0x26], 624_485),
            (0x0F, [UInt8](repeating: 0xFF, count: 9) + [0x01], .max),
            (0x0F, [0x81] + [UInt8](repeating: 0x80, count: 10) + [0x00], 1),
            (0x0D, [0x02], 2),
            (0x0D, [0x7E], UInt64(bitPattern: -2)),
            (0x0D, [0xC0, 0xBB, 0x78], UInt64(bitPattern: -123_456)),
            (0x0D, [UInt8](repeating: 0x80, count: 9) + [0x7F], UInt64(bitPattern: .min)),
            (0x0D, [UInt8](repeating: 0xFF, count: 11) + [0x7F], UInt64(bitPattern: -1)),
        ] as [(UInt8, [UInt8], UInt64)]
    )
    func `a number is read by its form`(form: UInt8, bytes: [UInt8], number: UInt64) throws {
        let name = `DWARF.Line.Program Tests`.cstring("a.swift")
        let file = try `DWARF.Line.Program Tests`.file(format: [2, 2, form, 1, 0x08], entry: bytes + name)
        #expect(file == .init(name: "a.swift", directory: number))
    }

    @Test(
        arguments: [
            (0x1E, [UInt8](repeating: 7, count: 16)),
            (0x0A, [3, 7, 7, 7]),
            (0x03, [3, 0, 7, 7, 7]),
            (0x04, [3, 0, 0, 0, 7, 7, 7]),
            (0x09, [0x83, 0x00, 7, 7, 7]),
            (0x09, [0]),
        ] as [(UInt8, [UInt8])]
    )
    func `a field without a use here is passed over at its full length`(form: UInt8, bytes: [UInt8]) throws {
        let name = `DWARF.Line.Program Tests`.cstring("a.swift")
        let file = try `DWARF.Line.Program Tests`.file(format: [2, 5, form, 1, 0x08], entry: bytes + name)
        #expect(file == .init(name: "a.swift", directory: 0))
    }

    @Test
    func `a name is read from the string section`() throws {
        let strings = `DWARF.Line.Program Tests`.cstring("one") + `DWARF.Line.Program Tests`.cstring("two.swift")
        let file = try `DWARF.Line.Program Tests`.file(format: [1, 1, 0x0E], entry: [4, 0, 0, 0], strings: strings)
        #expect(file == .init(name: "two.swift", directory: 0))
    }

    @Test
    func `a name without its closing zero is refused`() {
        #expect(throws: DWARF.Error.truncated) {
            try `DWARF.Line.Program Tests`.file(format: [1, 1, 0x0E], entry: [0, 0, 0, 0], strings: Array("open".utf8))
        }
    }

    @Test
    func `an unknown form is refused by its number`() {
        #expect(throws: DWARF.Error.form(0x99)) {
            try `DWARF.Line.Program Tests`.file(format: [1, 1, 0x99, 0x01], entry: [])
        }
    }

    @Test(arguments: [0x0A, 0x03, 0x04, 0x09] as [UInt8])
    func `a block longer than its unit is refused`(form: UInt8) {
        #expect(throws: DWARF.Error.truncated) {
            try `DWARF.Line.Program Tests`.file(format: [1, 5, form], entry: [0x7F, 0, 0, 0])
        }
    }
}

extension `DWARF.Line.Program Tests`.Test.Unit {
    @Test(
        arguments: [
            ([8], 17 * 4),
            ([9, 0x03, 0x01], 0x0103),
            ([6], 0), ([7], 0), ([10], 0), ([11], 0),
            ([12, 0x85, 0x01], 0),
            ([0, 0], 0),
            ([0, 3, 0x80, 1, 1], 0),
        ] as [([UInt8], UInt64)]
    )
    func `an opcode moves the address by its own rule and leaves the other registers`(opcode: [UInt8], address: UInt64) throws {
        let programs = try DWARF.Line.Program.all(in: `DWARF.Line.Program Tests`.section(opcode + [1]))
        #expect(programs.map(\.rows) == [[.init(address: address, file: 1, line: 1, column: 0, isSequenceEnd: false)]])
    }

    @Test
    func `a program adds a file to the table`() throws {
        let name = `DWARF.Line.Program Tests`.cstring("late.swift")
        let program: [UInt8] = [0, UInt8(name.count + 4), 3] + name + [2, 0, 0] + [1]
        let programs = try DWARF.Line.Program.all(in: `DWARF.Line.Program Tests`.section(program))
        #expect(programs.map(\.files) == [[.init(name: "", directory: 0), .init(name: "late.swift", directory: 2)]])
        #expect(programs.map(\.rows.count) == [1])
    }

    @Test
    func `an extended opcode longer than its unit is refused`() {
        #expect(throws: DWARF.Error.truncated) {
            try DWARF.Line.Program.all(in: `DWARF.Line.Program Tests`.section([0, 3, 0x80, 1]))
        }
    }
}

extension `DWARF.Line.Program Tests`.Test.Unit {
    @Test(arguments: [2, 3, 4] as [UInt16])
    func `versions 2 to 4 give the same tables and rows`(version: UInt16) throws {
        let tables = `DWARF.Line.Program Tests`.cstring("src") + [0] + `DWARF.Line.Program Tests`.cstring("a.swift") + [1, 0x80, 1, 9, 0]
        let header = `DWARF.Line.Program Tests`.fields(minimum: 1, version: version) + tables
        let programs = try DWARF.Line.Program.all(in: `DWARF.Line.Program Tests`.unit(version: version, header: header, program: [1]))
        let row = DWARF.Line.Row(address: 0, file: 1, line: 1, column: 0, isSequenceEnd: false)
        let files: [DWARF.Line.File] = [.init(name: "", directory: 0), .init(name: "a.swift", directory: 1)]
        #expect(programs == [.init(version: version, directories: ["", "src"], files: files, rows: [row])])
    }

    @Test
    func `a unit in the 64-bit format reads its lengths and offsets as 8 bytes`() throws {
        let files: [UInt8] = [2, 1, 0x1F, 2, 0x0B, 1] + `DWARF.Line.Program Tests`.le(5, 8) + [3]
        let header = `DWARF.Line.Program Tests`.fields(minimum: 1, version: 5) + [0, 0] + files
        let body = [5, 0, 8, 0] + `DWARF.Line.Program Tests`.le(UInt64(header.count), 8) + header + [1]
        let section = [0xFF, 0xFF, 0xFF, 0xFF] + `DWARF.Line.Program Tests`.le(UInt64(body.count), 8) + body
        let programs = try DWARF.Line.Program.all(
            in: section + `DWARF.Line.Program Tests`.four,
            lineStrings: `DWARF.Line.Program Tests`.lineStrings
        )
        #expect(programs.map(\.version) == [5, 4])
        #expect(programs.first?.files == [.init(name: "lib", directory: 3)])
        #expect(programs.first?.rows.count == 1)
    }

    @Test
    func `a unit may hold no program`() throws {
        let programs = try DWARF.Line.Program.all(in: `DWARF.Line.Program Tests`.section([]))
        #expect(programs.map(\.rows) == [[]])
    }

    @Test
    func `a length that no memory can hold is refused`() {
        #expect(throws: DWARF.Error.truncated) {
            try DWARF.Line.Program.all(in: [UInt8](repeating: 0xFF, count: 12))
        }
    }

    @Test
    func `a header longer than its unit is refused`() {
        var section = `DWARF.Line.Program Tests`.section([])
        section[6] += 1
        #expect(throws: DWARF.Error.truncated) { try DWARF.Line.Program.all(in: section) }
    }

    @Test
    func `a header that ends inside its operand counts is refused`() {
        let header = Array(`DWARF.Line.Program Tests`.fields(minimum: 1, version: 4).dropLast())
        let section = `DWARF.Line.Program Tests`.unit(version: 4, header: header, program: [])
        #expect(throws: DWARF.Error.truncated) { try DWARF.Line.Program.all(in: section) }
    }

    @Test
    func `a file table that ends inside an entry is refused`() {
        let section = `DWARF.Line.Program Tests`.section([], tables: [0] + `DWARF.Line.Program Tests`.cstring("a.swift") + [1])
        #expect(throws: DWARF.Error.truncated) { try DWARF.Line.Program.all(in: section) }
    }
}

extension `DWARF.Line.Program Tests`.Test.`Edge Case` {
    @Test
    func `bytes after the operand of an extended opcode are passed over`() throws {
        let end: [UInt8] = [0, 3, 1, 19, 19]
        let address: [UInt8] = [0, 11, 2] + `DWARF.Line.Program Tests`.le(0x1000, 8) + [19, 19]
        let programs = try DWARF.Line.Program.all(in: `DWARF.Line.Program Tests`.section(end + address + [1]))
        #expect(
            programs.map(\.rows) == [
                [
                    .init(address: 0, file: 1, line: 1, column: 0, isSequenceEnd: true),
                    .init(address: 0x1000, file: 1, line: 1, column: 0, isSequenceEnd: false),
                ]
            ]
        )
    }

    @Test(arguments: [0xFFFF_FFF0, 0xFFFF_FFFE] as [UInt32])
    func `a reserved length is refused by its value`(length: UInt32) {
        #expect(throws: DWARF.Error.length(length)) {
            try DWARF.Line.Program.all(in: `DWARF.Line.Program Tests`.le(UInt64(length), 4))
        }
    }

    @Test
    func `a table may hold as many entries as bytes are left`() throws {
        let header = `DWARF.Line.Program Tests`.fields(minimum: 1, version: 5) + [0, 0] + [1, 1, 0x08, 2, 0, 0]
        let section = `DWARF.Line.Program Tests`.unit(version: 5, prefix: [8, 0], header: header, program: [])
        let programs = try DWARF.Line.Program.all(in: section)
        #expect(programs.map(\.files) == [[.init(name: "", directory: 0), .init(name: "", directory: 0)]])
    }
}
