//! The words of the app's own windows in English: About's version, the marks of the settings'
//! choices of a program and of a key that signs, and the names the settings give a new template,
//! group and tool (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

/// The version About shows, as `build.zig.zon` states it (`AboutModel`).
about_version: []const u8,

/// The first choice of the editor and of the terminal in the settings, and the mark of a program
/// the settings name that the shell didn't find (`FormDialogModel.editors`, `.terminals`,
/// docs/adr/index.md#0207).
default_program: []const u8,
program_not_found: []const u8,
/// The first choice of the diff tool and of the merge tool, which opens no file in one
/// (`FormDialogModel.diffTools`, `.mergeTools`, docs/decisions.md).
no_tool: []const u8,

/// The mark of a key that can sign, in the choices of the settings (`FormDialogModel.signingKeys`):
/// its kind and what tells it from the others, or, for one the agent alone holds, the agent.
key_mark: []const u8,
key_in_agent: []const u8,
/// The name of an SSH key the config holds itself, which none found is, by its kind.
key_of_kind: []const u8,

/// The name the settings give a new template, group and tool, before a number where another has
/// it; saved in the language of the session that made it.
new_template: []const u8,
new_group: []const u8,
new_tool: []const u8,
/// The value + adds to the placeholder selected, before a number where it has it, and what the list
/// of the values says while no placeholder is selected
/// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
new_value: []const u8,
values_note: []const u8,

/// The template GitDesk has while the settings saved none, of the Conventional Commits, in the
/// shape of Tower's: its name, and its text, a subject of a type, a scope and a description, a body
/// and footers, each a placeholder, the type's with the eleven types as its values, `feat` and `fix`
/// first, and comments that say what goes where; saved in the language of the session that edits
/// the templates first (docs/adr/0307-a-placeholder-in-a-template-is-written-as-xcode-writes-one.md,
/// docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
starter_template: []const u8,
starter_template_text: []const u8,

pub const en: @This() = .{
    .about_version = "Version {[version]s}",

    .default_program = "Default",
    .program_not_found = "Not found",
    .no_tool = "None",

    .key_mark = "{[kind]s} \u{b7} {[detail]s}",
    .key_in_agent = "Agent",
    .key_of_kind = "{[kind]s} key",

    .new_template = "New Template",
    .new_group = "New Group",
    .new_tool = "New Tool",
    .new_value = "value",
    .values_note = "Select a placeholder in the message to edit its values.",

    .starter_template = "Conventional Commits",
    .starter_template_text =
    \\<#type|feat|fix|build|chore|ci|docs|perf|refactor|revert|style|test#>(<#optional scope#>): <#description#>
    \\
    \\<#optional body#>
    \\
    \\<#optional footers#>
    \\
    \\# Type: what kind of change it is. feat adds a
    \\# feature, fix mends a bug; or build, chore, ci,
    \\# docs, perf, refactor, revert, style, test.
    \\# Scope: the part of the project it touches, such
    \\# as (parser). Without one, remove it with its
    \\# parentheses and keep the colon.
    \\# Body: what changed and why. Footers: such as
    \\# "Refs: #123", one a line.
    \\# A breaking change has "!" before the colon, as in
    \\# "feat(api)!: ...", or a footer that starts with
    \\# "BREAKING CHANGE: " and says what breaks.
    \\
    ,
};
