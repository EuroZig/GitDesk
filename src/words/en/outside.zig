//! The words of what comes from outside GitDesk in English: a request of the command line tool, a
//! folder the Dock or `open` hands the app, and the link Install Command Line Tool… makes
//! (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md,
//! docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

/// The causes of a request the app core can't take, which the app's error shows.
request_unread: []const u8,
folder_not_absolute: []const u8,
no_command_line_tool: []const u8,
nothing_arrives: []const u8,

/// A branch the command line tool named that the repository `name` doesn't have, and a revision
/// it named that names no commit of it.
no_branch_in: []const u8,
no_commit_in: []const u8,
/// A commit no local branch holds, nor what is checked out.
no_branch_holds: []const u8,
/// A commit the pages of the history shown don't hold, though a branch of it does: the history
/// changed since the request was read.
not_in_history: []const u8,

/// The title of the alert Install Command Line Tool… ends with, as it installed the tool or not.
tool_installed_title: []const u8,
tool_not_installed_title: []const u8,
/// What the alert says: the link made, by its name and its folder, or what was at its place and
/// stays, a link to another or a file.
tool_installed: []const u8,
tool_link_kept: []const u8,
tool_file_kept: []const u8,

pub const en: @This() = .{
    .request_unread = "the request is none the command line tool sends",
    .folder_not_absolute = "the folder is not named by its absolute path",
    .no_command_line_tool = "GitDesk ships no command line tool",
    .nothing_arrives = "no request from outside GitDesk waits to be shown in the window",

    .no_branch_in = "There is no branch \"{[branch]s}\" in {[name]s}.",
    .no_commit_in = "There is no commit \"{[revision]s}\" in {[name]s}.",
    .no_branch_holds = "No branch holds the commit {[sha]s}.",
    .not_in_history = "The history doesn't hold the commit {[sha]s}.",

    .tool_installed_title = "Command Line Tool Installed",
    .tool_not_installed_title = "Command Line Tool Not Installed",
    .tool_installed = "The command line tool \u{201c}{[name]s}\u{201d} is installed in {[folder]s}.",
    .tool_link_kept = "{[link]s} is a link to {[target]s}, which is no GitDesk app. It is left as it is.",
    .tool_file_kept = "{[link]s} is a file GitDesk didn't make. It is left as it is.",
};
