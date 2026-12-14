//! The words of git's questions in German, of the type `../en/questions.zig` declares
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

pub fn de(comptime Area: type) Area {
    return .{
        .sign_in_to = "Bei {[host]s} anmelden",
        .sign_in = "Anmelden",
        .sign_in_token = "Je nach dem Dienst, der dein Repository hostet, musst du vielleicht ein " ++
            "Personal Access Token (PAT) als Passwort verwenden.",

        .passphrase_title = "Passphrase des SSH-Schlüssels",
        .passphrase_message = "Gib die Passphrase für den Schlüssel {[key]s} ein.",
        .passphrase_cut_message = "Gib die Passphrase für den Schlüssel {[key]s} ein",
        .unlock = "Entsperren",

        .git_asks = "Git fragt",
        .answer_ok = "OK",

        .waiting_for_answer = "Warte auf deine Antwort\u{a0}…",
    };
}
