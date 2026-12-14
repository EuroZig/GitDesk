//! The words of git's questions in English, the dialogs that ask the person for git
//! (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md,
//! docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

/// The title of the dialog that signs in to a host for git, and its button.
sign_in_to: []const u8,
sign_in: []const u8,
/// What the dialog that signs in says over its fields: GitHub Desktop's words of it
/// (`generic-git-auth.tsx`).
sign_in_token: []const u8,

/// The title of the dialog that asks for the passphrase of a key: GitHub Desktop's
/// (`ssh-key-passphrase.tsx`); what it says over its field, by the key's path, ended by a full stop
/// where the path is whole; and its button.
passphrase_title: []const u8,
passphrase_message: []const u8,
passphrase_cut_message: []const u8,
unlock: []const u8,

/// The title and the button of the dialog that shows any other question of git or ssh.
git_asks: []const u8,
answer_ok: []const u8,

/// What a call is doing while it asks the person: waiting for the answer.
waiting_for_answer: []const u8,

pub const en: @This() = .{
    .sign_in_to = "Sign in to {[host]s}",
    .sign_in = "Sign In",
    .sign_in_token = "Depending on your repository's hosting service, you might need to use a " ++
        "Personal Access Token (PAT) as your password.",

    .passphrase_title = "SSH Key Passphrase",
    .passphrase_message = "Enter the passphrase for the key {[key]s}.",
    .passphrase_cut_message = "Enter the passphrase for the key {[key]s}",
    .unlock = "Unlock",

    .git_asks = "Git Asks",
    .answer_ok = "OK",

    .waiting_for_answer = "Waiting for your answer\u{2026}",
};
