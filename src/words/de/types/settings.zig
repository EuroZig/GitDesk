//! The words in German of the cases and the fields of `types/settings.zig`, each table taking the
//! enum it words, as `../../en/types/settings.zig` says of each.

const Cases = @import("../../cases.zig").Cases;

pub fn createFailureText(comptime Kind: type) Cases(Kind) {
    return .{
        .settings = "Die Einstellungen von GitDesk konnten nicht gelesen werden.",
        .memory = "Es ist nicht genug Speicher frei, um GitDesk zu starten.",
        .threads = "GitDesk konnte die Arbeit nicht starten, die es im Hintergrund erledigt.",
        .project = "GitDesk konnte mit seinen Einstellungen nicht eingerichtet werden.",
        .routes = "GitDesk ist fehlerhaft zusammengesetzt.",
    };
}

pub fn failedText(comptime Reason: type) Cases(Reason) {
    return .{
        .internal = "Was GitDesk zeigt und was es weiß, passt nicht mehr zusammen.",
        .no_view = "GitDesk musste etwas zeigen, obwohl kein Fenster offen war.",
        .loop = "GitDesk hat sich im Kreis gedreht, ohne etwas zu zeigen.",
        .no_error_route = "GitDesk ist auf einen Fehler gestoßen, mit dem es nicht umgehen kann.",
    };
}

/// The checkbox of a prompt, under „Einen Bestätigungsdialog zeigen beim“.
pub fn promptText(comptime Prompt: type) Cases(Prompt) {
    return .{
        .removingRepositories = "Entfernen von Repositorys",
        .discardingChanges = "Verwerfen von Änderungen",
        .discardingStash = "Verwerfen des Stashs",
        .checkingOutCommit = "Auschecken eines Commits",
        .forcePushing = "Force-Push",
        .undoCommit = "Widerrufen eines Commits",
        .removingWorktrees = "Entfernen von Worktrees",
        .committingHiddenChanges = "Committen von Änderungen, die der Filter ausblendet",
    };
}

pub fn branchSwitchBehaviorText(comptime Behavior: type) Cases(Behavior) {
    return .{
        .ask = "Mich fragen, wohin die Änderungen sollen",
        .bring = "Meine Änderungen immer in den neuen Branch mitnehmen",
        .stash = "Meine Änderungen immer stashen und auf dem aktuellen Branch lassen",
    };
}

pub fn tabSizeText(comptime Size: type) Cases(Size) {
    return .{
        .one = "1",
        .two = "2",
        .three = "3",
        .four = "4 (Standard)",
        .five = "5",
        .six = "6",
        .eight = "8",
        .ten = "10",
        .twelve = "12",
    };
}

pub fn appSettingsLabel(comptime Field: type, comptime Prompt: type) Cases(Field) {
    const prompt = promptText(Prompt);
    return .{
        .editor = "Externer Editor",
        .terminal = "Terminal",
        .diffTool = "Diff-Werkzeug",
        .mergeTool = "Merge-Werkzeug",
        .name = "Name",
        .email = "E-Mail",
        .defaultBranch = "Name des Standard-Branches für neue Repositorys",
        .signCommits = sign_commits,
        .signTags = sign_tags,
        .signingKey = signing_key,
        .allowedSigners = allowed_signers,
        .tabSize = "Tabulatorbreite im Diff",
        .absoluteDates = "Absolute Datumsangaben statt relativer bevorzugen",
        .removingRepositories = prompt.removingRepositories,
        .discardingChanges = prompt.discardingChanges,
        .discardingStash = prompt.discardingStash,
        .checkingOutCommit = prompt.checkingOutCommit,
        .forcePushing = prompt.forcePushing,
        .undoCommit = prompt.undoCommit,
        .removingWorktrees = prompt.removingWorktrees,
        .committingHiddenChanges = prompt.committingHiddenChanges,
        .branchSwitchBehavior = "Wenn ich Änderungen habe und den Branch wechsle\u{a0}…",
        .templateName = "Name",
        .templateText = "Nachricht",
        .templateValue = "Werte",
        .groupName = "Name",
    };
}

pub const sign_commits = "Commits signieren";
pub const sign_tags = "Tags signieren";
pub const signing_key = "Signaturschlüssel";
pub const allowed_signers = "Datei der erlaubten Signierenden";

pub fn sidebarSectionText(comptime Section: type) Cases(Section) {
    return .{
        .issues = "Issues in der Seitenleiste einblenden",
        .milestones = "Meilensteine in der Seitenleiste einblenden",
        .reflog = "Reflog in der Seitenleiste einblenden",
        .refs = "Refs in der Seitenleiste einblenden",
    };
}

pub fn customToolLabel(comptime Field: type) Cases(Field) {
    return .{
        .name = "Name",
        .diff = "Diff-Befehl",
        .merge = "Merge-Befehl",
        .trustsExitCode = "Der Exit-Code sagt, ob der Merge gelungen ist",
    };
}

pub fn settingsPaneText(comptime Pane: type) Cases(Pane) {
    return .{
        .integrations = "Integrationen",
        .git = "Git",
        .appearance = "Darstellung",
        .prompts = "Rückfragen",
        .templates = "Vorlagen",
        .repositories = "Repositorys",
    };
}

pub fn signingFormatText(comptime Format: type) Cases(Format) {
    return .{
        .openpgp = "GPG",
        .ssh = "SSH",
    };
}
