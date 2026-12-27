extension DWARF.Line {
    @frozen public struct Program: Hashable {
        public let version: UInt16
        public let directories: [String]
        public let files: [File]
        public let rows: [Row]

        public init(version: UInt16, directories: [String], files: [File], rows: [Row]) {
            self.version = version
            self.directories = directories
            self.files = files
            self.rows = rows
        }
    }
}

extension DWARF.Line.Program {
    public func path(of row: DWARF.Line.Row) -> DWARF.Line.Path? {
        guard row.file < UInt64(files.count) else { return nil }
        let file = files[Int(row.file)]
        guard !file.name.hasPrefix("/"), file.directory < UInt64(directories.count) else { return DWARF.Line.Path(file.name) }
        let directory = directories[Int(file.directory)]
        return DWARF.Line.Path(directory.isEmpty ? file.name : directory + "/" + file.name)
    }
}

extension DWARF.Line.Program {
    public static func all(
        in section: [UInt8],
        lineStrings: [UInt8] = [],
        strings: [UInt8] = []
    ) throws(DWARF.Error) -> [Self] {
        var reader = DWARF.Reader(section[...])
        var programs: [Self] = []
        programs.reserveCapacity(units(in: reader))
        while !reader.isEmpty {
            programs.append(try read(&reader, lineStrings: lineStrings, strings: strings))
        }
        return programs
    }

    private static func read(
        _ outer: inout DWARF.Reader,
        lineStrings: [UInt8],
        strings: [UInt8]
    ) throws(DWARF.Error) -> Self {
        let first = try outer.integer(UInt32.self)
        let isWide = first == .max
        guard isWide || first < 0xFFFF_FFF0 else { throw .length(first) }
        let length = isWide ? try outer.integer(UInt64.self) : UInt64(first)
        let offsetSize: UInt64 = isWide ? 8 : 4
        var program = DWARF.Reader(try outer.take(length))

        let version = try program.integer(UInt16.self)
        guard (2...5).contains(version) else { throw .version(version) }
        if version >= 5 { try program.skip(2) }
        let headerLength = try program.integer(width: offsetSize)
        var reader = program
        try program.skip(headerLength)
        let minimumInstructionLength = try reader.byte()
        if version >= 4 { _ = try reader.byte() }
        _ = try reader.byte()
        let lineBase = Int8(bitPattern: try reader.byte())
        let lineRange = try DWARF.Line.Header.Range(try reader.byte())
        let opcodeBase = try reader.byte()
        let header = DWARF.Line.Header(
            minimumInstructionLength: minimumInstructionLength,
            lineBase: lineBase,
            lineRange: lineRange,
            opcodeBase: opcodeBase,
            operands: Array(try reader.take(UInt64(max(1, opcodeBase) - 1)))
        )

        let directories: [String]
        var files: [DWARF.Line.File]
        if version >= 5 {
            let table = DWARF.Line.Table(offsetSize: offsetSize, lineStrings: lineStrings, strings: strings)
            directories = try table.entries(&reader).map(\.name)
            files = try table.entries(&reader)
        } else {
            directories = [""] + (try legacyDirectories(&reader))
            files = [DWARF.Line.File(name: "", directory: 0)] + (try legacyFiles(&reader))
        }

        var machine = DWARF.Line.Machine(header)
        try machine.run(&program, files: &files)
        return Self(version: version, directories: directories, files: files, rows: machine.rows)
    }

    private static func units(in reader: DWARF.Reader) -> Int {
        var reader = reader
        var count = 0
        do throws(DWARF.Error) {
            while !reader.isEmpty {
                let first = try reader.integer(UInt32.self)
                try reader.skip(first == .max ? try reader.integer(UInt64.self) : UInt64(first))
                count += 1
            }
        } catch {}
        return count
    }

    private static func legacyDirectories(_ reader: inout DWARF.Reader) throws(DWARF.Error) -> [String] {
        var directories: [String] = []
        directories.reserveCapacity(legacyEntries(in: reader, operands: 0))
        while true {
            let directory = try reader.string()
            if directory.isEmpty { return directories }
            directories.append(directory)
        }
    }

    private static func legacyFiles(_ reader: inout DWARF.Reader) throws(DWARF.Error) -> [DWARF.Line.File] {
        var files: [DWARF.Line.File] = []
        files.reserveCapacity(legacyEntries(in: reader, operands: 3))
        while true {
            let name = try reader.string()
            if name.isEmpty { return files }
            let directory = try reader.unsigned()
            _ = try reader.unsigned()
            _ = try reader.unsigned()
            files.append(DWARF.Line.File(name: name, directory: directory))
        }
    }

    private static func legacyEntries(in reader: DWARF.Reader, operands: Int) -> Int {
        var reader = reader
        var count = 0
        do throws(DWARF.Error) {
            while try reader.byte() != 0 {
                while try reader.byte() != 0 {}
                for _ in 0..<operands { _ = try reader.unsigned() }
                count += 1
            }
        } catch {}
        return count
    }
}
