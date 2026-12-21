//! The words in German of the fields of the forms of `types/forms.zig` and of the cases of their
//! choices, each table taking the enum it words, as `../../en/types/forms.zig` says of each.

const Cases = @import("../../cases.zig").Cases;
const settings = @import("settings.zig");
const params = @import("params.zig");
const machine = @import("../machine.zig");

pub fn identityLabel(comptime Field: type) Cases(Field) {
    return .{
        .name = "Name",
        .email = "E-Mail",
    };
}

pub fn nameLabel(comptime Field: type) Cases(Field) {
    return .{ .name = "Name" };
}

pub fn pathLabel(comptime Field: type) Cases(Field) {
    return .{ .path = "Lokaler Pfad" };
}

pub fn cloneLabel(comptime Field: type) Cases(Field) {
    return .{
        .source = "URL",
        .path = "Lokaler Pfad",
    };
}

pub fn remoteLabel(comptime Field: type) Cases(Field) {
    return .{
        .remoteUrl = "Primäres Remote-Repository (origin)",
        .ignored = "Ignorierte Dateien",
        .gitConfig = "Git-Konfiguration",
        .name = "Name",
        .email = "E-Mail",
        .signCommits = settings.sign_commits,
        .signTags = settings.sign_tags,
        .signingKey = settings.signing_key,
        .allowedSigners = settings.allowed_signers,
        .sshKey = "SSH-Schlüssel",
    };
}

pub fn newRemoteLabel(comptime Field: type) Cases(Field) {
    return .{
        .name = "Name",
        .url = "URL",
    };
}

pub fn gitFlowLabel(comptime Field: type) Cases(Field) {
    return .{
        .production = "Produktions-Branch",
        .development = "Entwicklungs-Branch",
        .feature = "Präfix für Features",
        .bugfix = "Präfix für Bugfixes",
        .release = "Präfix für Releases",
        .hotfix = "Präfix für Hotfixes",
        .versionTag = "Präfix für Versions-Tags",
    };
}

pub fn gitFlowFinishLabel(comptime Field: type) Cases(Field) {
    return .{
        .tagName = "Name des Tags",
        .tagMessage = "Nachricht des Tags",
        .deleteBranch = "Den Branch löschen",
    };
}

pub fn submoduleLabel(comptime Field: type) Cases(Field) {
    return .{
        .url = "URL",
        .path = "Pfad",
    };
}

pub fn urlLabel(comptime Field: type) Cases(Field) {
    return .{ .url = "URL" };
}

pub fn gitConfigScopeText(comptime Scope: type) Cases(Scope) {
    return .{
        .global = "Meine globale Git-Konfiguration verwenden",
        .local = "Eine lokale Git-Konfiguration verwenden",
    };
}

pub fn aliasLabel(comptime Field: type) Cases(Field) {
    return .{ .alias = "Alias" };
}

pub fn newIssueLabel(comptime Field: type) Cases(Field) {
    return .{
        .title = "Titel",
        .description = "Beschreibung",
        .labels = "Labels",
        .newLabels = "Neue Labels",
        .refs = machine.issue_refs,
        .milestone = "Meilenstein",
        .parent = "Übergeordnet",
        .blockedBy = "Blockiert durch",
        .refsSearch = machine.issue_refs,
        .parentSearch = "Übergeordnet",
        .blockedBySearch = "Blockiert durch",
    };
}

pub fn newIssuePlaceholder(comptime Field: type) Cases(Field) {
    return .{
        .title = "",
        .description = "",
        .labels = "",
        .newLabels = "",
        .refs = "",
        .milestone = "",
        .parent = "",
        .blockedBy = "",
        .refsSearch = search_ref_placeholder,
        .parentSearch = search_issue_placeholder,
        .blockedBySearch = search_issue_placeholder,
    };
}

pub fn issueLabel(comptime Field: type) Cases(Field) {
    return .{
        .title = "Titel",
        .description = "Beschreibung",
        .comment = "Kommentar",
        .refsSearch = machine.issue_refs,
        .parentSearch = "Übergeordnet",
        .blockedBySearch = "Blockiert durch",
    };
}

pub fn issuePlaceholder(comptime Field: type) Cases(Field) {
    return .{
        .title = "",
        .description = "",
        .comment = "Kommentar hinzufügen",
        .refsSearch = search_ref_placeholder,
        .parentSearch = search_issue_placeholder,
        .blockedBySearch = search_issue_placeholder,
    };
}

const search_issue_placeholder = "Nach Titel oder ID suchen";

const search_ref_placeholder = "Nach Name suchen";

pub fn editColumnsLabel(comptime Field: type) Cases(Field) {
    return .{ .columns = "Spalten" };
}

pub fn editMirrorsLabel(comptime Field: type) Cases(Field) {
    return .{ .mirrors = "Spiegel" };
}

pub fn signInLabel(comptime Field: type) Cases(Field) {
    return .{
        .username = "Benutzername",
        .password = "Passwort",
    };
}

pub fn passphraseLabel(comptime Field: type) Cases(Field) {
    return .{ .passphrase = "Passphrase" };
}

pub fn answerLabel(comptime Field: type) Cases(Field) {
    return .{ .answer = "Antwort" };
}

pub fn worktreeLabel(comptime Field: type) Cases(Field) {
    return .{
        .name = "Name des Worktrees",
        .path = "Lokaler Pfad",
        .branch = "Name des Branches",
    };
}

pub fn squashLabel(comptime Field: type) Cases(Field) {
    return .{
        .summary = "Zusammenfassung",
        .description = "Beschreibung",
    };
}

pub fn editMessageLabel(comptime Field: type) Cases(Field) {
    return .{
        .summary = "Zusammenfassung",
        .description = "Beschreibung",
    };
}

pub fn createRepositoryLabel(comptime Field: type) Cases(Field) {
    return .{
        .name = "Name",
        .path = "Lokaler Pfad",
        .description = "Beschreibung",
        .readme = "Dieses Repository mit einer README initialisieren",
        .gitIgnore = "Git Ignore",
        .license = "Lizenz",
        .year = "Jahr der Lizenz",
    };
}

pub fn gitIgnoreText(comptime GitIgnore: type) Cases(GitIgnore) {
    return .{
        .none = "Keine",
        .macOS = "macOS",
        .node = "Node",
        .python = "Python",
        .rust = "Rust",
        .zig = "Zig",
    };
}

pub fn licenseText(comptime License: type) Cases(License) {
    return .{
        .none = "Keine",
        .mit = "MIT License",
        .isc = "ISC License",
        .bsd2Clause = "BSD 2-Clause License",
        .apache2 = "Apache License 2.0",
        .gpl3 = "GNU General Public License v3.0",
        .mpl2 = "Mozilla Public License 2.0",
    };
}

pub fn rebaseLabel(comptime Field: type) Cases(Field) {
    return .{ .branch = "Basis-Branch" };
}

pub fn cherryPickLabel(comptime Field: type) Cases(Field) {
    return .{ .branch = "Ziel-Branch" };
}

pub fn mergeOrSquashText(comptime Choice: type) Cases(Choice) {
    return .{
        .merge = params.create_merge_commit,
        .squash = params.squash_and_merge,
    };
}

pub fn mergeLabel(comptime Field: type) Cases(Field) {
    return .{
        .branch = "Branch zum Mergen",
        .mergeOrSquash = "Merge-Strategie",
    };
}

pub fn pushBranchLabel(comptime Field: type) Cases(Field) {
    return .{
        .remote = "Remote",
        .branch = "Branch auf dem Remote",
        .force = "Force-Push",
    };
}
