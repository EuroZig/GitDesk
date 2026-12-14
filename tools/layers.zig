//! GitDesk's layers and their rules (uim's docs/architecture.md, section 1, and
//! docs/architecture.md): the machine and the app core do no IO, the
//! executors do all of it and know no app core, and only the core as a
//! library puts them together with the host and the C ABI. No part reads the
//! process it runs in (ADR 0056) but the askpass helper, a program of its
//! own. The module `gitdesk_layers`: the source
//! check in `layers_test.zig` and the app core's check by type, in
//! `src/app_types_test.zig`, read the same rules (ADR 0197).

const std = @import("std");
const uim = @import("uim");

pub const Layer = enum {
    /// The machine and its types and texts.
    machine,
    /// The pure app core.
    app,
    /// Markdown read into a document, `src/markdown/`, which only the app core imports: pure, and
    /// of the machine's types and markdownz's nodes alone.
    markdown,
    /// markdownz's parser, its module `markdown`, a package `src/markdown/` alone imports, listed
    /// so that a path through it is followed. It is pure.
    markdown_parser,
    /// A test of a module that checks the module's files by type, from inside it.
    checks,
    /// The executors, which run git.
    executors,
    /// The tokeniser of a diff's colours, `src/syntax/`, which only the executors import: it
    /// calls Oniguruma's C, and does no other IO.
    syntax,
    /// Between git-native-issuez's issues and the machine's types, which the executors and the
    /// fake git read issues with: it turns the one into the other and does no IO of its own.
    issue_types,
    /// The core as the shells link it.
    core,
    /// The askpass helper, a program of its own that git and ssh start: it reads its process,
    /// and imports nothing of GitDesk.
    askpass,
    /// The UI machine library, listed so that a path through `uim` is
    /// followed into it. Its own layers are its own test's. Its folder holds
    /// `uim-gen` too, which imports the library and a machine as modules.
    library,
    /// The file watcher, a copy in `third_party/` that the executors import, listed so that a
    /// path through `nightwatch` is followed into it. It may do any IO.
    watcher,
    /// git-native-issuez's module `issuez`, a package the executors import to read the issues a
    /// repository keeps, listed so that a path through it is followed. It may do any IO.
    issues,
};

pub const check = uim.layers.Layering(Layer);

/// What only the core may use of the library: the host, the C ABI and its
/// header. And the simulator, which only tests use, and the check of the layers.
const outside_the_app = [_][]const u8{
    "uim.host", "uim.Host", "uim.abi", "uim.cabi", "uim.header", "uim.sim", "uim.layers",
};
/// What a check of the app core may not use of the library: what the app may not, but the
/// check of the layers.
const outside_the_checks = [_][]const u8{
    "uim.host", "uim.Host", "uim.abi", "uim.cabi", "uim.header", "uim.sim",
};
/// What executors may not use of the library: the C ABI, the simulator and
/// the runtime, which the host holds.
const outside_executors = [_][]const u8{
    "uim.abi", "uim.cabi", "uim.header", "uim.sim", "uim.layers", "uim.runtime", "uim.Runtime",
};

pub const rules: std.enums.EnumFieldStruct(Layer, check.Rules, null) = .{
    .machine = .{
        .imports = &.{.machine},
        // The build's options, which hold the version
        // (docs/adr/index.md#0183).
        .modules = &.{ "uim", "gitdesk_options" },
        .io = .none,
        .refused = &outside_the_app,
    },
    .app = .{
        .imports = &.{.app},
        .test_imports = &.{.checks},
        // Markdown read into a document (docs/adr/0303-an-issues-text-is-a-document-read-from-markdown.md).
        .modules = &.{ "uim", "gitdesk_machine", "gitdesk_markdown" },
        .io = .none,
        .refused = &outside_the_app,
    },
    // The parser of Markdown (docs/adr/0311-markdownz-reads-an-issues-text.md).
    .markdown = .{
        .imports = &.{.markdown},
        .modules = &.{ "gitdesk_machine", "markdownz" },
        .io = .none,
        .refused = &.{"gitdesk_machine.M"},
    },
    .markdown_parser = .{
        .imports = &.{.markdown_parser},
        .modules = &.{"markdownz"},
        .io = .none,
    },
    .checks = .{
        .imports = &.{.app},
        .modules = &.{ "uim", "gitdesk_machine", "gitdesk_layers" },
        .io = .none,
        .refused = &outside_the_checks,
    },
    .executors = .{
        .imports = &.{.executors},
        // The file watcher (docs/adr/index.md#0136), what the askpass helper and the executors
        // say to each other (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md), and the
        // library of issues and what turns them into the machine's types
        // (docs/adr/0286-issues-are-an-area-of-the-window.md), and the tokeniser of a diff's
        // colours with the grammars the build ships
        // (docs/adr/0288-the-diff-is-coloured-by-its-language.md).
        .modules = &.{
            "uim",    "gitdesk_machine", "nightwatch",     "gitdesk_askpass",
            "issuez", "gitdesk_issues",  "gitdesk_syntax", "gitdesk_grammars",
        },
        .io = .any,
        .refused = &outside_executors,
    },
    // The machine's types, for `SyntaxScope`. Oniguruma's functions are `extern`, which a layer
    // without IO may not call, and the grammars of a language are shared by the executors'
    // threads.
    .syntax = .{
        .imports = &.{.syntax},
        .modules = &.{"gitdesk_machine"},
        .io = .threads,
        .refused = &.{"gitdesk_machine.M"},
    },
    .issue_types = .{
        .imports = &.{.issue_types},
        .modules = &.{ "gitdesk_machine", "issuez" },
        .io = .none,
    },
    .core = .{
        .imports = &.{.executors},
        // The build it is made from, which the first line of a log names
        // (docs/adr/0281-a-log-names-the-build-it-was-recorded-on.md).
        .modules = &.{ "uim", "gitdesk_machine", "gitdesk_app", "gitdesk_build" },
        .io = .any,
        .refused = &.{ "uim.sim", "uim.layers" },
    },
    // Its variables and its argument are how git hands it the question
    // (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md).
    .askpass = .{ .imports = &.{}, .io = .any, .reads_process = true },
    // The root file of a program, which asks the library to count what an app core states is
    // sometimes so (`uim.Options`).
    .library = .{
        .imports = &.{.library},
        .modules = &.{ "uim", "machine", "root" },
        .io = .any,
        .reads_process = true,
    },
    // Its build's options, and what its program and its test import.
    .watcher = .{
        .imports = &.{.watcher},
        .modules = &.{ "nightwatch", "build_options", "main" },
        .io = .any,
        .reads_process = true,
    },
    // Its version, which its build hands it.
    .issues = .{
        .imports = &.{.issues},
        .modules = &.{ "issuez", "version" },
        .io = .any,
        .reads_process = true,
    },
};

/// The library, whose types the check by type knows by their path, so that a
/// refused path of `uim` is found by type.
pub const library = [_]uim.layers.Module{.{ .name = "uim", .root = uim }};

// ---- a text of no language ----
//
// The core's source holds no words outside the tables of each language, `src/words/`: the check
// of `layers_test.zig` reads every file of `src/` but the folders of `apart_from_words`, and
// reports a string literal that holds two words of letters, outside a test, but where the list
// below names it (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md, section "A text of
// no language").

/// The folders of `src/` the check doesn't read: the tables of each language, and the executors,
/// the tokeniser and the reader of Markdown, whose literals are git's, a grammar's and Markdown's.
pub const apart_from_words = [_][]const u8{ "words/", "exec/", "syntax/", "markdown/" };

/// A call whose literal arguments are no text a person reads, by its name, and why.
pub const NoLanguageCall = struct {
    name: []const u8,
    why: []const u8,
};

/// Literals of words of a file that are no text of a language, and why.
pub const NoLanguage = struct {
    /// The file, from `src/`: `app/check.zig`.
    path: []const u8,
    /// Each literal as written, quotes and all; of a literal of lines, its first line, from `\\`.
    literals: []const []const u8,
    why: []const u8,
};

pub const no_language_calls = [_]NoLanguageCall{
    .{
        .name = "invalid",
        .why = "the cause of `Input.Invalid`: a payload holds what its type can't rule out, which only a fault " ++
            "of a shell sends; the log holds it in English, as it holds git's own words",
    },
    .{ .name = "@compileError", .why = "what the compiler says of a fault of the source" },
    .{ .name = "@panic", .why = "what a fault that ends the process says" },
};

pub const no_language = [_]NoLanguage{
    .{
        .path = "app/authors.zig",
        .literals = &.{"\"the issue mentions no such person\""},
        .why = "the cause of `Input.Invalid`, as the calls of `invalid` give it",
    },
    .{
        .path = "app/check.zig",
        .literals = &.{
            "\" must not be empty\"",
            "\" must be at least 1\"",
            "\"an item of \"",
            "\"branch must be empty on no branch\"",
            "\"from must not be greater than to\"",
        },
        .why = "what a value of the machine's types holds that its type can't rule out, the cause of " ++
            "`Input.Invalid` or `Result.Invalid`: a fault of a shell or an executor, named by its field",
    },
    .{
        .path = "app/diffs.zig",
        .literals = &.{
            "\"a row of Words has no side\"",
            "\"the diff has no such row\"",
            "\"the row's text is not as long\"",
            "\"the place is inside a character\"",
            "\"the start is after the end\"",
        },
        .why = "the cause of `Input.Invalid` of a selection of the diff's text no view drew",
    },
    .{
        .path = "app/references.zig",
        .literals = &.{"\"The diff compares by words\""},
        .why = "the title of an issue its tests read, declared beside them",
    },
    .{
        .path = "app/steps/commands.zig",
        .literals = &.{"\"Initial commit\""},
        .why = "the message of the first commit of a repository GitDesk creates, which the repository keeps " ++
            "for everyone who clones it, as GitHub Desktop writes it",
    },
    .{
        .path = "app/templates.zig",
        .literals = &.{ "\\\\MIT License", "\\\\ISC License", "\\\\BSD 2-Clause License" },
        .why = "a license's text, in the words of the license, as the other licenses are their official texts",
    },
    .{
        .path = "app/texts/words.zig",
        .literals = &.{"\"a text in title case\""},
        .why = "what a test's check of English title case prints where a text is not",
    },
    .{
        .path = "types/issues.zig",
        .literals = &.{
            "\"a letter, then letters, digits and -, at most 64\"",
            "\"a mirror has no name\"",
            "\"{s} is not a mirror's name: {s}\"",
            "\"{s} is not an alias: {s}\"",
            "\"{s} names two mirrors\"",
            "\"a mirror has no address\"",
            "\"{s} is not a repository's address: like https://codeberg.org/acme/app or forgejo:host/acme/app\"",
            "\"which forge runs {s}? GitHub, Gitea or Forgejo\"",
            "\"{s} is the repository of another mirror\"",
            "\"two mirrors are the default\"",
            "\"the repository has no working tree, whose .gitissuez holds the mirrors\"",
            "\"states are lowercase letters, digits and '-'\"",
            "\"the list names no workflow state\"",
            "\"a workflow state has no name\"",
            "\"{s} is not a workflow state: {s}, a letter first\"",
            "\"a state is renamed to {s}, which the list doesn't hold\"",
            "\"{s} is named twice\"",
            "\"the repository has no working tree, whose .gitissuez holds the workflow states\"",
            "\"git's config sets issue.workflowStates, which overrides .gitissuez\"",
        },
        .why = "left: the refusals of the mirrors and the workflow states, which the executor gives as its " ++
            "cause, become words of the language with issue 3831585",
    },
    .{
        .path = "types/settings.zig",
        .literals = &.{ "\"Conventional Commits\"", "\\\\<#type#>(<#optional scope#>): <#description#>" },
        .why = "left: the template a new installation has becomes the language's with issue 3831585",
    },
};
