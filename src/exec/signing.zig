//! The executors of signing: the keys that can sign, what a git config says of signing, a
//! repository's own signing written, and the signature of a commit as git checks it. git signs a
//! commit and a tag where its config says so, as GitHub Desktop and Tower have it; GitDesk writes
//! that config, global or the repository's own, and nothing of its own (docs/decisions.md).
//!
//! The keys are those GPG has a secret key of that signs, as `gpg --list-secret-keys
//! --with-colons` lists them, of the program `gpg.program` names, else `gpg` on git's search path;
//! then the SSH public keys of the files `~/.ssh/*.pub`, and those the agent holds, as
//! `ssh-add -L` lists them, that no such file has. A program that is not there, or fails, lists
//! none.

const std = @import("std");
const Io = std.Io;
const shared = @import("shared.zig");
const git = @import("git.zig");
const branch_config = @import("branch_config.zig");
const Work = @import("work.zig").Work;
const t = shared.t;

/// The keys that can sign: GPG's first, then those of SSH.
pub fn keys(work: *Work) !t.SigningKeys {
    try work.inGlobalConfig();
    var found: std.ArrayList(t.SigningKey) = .empty;
    const a = work.arena;
    if (try gpgProgram(work)) |gpg| {
        if (try work.printed(&.{ gpg, "--batch", "--no-tty", "--list-secret-keys", "--with-colons" })) |listed| {
            try found.appendSlice(a, try gpgKeys(a, listed));
        }
    }
    var files: std.ArrayList([]const u8) = .empty;
    try sshFiles(work, &found, &files);
    if (try work.onSearchPath("ssh-add")) |program| {
        if (try work.printed(&.{ program, "-L" })) |listed| {
            try found.appendSlice(a, try agentKeys(a, listed, files.items));
        }
    }
    return .{ .keys = found.items };
}

/// The program git signs and checks GPG's signatures with: `gpg.program`, found on the search path
/// where it names no path, else `gpg`; null where it is not there.
fn gpgProgram(work: *Work) !?[]const u8 {
    const named = try work.run.configLine(&.{ "config", "--get", "gpg.program" }) orelse "gpg";
    if (std.fs.path.isAbsolute(named)) return named;
    return work.onSearchPath(named);
}

/// The keys of `listed`, as `gpg --list-secret-keys --with-colons` prints them, that can sign, by
/// the primary key's fingerprint and its first user id: a key that is not revoked, expired or
/// disabled, and whose primary key or one of its subkeys signs, is usable and has its secret here.
/// A primary key that only certifies and is kept elsewhere is a stub, and its subkey signs.
fn gpgKeys(a: std.mem.Allocator, listed: []const u8) ![]const t.SigningKey {
    var found: std.ArrayList(t.SigningKey) = .empty;
    // The key of the `sec` line read last: whether the key as a whole is usable for signing,
    // whether one of its lines signs, its fingerprint and its user id. The `fpr` after a subkey's
    // line is the subkey's.
    var usable = false;
    var signs = false;
    var in_subkey = false;
    var fingerprint: ?[]const u8 = null;
    var user: ?[]const u8 = null;
    var lines = std.mem.splitScalar(u8, listed, '\n');
    while (true) {
        const line = lines.next();
        const fields = try fieldsOf(a, std.mem.trimEnd(u8, line orelse "", "\r"));
        const kind = fields[0];
        if (line == null or std.mem.eql(u8, kind, "sec")) {
            if (usable and signs) if (fingerprint) |fpr| if (fpr.len >= 16) try found.append(a, .{
                .key = .{ .format = .openpgp, .id = fpr },
                .name = user orelse fpr,
                .detail = fpr[fpr.len - 16 ..],
            });
            if (line == null) break;
            // The uppercase letters of the primary's capabilities are those of the whole key, and
            // `D` marks it disabled. A subkey of a primary revoked or expired signs nothing.
            usable = gpgValid(fields[1]) and std.mem.findScalar(u8, fields[11], 'S') != null and
                std.mem.findScalar(u8, fields[11], 'D') == null;
            signs = gpgLineSigns(fields);
            in_subkey = false;
            fingerprint = null;
            user = null;
        } else if (std.mem.eql(u8, kind, "ssb") or std.mem.eql(u8, kind, "sub")) {
            in_subkey = true;
            // A `sub` is a subkey whose secret is not here.
            if (std.mem.eql(u8, kind, "ssb") and gpgLineSigns(fields)) signs = true;
        } else if (std.mem.eql(u8, kind, "fpr")) {
            if (!in_subkey and fingerprint == null) fingerprint = fields[9];
        } else if (std.mem.eql(u8, kind, "uid")) {
            if (user == null and fields[9].len != 0) user = try unescaped(a, fields[9]);
        }
    }
    return found.items;
}

/// Whether the key of a `sec` or `ssb` line of GPG's colons signs itself: its own capabilities,
/// lowercase, name signing, it is not revoked, expired, disabled or invalid, and it is no stub,
/// `#`, which has no secret key here.
fn gpgLineSigns(fields: []const []const u8) bool {
    return gpgValid(fields[1]) and std.mem.findScalar(u8, fields[11], 's') != null and
        !std.mem.eql(u8, fields[14], "#");
}

/// Whether the validity of a line of GPG's colons, its second field, is neither revoked, expired,
/// disabled, invalid, not valid nor unknown to the system.
fn gpgValid(validity: []const u8) bool {
    return validity.len == 0 or std.mem.findAny(u8, validity, "rednio") == null;
}

/// The fields of a line of GPG's colons, at least 15, those it lacks empty.
fn fieldsOf(a: std.mem.Allocator, line: []const u8) ![]const []const u8 {
    var fields: std.ArrayList([]const u8) = .empty;
    var parts = std.mem.splitScalar(u8, line, ':');
    while (parts.next()) |part| try fields.append(a, part);
    while (fields.items.len < 15) try fields.append(a, "");
    return fields.items;
}

/// A field of GPG's colons as it reads: `\x3a` is a colon, and each such escape its byte.
fn unescaped(a: std.mem.Allocator, field: []const u8) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    var i: usize = 0;
    while (i < field.len) : (i += 1) {
        if (field[i] == '\\' and i + 3 < field.len and field[i + 1] == 'x') {
            if (std.fmt.parseInt(u8, field[i + 2 .. i + 4], 16)) |byte| {
                try out.append(a, byte);
                i += 3;
                continue;
            } else |_| {}
        }
        try out.append(a, field[i]);
    }
    return out.items;
}

/// The SSH public keys of the files `~/.ssh/*.pub`, by the path of each, in the order of their
/// names, added to `found`, and the data of each to `data`.
fn sshFiles(work: *Work, found: *std.ArrayList(t.SigningKey), data: *std.ArrayList([]const u8)) !void {
    const a = work.arena;
    for (try publicFiles(work)) |file| {
        try found.append(a, .{
            .key = .{ .format = .ssh, .id = file.path },
            .name = if (file.key.comment.len != 0) file.key.comment else file.name,
            .detail = try std.fs.path.join(a, &.{ "~", ".ssh", file.name }),
        });
        try data.append(a, file.key.data);
    }
}

/// A file of `~/.ssh` that holds an SSH public key.
pub const PublicFile = struct {
    /// The folder `~/.ssh`.
    folder: []const u8,
    /// The file's name, `.pub` and all.
    name: []const u8,
    path: []const u8,
    key: PublicKey,
};

/// The files `~/.ssh/*.pub` whose first line is an SSH public key, in the order of their names;
/// none where the home or the folder is not there.
pub fn publicFiles(work: *Work) ![]const PublicFile {
    const a = work.arena;
    const home = work.run.git.env.get("HOME") orelse return &.{};
    const folder = try std.fs.path.join(a, &.{ home, ".ssh" });
    var dir = Io.Dir.cwd().openDir(work.io, folder, .{ .iterate = true }) catch return &.{};
    defer dir.close(work.io);
    var names: std.ArrayList([]const u8) = .empty;
    var entries = dir.iterate();
    while (entries.next(work.io) catch null) |entry| {
        if (entry.kind != .file or !std.mem.endsWith(u8, entry.name, ".pub")) continue;
        try names.append(a, try a.dupe(u8, entry.name));
    }
    git.sortTexts(names.items);
    var found: std.ArrayList(PublicFile) = .empty;
    for (names.items) |name| {
        const text = dir.readFileAlloc(work.io, name, a, .limited(64 * 1024)) catch continue;
        const key = publicKey(text) orelse continue;
        const path = try std.fs.path.join(a, &.{ folder, name });
        try found.append(a, .{ .folder = folder, .name = name, .path = path, .key = key });
    }
    return found.items;
}

/// The keys the agent holds, as `ssh-add -L` lists them, but those whose data is one of `files`,
/// each named to git by `key::` and the key.
fn agentKeys(a: std.mem.Allocator, listed: []const u8, files: []const []const u8) ![]const t.SigningKey {
    var found: std.ArrayList(t.SigningKey) = .empty;
    var lines = std.mem.tokenizeAny(u8, listed, "\r\n");
    next: while (lines.next()) |line| {
        const key = publicKey(line) orelse continue;
        for (files) |file| if (std.mem.eql(u8, file, key.data)) continue :next;
        const id = try std.mem.concat(a, u8, &.{ t.SigningKeyId.literal_prefix, key.type, " ", key.data });
        try found.append(a, .{
            .key = .{ .format = .ssh, .id = id },
            .name = if (key.comment.len != 0) key.comment else key.type,
        });
    }
    return found.items;
}

/// An SSH public key as a line of a `.pub` file or of `ssh-add -L` has it: its type, its data, and
/// its comment, which may be empty.
pub const PublicKey = struct {
    type: []const u8,
    data: []const u8,
    comment: []const u8,
};

/// The key of the first line of `text`; null where it holds none.
fn publicKey(text: []const u8) ?PublicKey {
    const line = std.mem.trim(u8, text[0 .. std.mem.findScalar(u8, text, '\n') orelse text.len], " \t\r");
    var parts = std.mem.tokenizeAny(u8, line, " \t");
    const kind = parts.next() orelse return null;
    const data = parts.next() orelse return null;
    const known = std.mem.startsWith(u8, kind, "ssh-") or std.mem.startsWith(u8, kind, "ecdsa-") or
        std.mem.startsWith(u8, kind, "sk-");
    if (!known) return null;
    return .{ .type = kind, .data = data, .comment = std.mem.trim(u8, parts.rest(), " \t") };
}

/// The pattern of the five keys of signing (`signing_keys`), as git names a key it matches: its
/// section and its name in lower case.
const signing_pattern = "^(commit\\.gpgsign|tag\\.gpgsign|user\\.signingkey|gpg\\.format" ++
    "|gpg\\.ssh\\.allowedsignersfile)$";

/// What the config of `scope` says of signing; null where it sets none of its five keys. The file
/// of the allowed signers is the path as it is written, `~` and all. Each key is read as
/// `git config --get` reads it, its last value, without the line ends at its end; one that is
/// true or false as `git config --type=bool --get` reads it.
pub fn configured(r: *git.Run, scope: git.ConfigScope) !?t.Signing {
    const option = scope.option();
    const listed = try r.config(&.{ "config", option, "--null", "--get-regexp", signing_pattern }) orelse return null;
    var commits: Flag = .{};
    var tags: Flag = .{};
    var key: ?[]const u8 = null;
    var format: ?[]const u8 = null;
    var allowed: ?[]const u8 = null;
    var entries: branch_config.Entries = .of(listed);
    while (entries.next()) |entry| {
        // A key set without a value has none, as `git config --get` prints it.
        const text = std.mem.trimEnd(u8, entry.value orelse "", "\r\n");
        if (isKey(entry.key, .commitGpgSign)) {
            commits.take(entry.value);
        } else if (isKey(entry.key, .tagGpgSign)) {
            tags.take(entry.value);
        } else if (isKey(entry.key, .userSigningKey)) {
            key = text;
        } else if (isKey(entry.key, .gpgFormat)) {
            format = text;
        } else if (isKey(entry.key, .gpgSshAllowedSignersFile)) {
            allowed = text;
        }
    }
    const signs_commits = try commits.read(r, option, .commitGpgSign);
    const signs_tags = try tags.read(r, option, .tagGpgSign);
    return .{
        .commits = signs_commits,
        .tags = signs_tags,
        .key = if (key) |id| (if (id.len == 0) null else .{ .format = formatOf(format), .id = id }) else null,
        .allowedSigners = if (allowed) |path| (if (path.len == 0) null else path) else null,
    };
}

/// Whether `listed`, a key as `git config --get-regexp` names it, is `key`.
fn isKey(listed: []const u8, key: t.ConfigKey) bool {
    return std.ascii.eqlIgnoreCase(listed, nameOf(key));
}

/// A key of git's config that is true or false, read from its values in their order.
const Flag = struct {
    /// What its last value says.
    on: bool = false,
    /// One of its values is none of the words `truthOf` reads.
    other: bool = false,

    fn take(flag: *Flag, value: ?[]const u8) void {
        if (truthOf(value)) |on| flag.on = on else flag.other = true;
    }

    /// Whether it is true. Where one of its values is none of the words `truthOf` reads, git reads
    /// them, as `git config --type=bool --get` does: as a number, or as a failure, in git's words.
    fn read(flag: Flag, r: *git.Run, option: []const u8, key: t.ConfigKey) !bool {
        if (!flag.other) return flag.on;
        const said = try r.configLine(&.{ "config", option, "--type=bool", "--get", nameOf(key) }) orelse return false;
        return std.mem.eql(u8, said, "true");
    }
};

/// What git reads as true or false of a value: a key set without one is true, an empty one false,
/// and `true`, `yes` and `on`, or `false`, `no` and `off`, in any case; null for any other text,
/// which git reads as a number or refuses.
fn truthOf(value: ?[]const u8) ?bool {
    const text = value orelse return true;
    if (text.len == 0) return false;
    for ([_][]const u8{ "true", "yes", "on" }) |word| if (std.ascii.eqlIgnoreCase(text, word)) return true;
    for ([_][]const u8{ "false", "no", "off" }) |word| if (std.ascii.eqlIgnoreCase(text, word)) return false;
    return null;
}

test truthOf {
    try std.testing.expectEqual(true, truthOf(null));
    try std.testing.expectEqual(false, truthOf(""));
    try std.testing.expectEqual(true, truthOf("Yes"));
    try std.testing.expectEqual(false, truthOf("OFF"));
    try std.testing.expectEqual(null, truthOf("1"));
    try std.testing.expectEqual(null, truthOf("true\n"));
}

/// The kind of key `gpg.format` names: GPG's where it names none, or one GitDesk doesn't know, which
/// `setLocal` keeps (`unknownFormat`).
fn formatOf(value: ?[]const u8) t.SigningFormat {
    const named = value orelse return .openpgp;
    return if (std.ascii.eqlIgnoreCase(named, "ssh")) .ssh else .openpgp;
}

/// The value `key` of git's config takes for `signing`, as `git config` is handed it.
fn valueOf(signing: t.Signing, key: t.ConfigKey) []const u8 {
    return switch (key) {
        .commitGpgSign => if (signing.commits) "true" else "false",
        .tagGpgSign => if (signing.tags) "true" else "false",
        .userSigningKey => if (signing.key) |k| k.id else "",
        .gpgFormat => if (signing.key) |k| @tagName(k.format) else "",
        .gpgSshAllowedSignersFile => signing.allowedSigners orelse "",
        .userName, .userEmail, .initDefaultBranch => unreachable,
    };
}

/// The name of `key` in git's config.
pub fn nameOf(key: t.ConfigKey) []const u8 {
    return switch (key) {
        .userName => "user.name",
        .userEmail => "user.email",
        .initDefaultBranch => "init.defaultBranch",
        .commitGpgSign => "commit.gpgSign",
        .tagGpgSign => "tag.gpgSign",
        .userSigningKey => "user.signingKey",
        .gpgFormat => "gpg.format",
        .gpgSshAllowedSignersFile => "gpg.ssh.allowedSignersFile",
    };
}

/// Sets `key` of the config of `scope` to `value`; an empty value of the key, its kind or the file
/// of the allowed signers unsets it, and unsetting one that is not set is nothing.
pub fn write(r: *git.Run, scope: git.ConfigScope, key: t.ConfigKey, value: []const u8) !void {
    const unsets = value.len == 0 and switch (key) {
        .userSigningKey, .gpgFormat, .gpgSshAllowedSignersFile => true,
        else => false,
    };
    if (unsets) return r.unsetConfig(scope, nameOf(key));
    _ = try r.out(&.{ "config", scope.option(), nameOf(key), value });
}

/// The keys of signing, in the order they are written.
const signing_keys = [_]t.ConfigKey{
    .commitGpgSign, .tagGpgSign, .userSigningKey, .gpgFormat, .gpgSshAllowedSignersFile,
};

/// Sets the repository's own signing, or unsets its five keys for none, so that git's global config
/// says.
pub fn setLocal(work: *Work, request: t.LocalSigning) !void {
    try work.inSubject();
    const r = &work.run;
    if (request.signing) |signing| {
        const kept = try unknownFormat(r, signing);
        for (signing_keys) |key| {
            const value = if (key == .gpgFormat) kept orelse valueOf(signing, key) else valueOf(signing, key);
            try write(r, .local, key, value);
        }
        return;
    }
    for (signing_keys) |key| try r.unsetConfig(.local, nameOf(key));
}

/// The `gpg.format` git signs the repository's commits with, where it is one GitDesk doesn't know,
/// such as `x509`, and `signing` keeps the key git signs with: `formatOf` read it as GPG's, and
/// writing `openpgp` would have git sign with gpg where it signs with another program. Null where
/// the format is one GitDesk knows, or `signing` names another key, whose format the person picked.
fn unknownFormat(r: *git.Run, signing: t.Signing) !?[]const u8 {
    const key = signing.key orelse return null;
    if (key.format != .openpgp) return null;
    const format = try r.configLine(&.{ "config", "--get", nameOf(.gpgFormat) }) orelse return null;
    if (format.len == 0 or std.ascii.eqlIgnoreCase(format, "openpgp") or std.ascii.eqlIgnoreCase(format, "ssh")) {
        return null;
    }
    const named = try r.configLine(&.{ "config", "--get", nameOf(.userSigningKey) }) orelse return null;
    return if (std.mem.eql(u8, named, key.id)) format else null;
}

/// The signature of the commit `sha`, as git checks it; null where it is not signed. git checks no
/// SSH signature without `gpg.ssh.allowedSignersFile`, which the settings set, and says `N` of it
/// as of a commit that is not signed: the commit's own header says it is.
pub fn signatureOf(r: *git.Run, sha: []const u8) !?t.Signature {
    const raw = try r.out(&.{ "cat-file", "commit", sha });
    const format = signedWith(raw) orelse return null;
    const args = [_][]const u8{
        "log", "-1", "--no-color", "--no-show-signature", "--format=%G?%x00%GS%x00%GK", "--end-of-options", sha,
    };
    const output = try r.exec(&args);
    if (output.code != 0) return r.failed(&args, output);
    return try parseSignature(r.arena, sha, format, output.stdout);
}

/// The kind of key the signature in the header of the raw commit `raw` was made with; null where
/// its header has none. The signature is the `gpgsig` (or `gpgsig-sha256`) field and the lines
/// after it that start with a space; a `mergetag` field holds a merged tag with a signature of
/// its own, which says nothing of the commit's.
fn signedWith(raw: []const u8) ?t.SigningFormat {
    const end = std.mem.find(u8, raw, "\n\n") orelse raw.len;
    var lines = std.mem.splitScalar(u8, raw[0..end], '\n');
    var in_signature = false;
    var signed = false;
    while (lines.next()) |line| {
        if (std.mem.startsWith(u8, line, " ")) {
            if (in_signature and std.mem.find(u8, line, "BEGIN SSH SIGNATURE") != null) return .ssh;
            continue;
        }
        if (signed) break;
        in_signature = std.mem.startsWith(u8, line, "gpgsig ") or std.mem.startsWith(u8, line, "gpgsig-sha256 ");
        if (in_signature) {
            signed = true;
            if (std.mem.find(u8, line, "BEGIN SSH SIGNATURE") != null) return .ssh;
        }
    }
    return if (signed) .openpgp else null;
}

/// What `%G?%x00%GS%x00%GK` printed of the commit `sha`, signed with a key of `format`.
fn parseSignature(a: std.mem.Allocator, sha: []const u8, format: t.SigningFormat, said: []const u8) !t.Signature {
    var fields = std.mem.splitScalar(u8, std.mem.trimEnd(u8, said, "\r\n"), 0);
    const letter = fields.next() orelse "";
    const signer = fields.next() orelse "";
    const key = fields.next() orelse "";
    const check: t.SignatureCheck = switch (if (letter.len == 0) 'N' else letter[0]) {
        'G' => .good,
        'U' => .untrusted,
        'X' => .expired,
        'Y' => .expiredKey,
        'R' => .revokedKey,
        'E' => .missingKey,
        'B' => .bad,
        else => .unchecked,
    };
    return .{
        .sha = try a.dupe(u8, sha),
        .format = format,
        .check = check,
        .signer = if (signer.len == 0) null else signer,
        .key = if (key.len == 0) null else key,
    };
}

test gpgKeys {
    const a = std.testing.allocator;
    var arena: std.heap.ArenaAllocator = .init(a);
    defer arena.deinit();
    const listed =
        \\sec:u:255:22:4AEE18F83AFDEB23:1700000000:::u:::scESC:::+:::ed25519:::0:
        \\fpr:::::::::0123456789ABCDEF01234AEE18F83AFDEB23:
        \\grp:::::::::AAAA:
        \\uid:u::::1700000000::HASH::Ada Lovelace \x3cwork\x3a1\x3e <ada@example.com>::::::::::0:
        \\uid:u::::1700000000::HASH::Ada <ada@home.example>::::::::::0:
        \\ssb:u:255:18:SUBKEY:1700000000::::::e:::+:::cv25519::
        \\fpr:::::::::SUBKEYFINGERPRINT0000000000000000000000:
        \\sec:e:255:22:EXPIRED:1600000000:1650000000::u:::scESC:::+:::ed25519:::0:
        \\fpr:::::::::EXPIREDEXPIREDEXPIREDEXPIREDEXPIRED0000:
        \\uid:e::::1600000000::HASH::Old <old@example.com>::::::::::0:
        \\sec:u:255:22:ENCRYPTONLY:1700000000:::u:::eE:::+:::ed25519:::0:
        \\fpr:::::::::ENCRYPTONLYENCRYPTONLYENCRYPTONLY000000:
        \\sec:u:255:22:STUB:1700000000:::u:::scESC:::#:::ed25519:::0:
        \\fpr:::::::::STUBSTUBSTUBSTUBSTUBSTUBSTUBSTUB00000000:
        \\sec:u:255:22:STUBSUBSTUB:1700000000:::u:::cSC:::#:::ed25519:::0:
        \\fpr:::::::::STUBSUBSTUBSTUBSUBSTUBSTUBSUBSTUB000000:
        \\ssb:u:255:22:SUBSTUB:1700000000::::::s:::#:::ed25519::
        \\fpr:::::::::SUBSTUBSUBSTUBSUBSTUBSUBSTUBSUBSTUB0000:
        \\sec:u:255:22:REVOKEDSUB:1700000000:::u:::cSC:::#:::ed25519:::0:
        \\fpr:::::::::REVOKEDSUBREVOKEDSUBREVOKEDSUB0000000000:
        \\ssb:r:255:22:SUBREVOKED:1700000000::::::s:::+:::ed25519::
        \\fpr:::::::::SUBREVOKEDSUBREVOKEDSUBREVOKED0000000000:
        \\ssb:u:255:18:SUBENCRYPT:1700000000::::::e:::+:::cv25519::
        \\fpr:::::::::SUBENCRYPTSUBENCRYPTSUBENCRYPT0000000000:
        \\sec:u:255:22:5BEE18F83AFDEB24:1700000000:::u:::cSC:::#:::ed25519:::0:
        \\fpr:::::::::0123456789ABCDEF01235BEE18F83AFDEB24:
        \\uid:u::::1700000000::HASH::Grace <grace@example.com>::::::::::0:
        \\ssb:u:255:22:SIGNINGSUB:1700000000::::::s:::+:::ed25519::
        \\fpr:::::::::SIGNINGSUBSIGNINGSUBSIGNINGSUB0000000000:
        \\
    ;
    const found = try gpgKeys(arena.allocator(), listed);
    try std.testing.expectEqual(2, found.len);
    try std.testing.expectEqualStrings("0123456789ABCDEF01234AEE18F83AFDEB23", found[0].key.id);
    try std.testing.expectEqual(.openpgp, found[0].key.format);
    try std.testing.expectEqualStrings("Ada Lovelace <work:1> <ada@example.com>", found[0].name);
    try std.testing.expectEqualStrings("4AEE18F83AFDEB23", found[0].detail);
    // The primary key kept elsewhere, by its own fingerprint, which git's `-u` signs with.
    try std.testing.expectEqualStrings("0123456789ABCDEF01235BEE18F83AFDEB24", found[1].key.id);
    try std.testing.expectEqualStrings("Grace <grace@example.com>", found[1].name);
    try std.testing.expectEqualStrings("5BEE18F83AFDEB24", found[1].detail);
}

test agentKeys {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const files = [_][]const u8{"AAAAfile"};
    const listed = "ssh-ed25519 AAAAagent ada@laptop\nssh-ed25519 AAAAfile\necdsa-sha2-nistp256 AAAAec\nnot a key\n";
    const found = try agentKeys(a, listed, &files);
    try std.testing.expectEqual(2, found.len);
    try std.testing.expectEqualStrings("key::ssh-ed25519 AAAAagent", found[0].key.id);
    try std.testing.expectEqualStrings("ada@laptop", found[0].name);
    try std.testing.expectEqualStrings("ecdsa-sha2-nistp256", found[1].name);
}

test signedWith {
    try std.testing.expectEqual(null, signedWith("tree abc\nauthor a\n\nmessage gpgsig x\n"));
    const ssh = "tree abc\ngpgsig -----BEGIN SSH SIGNATURE-----\n U1NI\n -----END SSH SIGNATURE-----\n\nmessage\n";
    try std.testing.expectEqual(.ssh, signedWith(ssh));
    const pgp = "tree abc\ngpgsig -----BEGIN PGP SIGNATURE-----\n x\n -----END PGP SIGNATURE-----\n\nm\n";
    try std.testing.expectEqual(.openpgp, signedWith(pgp));
    // The merge of a tag signed with SSH keeps the tag, with its signature, in a `mergetag` field.
    const mergetag = "tree abc\nparent p1\nparent p2\nauthor a\ncommitter c\nmergetag object p2\n type commit\n" ++
        " tag v1\n tagger t\n \n tag msg\n -----BEGIN SSH SIGNATURE-----\n U1NI\n -----END SSH SIGNATURE-----\n";
    const pgp_merge = mergetag ++ "gpgsig -----BEGIN PGP SIGNATURE-----\n x\n -----END PGP SIGNATURE-----\n\nMerge\n";
    try std.testing.expectEqual(.openpgp, signedWith(pgp_merge));
    try std.testing.expectEqual(null, signedWith(mergetag ++ "\nMerge tag 'v1'\n"));
    const ssh_merge = mergetag ++ "gpgsig -----BEGIN SSH SIGNATURE-----\n U1NI\n" ++
        " -----END SSH SIGNATURE-----\n\nMerge\n";
    try std.testing.expectEqual(.ssh, signedWith(ssh_merge));
}

test parseSignature {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const good = try parseSignature(a, "abc", .ssh, "G\x00ada@example.com\x00SHA256:xyz\n");
    try std.testing.expectEqual(.good, good.check);
    try std.testing.expectEqualStrings("ada@example.com", good.signer.?);
    try std.testing.expectEqualStrings("SHA256:xyz", good.key.?);
    const unchecked = try parseSignature(a, "abc", .ssh, "N\x00\x00\n");
    try std.testing.expectEqual(.unchecked, unchecked.check);
    try std.testing.expectEqual(null, unchecked.signer);
}
