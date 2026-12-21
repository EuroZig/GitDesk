//! The words the areas of the app core's texts share, in German, of the type `../en/words.zig`
//! declares (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md). An operation in a
//! sentence is the object of a verb, in the accusative: „den Merge fortsetzen“.

pub fn de(comptime Area: type) Area {
    return .{
        .thousands = ".",
        .decimal_point = ",",
        .separator = ", ",
        .listed = "{[head]s} und {[last]s}",
        .commit_named = "{[sha]s} „{[summary]s}“",
        .quoted = "„{[text]s}“",
        .failed_because = "{[what]s}: {[cause]s}",
        .sentences = "{[first]s} {[second]s}",

        .the_merge = "den Merge",
        .merge_title = "Merge",
        .the_rebase = "den Rebase",
        .rebase_title = "Rebase",
        .the_cherry_pick = "den Cherry-Pick",
        .cherry_pick_operation_title = "Cherry-Pick",
        .the_revert_operation = "den Revert",
        .revert_title = "Revert",
        .applying_patches = "das Anwenden der Patches",
        .applying_patches_title = "Anwenden der Patches",
    };
}
