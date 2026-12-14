//! The words of the remote's button in German, of the type `../en/remote.zig` declares
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md). The remote where none is known
//! is in the dative, as the help and a failure put it after „zu“, „von“ and „auf“.

pub fn de(comptime Area: type) Area {
    return .{
        .fetching_remote = "{[remote]s} wird abgerufen",
        .fetching = "Wird abgerufen",
        .fetching_all_remotes = "Alle Remotes werden abgerufen",
        .pulling_remote = "Pull von {[remote]s}",
        .pulling = "Pull läuft",
        .pushing_to_remote = "Push zu {[remote]s}",
        .pushing_to = "Push läuft",
        .publishing_branch = "Branch wird veröffentlicht",
        .cloning_a_repository = "Repository wird geklont",
        .working = "In Arbeit",

        .add_remote_button = "Remote hinzufügen",
        .publish_branch_button = "Branch veröffentlichen",
        .push_remote = "{[remote]s} pushen",
        .push_button = "Push",
        .pull_remote = "{[remote]s} pullen",
        .pull_button = "Pull",
        .fetch_remote = "{[remote]s} abrufen",
        .fetch_button = "Abrufen",
        .force_push_remote = "Force-Push zu {[remote]s}",
        .force_push_button = "Force-Push",

        .hang_on = "Einen Moment\u{a0}…",

        .add_remote_help = "Füge die URL eines Remotes hinzu, um dieses Repository zu veröffentlichen",
        .publish_help = "Diesen Branch auf {[remote]s} veröffentlichen",
        .push_commits = .{
            .one = "{[count]d} Commit zu {[remote]s} pushen",
            .other = "{[count]d} Commits zu {[remote]s} pushen",
        },
        .push_tags = .{
            .one = "{[count]d} Tag zu {[remote]s} pushen",
            .other = "{[count]d} Tags zu {[remote]s} pushen",
        },
        .push_commits_and_tags = .{
            .one = "{[count]d} Commit und {[tags]s} zu {[remote]s} pushen",
            .other = "{[count]d} Commits und {[tags]s} zu {[remote]s} pushen",
        },
        .pull_commits = .{
            .one = "{[count]d} Commit von {[remote]s} pullen",
            .other = "{[count]d} Commits von {[remote]s} pullen",
        },
        .fetch_help = "Die neuesten Änderungen von {[remote]s} abrufen",
        .force_push_help = "Alle Änderungen auf {[remote]s} mit deinen lokalen Änderungen überschreiben",
        .the_remote = "dem Remote",
        .tag_count = .{ .one = "{[count]d} Tag", .other = "{[count]d} Tags" },
    };
}
