# git runs with the environment a terminal has

## What a person sees

**Without it.** A fetch, a pull or a push over SSH connects with the key ssh picks: the
keys of the agent first, then those `~/.ssh/config` names or ssh's own (`~/.ssh/id_rsa`,
`~/.ssh/id_ed25519`, …), the first the server takes. GitDesk started from the Finder or the
Dock has the environment macOS gives every app: `PATH` is `/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin`,
and `SSH_AUTH_SOCK` names the system's agent. What a terminal's profile sets is not in it: an
agent socket set there (1Password's, gpg-agent's, an `ssh-agent` started in `.zprofile` or
`env.nu`), `GIT_SSH_COMMAND`, `GIT_SSH` and the folders of `PATH` such as `/opt/homebrew/bin`.
A person whose profile names such an agent connects with its key in a terminal, and in GitDesk
with a file of `~/.ssh`, or is asked for its passphrase, or is refused. A person whose Git or
ssh comes from Homebrew runs that one in a terminal and the system's in GitDesk. Run from a
terminal, as `zig build run` does, GitDesk has the terminal's `PATH` and `SSH_AUTH_SOCK`, but
drops `GIT_SSH_COMMAND` and `GIT_SSH`.

**What GitHub Desktop and Tower do.** GitHub Desktop, started on macOS without a terminal (no
`PWD`), runs the person's login shell once at its start, `$SHELL -ilc` with a command that
prints the environment, and copies every variable it prints into its own environment, which
git inherits (`shellNeedsPatching` and `updateEnvironmentForProcess` of `app/src/lib/shell.ts`,
called from `app/src/main-process/main.ts` of `desktop/desktop`); the shell has five seconds.
Its ssh then runs with the agent and the config the terminal has, and GitHub Desktop adds only
its askpass program (`getSSHEnvironment` of `app/src/lib/ssh/ssh.ts`). As GitHub Desktop has
it, Tower was not looked up.

**What is decided.** As GitHub Desktop: the macOS shell, started without a terminal, asks
the person's login shell for its environment once at start, and git runs with that shell's
`PATH`, `SSH_AUTH_SOCK`, `GIT_SSH_COMMAND`, `GIT_SSH` and `GIT_SSH_VARIANT` where it sets them,
and with the app's where it doesn't or doesn't answer in five seconds. Where git takes a key
in a terminal, it takes the same in GitDesk, which is what the person expects, and the key
GitDesk shows for a repository is the one ssh takes in both.

**What it costs to undo.** The settings a shell passes change: `GitEnvironment` gets the three
variables of git's ssh, and the core puts them into git's environment as it does
`SSH_AUTH_SOCK`. Undone, a person whose profile sets them loses them again, and the field goes
from the C header of every shell.

## The code

- `GitEnvironment` (`src/types/`) has `sshCommand`, `ssh` and `sshVariant`, with the variables
  of `Git.variables` in `src/exec/git.zig`; `gd_GitEnvironment` in the header with them.
- `Bridge.swift` fills `gd_GitEnvironment` from the login shell's environment where the app was
  started without one (no `PWD`), else from `ProcessInfo.processInfo.environment`.

## Consequences

- To undo: the three fields leave `GitEnvironment` and the C header of every shell, and the
  macOS shell fills the settings from its own process alone. A person whose profile sets an
  agent's socket, `GIT_SSH_COMMAND` or `GIT_SSH` loses them in GitDesk.
- A login shell that prints on start, waits for input or is slow delays the app's start by up
  to five seconds.
- The core still reads nothing from its process: the shell passes the environment in.

## Considered options

- **A setting where the person names the agent's socket.** Refused: the person's
  `~/.ssh/config` names one with `IdentityAgent`, which GitDesk's ssh reads as the terminal's
  does, and a setting would cover neither `PATH` nor git's ssh variables.
- **The app's own environment alone.** Refused: it is what a person without the decision sees.
