//! The words of git's questions, the dialogs that ask the person for git
//! (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md). Their words in each language are in
//! `src/words/en/questions.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const must = @import("uim").must;
const t = @import("../../app.zig").t;
const words = @import("gitdesk_machine").words;
const say = words.say;
const Language = t.Language;

/// The title of the dialog that signs in to `host` for git.
pub fn signIn(a: Allocator, language: Language, host: []const u8) []const u8 {
    return say(a, language, .sign_in_to, .{ .host = host });
}

/// How many bytes of a key's path ssh names in its question at most: `'%.100s'` of
/// `load_identity_file` in OpenSSH's `sshconnect2.c`. A path of that length was cut, or is exactly
/// that long, which ssh's words can't tell apart: it is shown as cut.
pub const ssh_key_path_max = 100;

/// What the dialog that asks for the passphrase of the key at `key`, as ssh names it, says over its
/// field: the key as `keyPath` shows it, and a full stop after a path that is whole.
pub fn passphraseMessage(a: Allocator, language: Language, key: []const u8, home: ?[]const u8) []const u8 {
    const shown = keyPath(a, key, home);
    if (keyCut(key)) return say(a, language, .passphrase_cut_message, .{ .key = shown });
    return say(a, language, .passphrase_message, .{ .key = shown });
}

/// The path of the key `key`, as ssh names it, as GitDesk's words show it: from `~` where it is in
/// the person's folder `home`, ended by an ellipsis where ssh cut it, without the bytes of a
/// character it cut in two.
pub fn keyPath(a: Allocator, key: []const u8, home: ?[]const u8) []const u8 {
    if (!keyCut(key)) return homePath(a, key, home);
    return must(a.print("{s}\u{2026}", .{homePath(a, wholeCharacters(key), home)}));
}

/// Whether ssh may have cut the path `key` it names.
fn keyCut(key: []const u8) bool {
    return key.len == ssh_key_path_max;
}

/// `text` without the bytes of a UTF-8 character it ends in before the character is whole.
fn wholeCharacters(text: []const u8) []const u8 {
    // The last character starts at the last byte that continues none, at most four from the end.
    var start = text.len;
    while (start > 0 and text.len - start < 4) {
        start -= 1;
        if (text[start] & 0xC0 != 0x80) break;
    }
    if (start == text.len) return text;
    const length = std.unicode.utf8ByteSequenceLength(text[start]) catch return text;
    return if (start + length > text.len) text[0..start] else text;
}

test "the passphrase's dialog names the key from ~, and ends a path ssh cut with an ellipsis" {
    const a = std.testing.allocator;
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const arena_ = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    try expectEqualStrings(
        "Enter the passphrase for the key ~/.ssh/id_ed25519.",
        passphraseMessage(arena_, .english, "/Users/ada/.ssh/id_ed25519", "/Users/ada"),
    );
    try expectEqualStrings(
        "Enter the passphrase for the key /opt/keys/id_rsa.",
        passphraseMessage(arena_, .english, "/opt/keys/id_rsa", "/Users/ada"),
    );
    // 99 bytes are all of the path; 100 are as many as ssh names, so the path may go on.
    const folder = "/Users/ada/keys/";
    const name: []const u8 = &@as([ssh_key_path_max - folder.len]u8, @splat('k'));
    try expectEqualStrings(
        "Enter the passphrase for the key ~/keys/" ++ name[1..] ++ ".",
        passphraseMessage(arena_, .english, folder ++ name[1..], "/Users/ada"),
    );
    try expectEqualStrings(
        "Enter the passphrase for the key ~/keys/" ++ name ++ "\u{2026}",
        passphraseMessage(arena_, .english, folder ++ name, "/Users/ada"),
    );
    // ssh names no more than 100: a longer path is no cut of ssh's, and whole.
    try expectEqualStrings(
        "Enter the passphrase for the key ~/keys/" ++ name ++ "k.",
        passphraseMessage(arena_, .english, folder ++ name ++ "k", "/Users/ada"),
    );
    // ssh counts bytes, and may cut a character in two: the half of it goes.
    try expectEqualStrings(
        "Enter the passphrase for the key ~/keys/" ++ name[1..] ++ "\u{2026}",
        passphraseMessage(arena_, .english, folder ++ name[1..] ++ "\xc3", "/Users/ada"),
    );
    try expectEqualStrings(
        "Enter the passphrase for the key ~/keys/" ++ name[2..] ++ "\u{e9}\u{2026}",
        passphraseMessage(arena_, .english, folder ++ name[2..] ++ "\u{e9}", "/Users/ada"),
    );
}

/// The question `text` of git or ssh, as the dialog shows it: without the white space around it,
/// each line ended by a newline alone, as ssh ends its lines with a carriage return too.
pub fn gitQuestion(a: Allocator, text: []const u8) []const u8 {
    const trimmed = std.mem.trim(u8, text, " \t\r\n");
    return must(std.mem.replaceOwned(u8, a, trimmed, "\r\n", "\n"));
}

/// The path `path` as a dialog shows it: one in the person's folder `home` begins with `~`.
fn homePath(a: Allocator, path: []const u8, home: ?[]const u8) []const u8 {
    const folder = std.mem.trimEnd(u8, home orelse return path, "/");
    if (folder.len == 0) return path;
    const rest = std.mem.cutPrefix(u8, path, folder) orelse return path;
    if (rest.len != 0 and rest[0] != '/') return path;
    return must(a.print("~{s}", .{rest}));
}
