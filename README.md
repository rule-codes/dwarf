# dwarf

An independent implementation of DWARF. Not affiliated with, endorsed by or certified by the DWARF Debugging Information Format Committee.

The DWARF line number program, versions 2 to 5, read from its bytes in plain Swift.

Class: standard.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €2,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/dwarf", branch: "main")`
- `.product(name: "DWARF", package: "dwarf")`
- `.product(name: "DWARF Test Support", package: "dwarf")`

## Products

- `DWARF` (library)
- `DWARF Test Support` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### DWARF

- `DWARF` (enum)
- `DWARF.Error` (enum)
- `DWARF.Line` (enum)
- `DWARF.Line.File` (struct)
- `DWARF.Line.Path` (struct)
- `DWARF.Line.Program` (struct)
- `DWARF.Line.Row` (struct)

### DWARF_Test_Support

- `DWARF.Line.Program.Laws` (enum)

## Laws

- `DWARF.Line.Program.Laws.bounded(_:lineStrings:strings:)`
- `DWARF.Line.Program.Laws.concatenation(_:_:lineStrings:strings:)`
- `DWARF.Line.Program.Laws.legacy(of:lineStrings:strings:)`
- `DWARF.Line.Program.Laws.sequence(address:advance:)`
- `DWARF.Line.Program.Laws.skipped(opcode:operands:)`
- `DWARF.Line.Program.Laws.special(opcode:minimum:lineBase:lineRange:opcodeBase:)`
- `DWARF.Line.Program.Laws.truncation(of:lineStrings:strings:)`
- `DWARF.Line.Program.Laws.versions(of:lineStrings:strings:)`
