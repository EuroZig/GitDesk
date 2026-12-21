//! The words the models of the app's own windows carry: About's name and version, the marks of
//! the settings' choices of a program and of a key that signs, and the template GitDesk has while
//! the settings saved none. Their words in each language are in `src/words/en/app_windows.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const shipped = @import("gitdesk_machine").shipped;
const t = @import("../../app.zig").t;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const Language = t.Language;
const dotted = @import("words.zig").dotted;
const SigningKey = t.SigningKey;
const SigningKeyId = t.SigningKeyId;

/// The app's name, which About shows (`AboutModel`): a name, the same in every language.
pub const about_name = "GitDesk";

/// The app's version, as `build.zig.zon` states it, which About shows (`AboutModel`).
pub fn aboutVersion(a: Allocator, language: Language) []const u8 {
    return say(a, language, .about_version, .{ .version = shipped.version });
}

/// The mark of a key that can sign, in the choices of the settings (`FormDialogModel.signingKeys`):
/// its kind and what tells it from the others, "GPG · 4AEE18F83AFDEB23", "SSH · ~/.ssh/id.pub",
/// and "SSH · Agent" for one the agent alone holds.
pub fn keyMark(a: Allocator, language: Language, key: SigningKey) []const u8 {
    const detail = if (key.detail.len != 0) key.detail else plain(language, .key_in_agent);
    return dotted(a, key.key.format.text(language), detail);
}

/// The name of a key the config names that none found is: an SSH key the config holds itself, by
/// its kind; any other by its id, as `user.signingKey` has it.
pub fn keyName(a: Allocator, language: Language, key: SigningKeyId) []const u8 {
    if (!std.mem.startsWith(u8, key.id, "key::")) return key.id;
    return say(a, language, .key_of_kind, .{ .kind = key.format.text(language) });
}

/// The templates GitDesk has while the settings saved none: the starter, of the Conventional
/// Commits, in `language` (docs/adr/0307-a-placeholder-in-a-template-is-written-as-xcode-writes-one.md).
pub fn starterTemplates(language: Language) []const t.CommitTemplate {
    switch (language) {
        inline else => |lang| {
            const starters = comptime [_]t.CommitTemplate{.{
                .name = plain(lang, .starter_template),
                .text = plain(lang, .starter_template_text),
            }};
            return &starters;
        },
    }
}
