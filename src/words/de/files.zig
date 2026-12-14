//! The words of the area Files in German, of the type `../en/files.zig` declares
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

pub fn de(comptime Area: type) Area {
    return .{
        .file_count = .{ .one = "{[count]d} Datei", .other = "{[count]d} Dateien" },
        .files_of_commit = "Dateien von {[sha]s}",
        .files_of_named_commit = "Dateien von {[sha]s} {[summary]s}",
    };
}
