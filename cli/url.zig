//! The URL of a request the command line tool sends and the app core reads, the module
//! `gitdesk_url` both import (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md):
//! `x-gitdesk://open?path=…&show=…&ref=…` or `x-gitdesk://clone?url=…`, each value
//! percent-encoded.

/// The scheme of the URLs the command line tool sends, which only the app reads: the app claims
/// it nowhere, and the tool names the app it sends it to.
pub const scheme = "x-gitdesk://";

/// What a request asks, the part of its URL between the scheme and `?`.
pub const Command = enum { open, clone };

/// A key of a request's query, each sent once: of `open`, `path`, the folder or the file, absolute;
/// `show`, what of its repository is shown; `ref`, the branch of a history or the revision of a
/// commit. Of `clone`, `url`, the URL cloned.
pub const Key = enum { path, show, ref, url };

/// What of the repository a request to open it shows, the value of `show`: `repository`, the
/// repository alone, is sent as no `show`; `blame`, the file `path` names, each of its lines beside
/// the commit that last changed it.
pub const Show = enum { repository, history, commit, blame };
