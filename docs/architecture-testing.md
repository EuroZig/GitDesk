# 5. Testing

Section 5 of [GitDesk's architecture](architecture.md). The simulation is section 5.1, in
[architecture-simulation.md](architecture-simulation.md).

The levels are the library's. GitDesk's tests at each level:

## Layers and the shell's report

- Layers
  - What: The machine and the app core do no IO and use no host, C ABI or simulator; the
    executors know no app core and no runtime; only `src/core.zig` puts them together; no file
    reads the process ([ADR 0059](adr/index.md#0059)) but the askpass helper, which imports no
    file and no module of GitDesk, and the command line tool, which imports the URL it writes
    alone, `cli/url.zig`, of the layer `url`, pure, which the app core reads it with
  - Uses: the rules of each layer, in the module `gitdesk_layers` (`tools/layers.zig`), which
    `test/layers_test.zig` and the app core's test read. `test/layers_test.zig` lists the files
    at the top of `src/` and of `cli/` with their layer, reads the folders `src/machine/` and `src/types/` (the
    machine), `src/app/` (the app core), `src/exec/` (the executors), `askpass/` (the askpass
    helper) and the library's `src/` (so
    that a path through `uim` is followed into it) from a copy of their `.zig` files when it
    runs, fails on a file of `src/` with no layer, follows a path through `uim`,
    `gitdesk_machine`, `gitdesk_app`, `gitdesk_options` (the build's options, the file the
    build writes), `gitdesk_layers`, `nightwatch` (the file watcher in `third_party/`, of
    the layer `watcher`, which may do any IO), `issuez` (git-native-issuez's module, of the layer
    `issues`, which may do any IO) and `gitdesk_issues` (`src/issues.zig`, of the layer
    `issue_types`, which turns the library's issues into the machine's types for the executors
    and the fake git, and does no IO) into their root files, as the library's check
    asks of every module a layer that refuses anything imports, and checks by type what the public
    declarations of the machine hold, take and return, knowing the library's types by path. The
    app core checks its own files by type from its test: `src/app.zig` imports
    `src/app_types_test.zig`, of the layer `checks`, from its `test` declaration, and it walks
    `app.zig` and each file of `src/app/`, the private ones among them. Only a test of the layer
    `app` may import a file of `checks`
    ([ADR 0073](adr/index.md#0073),
    [ADR 0128](adr/index.md#0128),
    [ADR 0129](adr/index.md#0129),
    [ADR 0197](adr/index.md#0197))
- A text of no language
  - What: The core's source holds no words outside the tables of each language, `src/words/`
    ([ADR 0312](adr/0312-each-language-is-a-table-of-the-cores-words.md))
  - Uses: `test/layers_test.zig` tokenizes each file of `src/` but those of `src/words/`,
    `src/exec/`, `src/syntax/` and `src/markdown/`, and fails, naming the file and the line, on a
    string literal that holds two words of letters, outside a test and an argument of a call of
    `no_language_calls`, that the list `no_language` of `tools/layers.zig` doesn't name for its
    file; each entry of the list says why its literals are no text of a language, and a literal
    it names that holds no words, or a call that keeps none, fails the test too
- The macOS shell's layer
  - What: The shell only draws views and reports what the user does
    ([ADR 0229](adr/0229-what-is-the-cores-and-what-is-a-shells.md)). Five rules, on the tokens
    of each `.swift` file of `shells/macos/Sources/GitDesk/`:
    - *Wording.* A string literal a person reads is one of the platform's words, which the check
      lists by name (the standard menus and their items, Finder and the default program, the
      standard buttons, "Settings", the app's name); any other is reported. Where the literal
      stands decides: one in a log line (an argument of `print`, `NSLog`, `fatalError`,
      `LogFile.report`, `standardError.write` and the like) or where a name goes (after a label
      such as `identifier:`, `forKey:`, `systemSymbolName:` or `keyEquivalent:`, in
      `setAccessibilityIdentifier`, `NSUserInterfaceItemIdentifier` and the like, a key of a
      subscript, a side of `==` or `!=`, a `case`) is none; one where a person reads it (after
      `title:`, `message:`, `help:`, `labelWithString:` and the like, or assigned to `title`,
      `stringValue`, `toolTip` and the like) is wording where it holds a letter. Anywhere else
      it is wording where it reads as words: it holds a letter and a space, or it is one word of a
      capital and small letters, `Cancel` or `Settings…`; a name as code writes it,
      `changes.files`, `GITDESK_UI_SCRIPT`, `GitDesk`, is none.
      What an element of accessibility says of itself, a value of `accessibilityLabel`,
      `accessibilityValue` and the like or what an override of one returns, is read too
    - *The platform's words in the app's language.* A platform's word that is wording is the
      argument of `localized`, which reads it from the bundle's catalog in the language macOS
      gives the app, but the app's name; else it is reported as `unlocalized`. A test of the same
      file holds the bundle's localizations, `CFBundleLocalizations` of `shells/macos/Info.plist`,
      to the cases of the core's `Language`, each a case of the shell's switch in `Bridge.swift`,
      and the catalog of each but English, `shells/macos/Localizations/<code>.lproj`, to the
      platform's words the check lists, every one but the app's name and no other
      ([ADR 0312](adr/0312-each-language-is-a-table-of-the-cores-words.md))
    - *No text is built.* An interpolation that is no bare identifier is reported, but in a log
      line and in a literal where a name goes, such as the accessibility identifier of a row,
      `"sidebar.worktree:\(entry.path)"`. So is a literal that holds a letter beside a `+` that
      joins it (`name + "s"`), but one written as a name (`"dividers." + name`), a separator of
      `joined` that holds a letter or a mark, as a list's `", "`, which the core words in its
      language, but one written as a name (`":"`), and `String(format:)`
    - *IO.* Files, processes, the environment, the workspace and the network (`FileManager`,
      `FileHandle`, `Process`, `ProcessInfo`, `NSWorkspace`, `Bundle`, `getenv`, `Pipe`, an
      initializer that reads `contentsOf:` a file, a `write(to:)` and the like), what the app
      keeps between its runs (`UserDefaults`, the keychain), the clipboard
      (`NSPasteboard.general`; the pasteboard of a drag is the drag's own) and the open and save
      panels, only in the files the check names: `Bridge.swift`, which
      makes the core's settings from the environment, reads the language and the platform's words
      from the bundle and writes the session's log,
      `LoginShell.swift`, which asks the login shell for the environment git runs with,
      `Effects.swift`, which runs the shell's effects, `UIScript.swift`, which reads its
      script, saves snapshots and runs commands, and `Drive.swift`, which reads the commands of a
      driven session and writes its answers. `UIScript.swift` and `Drive.swift` draw nothing a
      person reads, and are checked for IO alone
    - *One action for what the person does.* A `send`, `select` or `drag` of `core` right in the
      body of a `for` loop or of a closure of `forEach` is reported: the core acts on each of what
      it holds in one action it gives them to, as `changes.files.toggleInclude` toggles each file
      selected. One in a closure the loop makes, as a menu item's, is sent when that is called

    The literals in an interpolation are checked as the others; a regular expression literal is
    one token, and holds none. What the check still reports is listed in it, by file and literal
    or name, with why: the app's icon, which `main.swift` reads from its bundle; the command
    `LoginShell.swift` has the login shell run, which no person reads; where the
    dividers and panes of a window stand and which groups of the sidebar are expanded, which
    `Controls.swift`, `Window.swift` and `Sidebar.swift` keep in the user defaults as AppKit's
    autosave keeps a split view and an outline view; and the Choose… button of a field of a
    folder, whose open panel puts the folder chosen in the field; and the co-authors taken out
    of their field at once, each its own removal. A test fails on an exception
    nothing needs any more and on a word of the platform the shell doesn't say.
    Left to review: a rule on a model's text (`==`, `hasPrefix`, `contains` on what the core
    sent), a heuristic with false alarms; and state, since what a stored property is for needs a
    reader. Not seen, as the check reads tokens and not where a value goes: a word of one letter,
    and one written as a name, `"Ok"` beside `"OK"`, where it stands nowhere a person reads and
    ends up where one does; and IO behind a closure or an object handed from another file, which
    is seen in the file it is written in
  - Uses: `test/swift_layer_test.zig` with its rules, and the tokenizer of Swift it reads,
    `test/swift_tokens.zig`, which has tests of its own: escapes, multi-line and raw strings,
    nested interpolations and comments. Each rule has a test that a violation seeded in a file
    is reported with the file and the line. The build copies the shell's `.swift` files beside
    the test, which reads them by the path `sources` gives it, as the layers test does
- What the macOS shell draws and sends: a report, not a test
  - What: `zig build shell-report` prints how many of the machine's views the shell draws and
    how many of its actions it sends, and names each it doesn't. A view is drawn where the shell
    names `GD_VIEW_<view>` or reads the kind of its model, `gd_model_as_<Model>`, as a sheet
    drawn by its kind does; an action is sent where it names `GD_ACTION_<action>` or
    `gd_send_<action>`. `UIScript.swift` and `Drive.swift`, which drive the app in the smoke test
    and in a driven session, are not read: the report and the layer's check name them once
    (`apart` of `test/shell_report.zig`).
    It fails no build and no test, whatever it finds.
    Not seen: a name the shell writes but never reaches, as in code no path runs
  - Uses: `test/shell_report.zig`, its counting, with tests of its own in `test-fast`, on the
    tokens of `test/swift_tokens.zig`; `test/shell_report_main.zig`, which reads the views and
    actions from the machine

## Machine, app core, executors, integration and the C ABI

- Machine
  - What: The machine compiles, its tables line up with its enums, the header of its ABI
    agrees with the Zig types, and the runtime, the C ABI and the simulator run it. No stack of
    views a window can hold is deeper than the machine's `max_depth` of 8: the changes with
    seven dialogs over them in a window of a repository, and a view with the error over it in
    the settings and in About
    ([ADR 0240](adr/0240-a-windows-stack-of-views-has-a-bound-the-machine-declares.md))
  - Uses: `test/gitdesk_machine_test.zig`; the library lists the stacks from the tables
    (`uim.stacks.expectBounded`), with every condition and every error taken every way, so
    the deepest is one no session of git reaches
- App core
  - What: Journeys through GitDesk's machine, with the steps of each call: "committing asks for
    `Git.ResetIndex`, then `Git.Add {paths}`, then `Git.Commit {message}`, then `Git.Status`"
  - Uses: `test/journey.zig`, which drives `uim.Runtime(M)` with no host and answers each effect
    under the step it was handed; the journeys are in `test/journey_*.zig`, one file per part of
    the app, and what several of them share is written once in `test/journey.zig`: the starts
    (`Journey.start`, `startMissing`, `showingIssues`), the rows of a list, the chrome of the main
    view and the checks of the sidebar. An answer is refused where its result is of another effect than the one the step
    waits for, and a failure where no effect ends with its error (`M.reportable`). After every
    event each window that shows a view is held to GitDesk's invariants
    (`test/gitdesk_invariants.zig`), as the simulation holds it, and to showing no `Internal` and
    no `Result.Invalid`, as its error or in its notice, but in a journey that says it expects one
    (`expects_internal`). A journey allocates on an allocator of its own (`freedTraps`), under
    which what the app core frees of 192 bytes or more, as each buffer of an arena, is unmapped,
    so that a read of it after ends the journey at the read
- Executors
  - What: The executor of each effect against real git in temporary repositories: what it
    reads, what it leaves in the repository and in the app's state, and how it fails. The reads
    (the status, the diff of a file, a page of the history) run while a command holds the lock
    of the index, and leave the index and the lock as they are
  - Uses: `test/exec_test.zig`, which calls an executor the way a host does, without one, and
    the effects of a commit one after the other as the app core asks for them
    (`test/sandbox.zig`), with the git on the `PATH` of the test process: Apple's on the
    project's Mac, and on the rented server git's release of the same version
    (`tools/cloud-run.sh`). Where two gits differ in what a test reads, such as an exit code, the test says what
    holds for both. They run under a global config that sets every key that changes what git
    prints for the executors, which read the same as without it (`test/user_config_test.zig`).
    The parsers of git's output have unit tests beside them in `src/exec/`, which need no git
    and run in `test-fast`, and so has the tokeniser of TextMate grammars in `src/syntax/`, on
    grammars written for its tests (`src/syntax/tests.zig`). `zig build test-syntax`, in
    `test-fast` too, runs it on the grammars the app ships (`test/syntax_test.zig`): each file of
    `test/syntax/` (TypeScript, C++, Markdown with blocks of code in other languages, HTML with
    its script and its style, YAML and TOML) is known by its name and tokenised, and each line's
    spans are those the tokens of vscode-textmate 9.4.1 on vscode-oniguruma make, kept beside it
    as `<file>.tokens`; the cases of the scopes are compared, since a block drops the scopes
    that map to none, and injections are applied by neither. Every grammar shipped is
    unpacked and read, and the table names the languages of common files.
    `zig build syntax-reference -Dvscode-textmate` writes the tokens in node
    (`tools/syntax_reference.js`), with only the grammars the app ships: it is run after a
    change to them or to the files, and only that build fetches vscode-textmate.
    `zig build test-git` runs the tests of `test/core_test.zig`, those against git and the fake
    git without the simulation, and `-Dtest-filter=<words>`, which may be given more than once,
    keeps those whose names hold the words: the tests of an executor a step changed, in a slot,
    `tools/slot.sh test zig build test-git -Dtest-filter=…`. A filter that matches no test fails
    the run, and names it, as one of the exploration in brief does (`test/test_filters.zig`)
- Integration
  - What: From the first start to a commit, failures, and fetch, pull and push against a bare
    repository as the remote
  - Uses: `test/host_git_test.zig`: `Host` with the real executors and the test as the shell
- C ABI
  - What: A shell reaches the changes of a real repository through the `gd_` functions
  - Uses: `test/abi_test.zig`, which calls them through the header as a C compiler reads it.
    Its shell, and that of `test/replay_test.zig`, reads on from the view shown with nothing in
    flight that answers the number its message was returned, or a later one, and passes over an
    event that answers a runner's message, such as the time `Clock.Minute` posts, whenever it
    comes ([ADR 0199](adr/index.md#0199))

## Shell: the smoke test

- Shell
  - What: The macOS app through a first session, the onboarding, a repository, a diff, a commit,
    and through the sessions after it: the views, menus and dialogs, shortcuts as keys the UI
    script posts, the help of controls, a cancelled clone, the shell's effects that open
    nothing outside the app: copying onto the clipboard, and a move to the Trash, which
    succeeds once and is refused once; and git's questions through the askpass helper of the
    bundle, each dialog answered or cancelled, with none of what was typed into a secure field
    in the session's log
    ([ADR 0252](adr/0252-git-asks-for-credentials-in-a-dialog.md))
  - Uses: `shells/macos/smoke.sh`, which drives the built app with its UI script and records
    its first session, that of the commit options and that of git's questions, run by
    `zig build smoke`, which hands it the program of `tools/http_remote.zig`: a remote over
    HTTP that wants a password, which the tests of what git asks answer with too
    (`test/remotes_that_ask.zig`); an ssh of the script's asks what OpenSSH asks and runs git's
    command on the machine. It gives the app a state and a home of its own, and
    `GIT_CONFIG_NOSYSTEM=1`, so git reads no config of the person's or the machine's
    ([ADR 0250](adr/0250-a-setting-turns-gits-system-config-off.md)). It is not part of
    `zig build test`: it needs a session of the window server, where a sheet that follows
    another shows, and leaves a folder in the user's Trash
    ([ADR 0140](adr/index.md#0140)). Its PNGs are captured from the screen with `screencapture`,
    glass and sidebar as the window server draws them. Where it gives no picture, as to a process
    that may not record the screen, such as the app in the second user's session, the window is
    taken from the window server with `CGWindowListCreateImage`, which a process may do for its
    own windows without that right, for that snapshot and each after it, since where
    `screencapture` gives none the window server gives its next picture some 2 seconds late:
    glass and sidebar with nothing behind them, and a menu's
    items, which are drawn out of the app's process into the menu's window. The SDK keeps that
    function from Swift, and the UI script finds it by its name. Where the system gives neither,
    the views draw themselves: the glass is blank, and a menu is its shape with nothing in it.
    Another app made active while it runs closes a popover or a menu the app shows, as a
    person's choice of another app does, and a command after it fails: the UI script then names
    the app and the command it was made active at, and ends the app with exit code 86, at which
    the script runs the part again from nothing, three times at most, keeping what the disturbed
    run left as `<part>.disturbed-<n>`. No part starts while
    another GitDesk of the same user runs, such as the app of another worktree: the script names
    it and fails
  - Where: in the session of a second user of the Mac, logged in by fast user switching and left
    there, so that the app takes no focus from the person at the Mac and a key they type fails
    no part. The user is `gitdesk-smoke`, a standard user the person makes once, or the one
    `-Dsmoke-user` names. Its runner, `tools/smoke-runner.sh`, is a LaunchAgent of that user,
    which `zig build smoke-runner` stages in `/Users/Shared/GitDesk/<user>` with the command
    that user runs once in its Terminal to install it. `smoke.sh --runner <folder>`, which
    `zig build smoke` runs, hands it a job in the folder's `jobs/`: the app and `http-remote`
    built here, `smoke.sh` itself, `THIRD_PARTY_NOTICES.md`, `build.zig.zon` and the parts; and a
    ticket in its `queue/`, the folder launchd starts the runner on. The runner runs the job's
    `smoke.sh` with its run in the job, and its output into the job's named pipe `output`,
    which the host prints as it comes; it leaves the run's status in the job before it closes
    the pipe, and the host moves the run into a folder of its own, which the output names, as
    `ok: <folder>` names it on this display. The job's pipe `cancel`, which the host holds open,
    ends the run where the host ends. Where the user has no session, the runner is not
    installed or not the one staged last, the runner takes no job in 30 seconds or the run
    takes longer than 7 minutes a part, the run fails at once with a status of its own and a
    line that says what to do (the top of `smoke.sh` lists them; `zig build` reports it as
    "process exited with code N"); it never falls back to this display.
    `zig build smoke -Dsmoke-display` runs the parts on this display, for a person who asks for
    it
  - Parts: the script is in named parts, a feature each, such as `split`, `hunk-controls` or
    `history`; the comment at its top says what each drives, and `shells/macos/smoke.sh --list`
    names them. `zig build smoke` runs them all, one after the other, and
    `tools/slot.sh smoke zig build smoke -- <part> …` the parts named alone, in the order named:
    the end-to-end test of a step that changes what the shell draws or reports. The smoke slot
    holds one run at a time, in the second user's session or on this display; it keeps the Mac
    awake while one runs, and for `-Dsmoke-display` alone wakes the display first and fails with
    69 behind a locked screen. A part starts
    from nothing, in a folder of its own: it builds its repository with git and the script's
    shared functions, finishes the onboarding and adds the repository in a first session, and
    sets the saved state it needs, such as the diffs' layout. So each part passes alone and in
    any order, and a whole run is each part alone. A part runs in a process group of its own,
    which is ended after it, so that what it started, a session among them, has ended before the
    next part starts. A part that fails keeps its folder and the run goes on with the next; at
    its end the run names every part that failed and the command that runs those alone, and ends
    with 1. A part disturbed by another app runs again, three times at most (above); another
    GitDesk that runs, or an interrupt, ends the run at once, naming the parts that failed before
    it. The snapshots of every part land in the run's
    folder, by the same names whichever parts run, and the script prints the time each part took.
    `snapshot <name>` writes the window as `<name>.png` and what is over it as
    `<name>.sheet.png`, `<name>.menu.png` and the like, and fails where it has no picture at
    all or a file is not written: with no window open, a menu of the menu bar is one.
    `is <id> <text>` holds a view to its whole text, for a count or a badge, which `expect` would
    find within a greater one; `drawn <id>` holds a view to what the window server draws of it,
    more than one shade in its frame, where AppKit holds a title it doesn't draw. A part finds a
    row by its name and not by its place or a count:
    `reveal <id>` scrolls the row of a table or an outline that holds the view into view, made
    first where it lies under the list's edge, `rowtext <table> <text>` scrolls to the row that
    shows a text, as an entry of the log, which has no name, and `menubarlist shortcuts.list` holds the list of
    keyboard shortcuts to the items of GitDesk's actions in the menu bar that have a key, so a row added to the sidebar
    or an item added to a menu moves no part. Each copy onto the clipboard a
    part checks is made onto a clipboard the script set to `nothing` first, so the check can't pass
    on what was there
  - Waits: the UI script waits for what it checks, never for a time. A check, such as `expect`,
    or `holds`, which runs a shell command, tries again until it holds, and a command that acts
    on a view until the view is there, enabled and not covered, a click also until no sheet and
    no popover the app closed is still closing, one the user closed until the core shows another
    view for its dismiss, and a click on a row of a table and the first
    click of a double click until one and a half times the system's double-click interval passed
    since the click before, which a table would count as one more of the same clicks, each for
    15 seconds before it fails with what it waited for. A command that acts settles before the
    next runs: the main run loop is about to wait, and the core answered it, or answered nothing
    for a tenth of a second, and runs none of the calls it began but those that ask the person or
    wait for the shell. The settling waits 2 seconds at most and goes on, the next check finding
    what came. `idle` is a check: it waits for those calls alone to end, tries again for 15 seconds and then fails. A
    snapshot is taken once two pictures in a row are the same, or after 2 seconds; it fails
    where `screencapture` writes nothing in 10 seconds, or its tries take more than 30. A shell
    command of `run` or `holds` runs beside the main thread, which looks whether it ended every
    20 ms and for as long as it takes, so the window answers while a slow one runs. A UI script
    that fails says whether the app was active and which window was key, as a click on a
    window that is not key may only make it key. A session that runs for 300 seconds, which none
    does, hangs where no check of its UI script runs: the script leaves what is in front, the
    app's processes and those it started (`hung.log`), the stacks of its threads
    (`hung.sample.log`) and the screen (`hung-screen.png`) in the part's folder, and ends it.
    A UI script the app can't read as UTF-8 ends it at once with exit code 1, and says so: the
    script names a variable in braces where a character outside ASCII follows it, which the
    bash of macOS reads as part of the name in a locale of UTF-8
  - Trace: with `GITDESK_UI_TRACE=1`, the UI script writes each command it starts to stderr,
    once, with the seconds since the app started (`ui trace: 1.52 s: click welcome.finish`),
    and a timer of its own, off the main thread, names a command it has been at for 30
    seconds, and again every 30, with what is to run its next step and whether what a command
    that acts caused is settling
  - Size: the parts hold on a display of 1024 by 768 points with the Dock shown, where
    the window is 677 points tall: a part scrolls the diff to a row
    near its end before it clicks it

## Shell: a driven session

- What: the app on one sample repository (below, "Sample repositories"), used as a person uses it,
  one command at a time, by someone who sees nothing but pictures of the screen, such as a
  sub-agent that knows nothing of GitDesk. Each command is a mouse's or a keyboard's, and is
  answered with the picture after it; no command of the brief names a view, and none reads the
  window's text or its accessibility
- The brief: `tools/sample_repos/brief.md` is what a sub-agent of such a run is told, with the
  command, the folder, the number of commands a task may take and the sample's tasks in the
  places it marks. It asks for no log: the session records each command with its picture, and
  the sub-agent reports how each task ended and the numbers of its first and last picture
- Uses: `zig build drive -- <sample> <dir>`, run in the smoke slot in the background
  (`tools/slot.sh smoke zig build drive -- kettle /tmp/kettle-1`), which holds the slot for as
  long as the session runs. It hands `shells/macos/smoke.sh --drive` to the runner of the second
  user's session, as the parts are handed, with `gitdesk-sample-repos` and `gitdesk-drive`: that
  user builds the sample there (`kettle` needs `git issue` on the runner's `PATH`, which has
  `/opt/homebrew/bin`), a first session finishes the onboarding and adds it, with a state and a
  home of the run's own, and the app then starts on it with `GITDESK_UI_DRIVE`, which makes its
  UI script take its commands from a folder of the job, one at a time
  (`shells/macos/Sources/GitDesk/Drive.swift`). The commands are those of
  `zig-out/bin/gitdesk-drive <dir> <command>` (`tools/drive.zig`), run from this user's side:
  `shot`, `click X Y`, `right-click X Y`, `double-click X Y`, `drag X1 Y1 X2 Y2`,
  `scroll X Y DY [DX]`, `type TEXT`, `key COMBO` and `end`; and `place ID`, which the smoke part
  alone gives and the usage does not name: it prints the point in the middle of the part in sight of the view of
  that accessibility identifier, its row scrolled into view, or of the title of the menu of that title, and takes
  no picture. Each waits for the session to take commands, acts, lets the
  app settle as a UI script's command that acts does, and prints the path of a PNG in `<dir>`,
  numbered in order: `0003-right-click.png`. `<dir>/commands.log` has a line a command: the time
  it was given, the seconds it took, the command and its picture. `end` ends the app; the sample's
  tasks are checked by `gitdesk-sample-repos check` in that user's session, and `<dir>` gets the
  run as `run/`, the check as `check.txt` and `ended`, with the status, which `end` waits for.
  A session that takes no command for 10 minutes ends so too; one that runs 3 hours is ended
- The picture: the top left of the main screen of that session, at most 1440 by 900 points, a
  pixel a point, so at a scale of 1: the app's windows where the window server has them, each as
  `CGWindowListCreateImage` takes it, with what is over them (a sheet, a popover, an open menu, a
  second window), on a plain grey, and across its top a menu bar the app draws, the app's name and
  its menus' titles. A point of a command is a pixel of the picture, from its top left. The main
  window is placed under the menu bar at the start, 1200 by 780 points at most, with room around
  it for what opens over its edges
- Events: where the app is not the active one, as after another app came forward at Open in
  Editor, a click, a scroll, a drag, a key or a text makes it active first in that session, as a
  person's click on its window or key does, and waits a moment for it: the driver does so, and
  the app never comes forward by itself. A click is the events of a mouse, posted to the app at
  the point, with the window under it as the window server would find it, which takes them as a
  hand's, and the pointer of that session moved there first, as a hand moves it, where a menu
  opened at the pointer opens: a right-click opens the context menu under it, and a click on an
  item of an open menu picks it. The second click of a double click comes 0.15 seconds after the
  first, as a hand's does, once the app drew what the first did: one at once would be sent for
  the view the first replaced, which the core refuses as stale. A drag is the events of a mouse
  too, its button down, moves to the second point and the button up, which a divider, a scroller
  or a selection of text follows; but from a row of a table that drags its rows, or a card of the
  board, which start a dragging session, it is dropped as the session drops it: a dragging
  session follows the window server's events alone, and those the app posts to itself through
  the window server reach it in no driven session. What the row carries, the selected rows
  with it where it is one of them, goes over the view under the second point that takes such a
  drag, through its methods of a drag destination, and drops there where it takes it, as at the
  button let go over it; over a view that takes none, nothing drops. A scroll is a wheel's, DY
  points down and DX to the right, handed to the view under the point as its window hands a
  wheel's: an event of a wheel the app makes names no window, and one posted to the app reaches
  no view. The picture after a command waits for two pictures in a row the same, and for the rows
  selected in the app's tables to stand still for 0.3 seconds, 2 seconds at most: a table may
  select what a click picked a moment after its picture stood still. A click on a title of the
  drawn menu bar opens a copy of that menu under it, its items enabled as the menu bar's, where a
  click picks one as in any menu, a click on its title again closes it, and a click on another
  title closes it and opens that one, once the first has closed. A key and a typed text are the
  events of a keyboard, made from the keys' codes on a US keyboard, which the key window takes; a
  character no key types is typed by its text alone. The app takes no focus and no screen from
  the person at the Mac, whose own GitDesk goes on running
- File panels: the platform's panels of a file or a folder, to open or to save (Apply Patch…,
  Save as Patch…, Export as ZIP…, a program to open a folder with, a field's Choose…), draw what
  they show in a process of the system, their content view an `NSRemoteView`: the picture holds
  such a panel as a white box, and the events the app posts to itself reach none of it. In a
  driven session each is a sheet of the app's own in its place (`DrivenPanel` of `Drive.swift`):
  the panel's title, a field with the path and its buttons, Cancel and its own, which Return
  presses, as a person types a path into the panel's Go to Folder. The field starts with the
  folder the panel opens in, else the one the app started in, which `zig build drive` makes the
  sample's, a slash, and the name a save panel proposes; a path typed that is not absolute is one
  in that folder
- Held by: the smoke part `drive`, which gives a session the commands a person gives: with
  TextEdit in front of GitDesk, it clicks the sidebar's row History, which the core's log of the
  run has as sent; it opens the menu Branch by its title, then View by its, and picks Changes
  there; it opens a branch's context menu, picks Rename…, types the new name and presses Return,
  and reads the rename back from git; and it double-clicks the renamed branch and picks Switch
  Branch in the dialog that asks of the changes, after which git has it checked out. It drags a
  commit of another branch's history onto that branch in the sidebar, after which git has it
  picked there; and it scrolls the commit's diff sideways to the end of a long line and back,
  whose pictures, once the scrollers faded, differ and then match the first; and the lines of a
  file in the area Files down and back up, whose pictures do the same. It opens Apply
  Patch… of Branch by typing its name in the open menu and Return, types the path of a patch in
  the repository after the folder the sheet starts with, and presses Return, after which git has
  the patch's commit. It finds a row and a title by `place`, and an item of a menu from where the
  menu opens. The smoke part `choose-panel` opens Add Local Repository… by ⌘O and the Choose… of
  its field, types a folder after the one its sheet starts with and presses Return, after which
  the dialog's field holds the folder, and Return again adds it. The sheet keeps itself until it
  ends, as a field's Choose… keeps nothing of it

## Watcher, replay, the order of calls and the fake git against git

- Watcher
  - What: A run of `Folder.Watch` on real working trees: a change from outside starts
    `ReadChanges` once it settled, a status read that began after it covers it, a change starts
    it once and the next change again, a file written while a read runs is read by the call that
    runs once more, git's noise starts nothing, a fetch with nothing new
    starts it in its own working tree and nothing in another, a run turned off for another
    working tree starts nothing more, the branches a linked worktree shares, and a folder that is
    no working tree ends the run
  - Uses: `test/watch_test.zig`
- Replay
  - What: A session recorded through the `gd_` functions against a real repository replays on
    the app core alone to the view it ended on, at the same revision, its refused message
    refused again and every check of its log holding, with the settings it was recorded with
    read back; one with a change from outside replays the `ReadChanges` its watcher started,
    with no watcher; a log cut off in a line replays up to it, one of another machine is
    refused with both digests, and one whose check differs stops at that message, where the
    report names the build the log was recorded on and the one that replays it, and says
    whether a change between them or a fault led it otherwise; one that names no build replays
    and says so
  - Uses: `test/replay_test.zig`, through `tools/replay.zig`, the tool
    `zig build replay -- <log file>` runs on the log of a report. The log holds the outcome of
    every effect, so the replay runs none and needs no git and no state; it makes the app
    core from the log's settings as the core does, so it can do what the recording shell could
    ([ADR 0080](adr/index.md#0080),
    [ADR 0160](adr/index.md#0160)).
    It replays the log once through, and hears from the library how each message ended
    ([ADR 0135](adr/index.md#0135)). The build is the text `tools/build_name.zig` prints at
    every build, as the module `gitdesk_build` the core, the replay, the debug window and the
    simulation import, with `Builds`, by which the replay and the debug window say how the build
    a log was recorded on stands to the one that replays it
    ([ADR 0281](adr/0281-a-log-names-the-build-it-was-recorded-on.md))
- Following a log
  - What: The session of each journey, recorded as a log in memory and followed a line at a
    time as a log that grows is followed, replays with every check of its log holding: each
    step holds the effects the journey's message handed out with their requests, each with the
    outcome and the reports of progress the journey handed back for it, and the runs it turned
    on and off; the last holds the windows, their views and the state the journey ended with
  - Uses: `test/follow_test.zig`, in the binary of the journeys of `test-fast`, which runs each
    journey again with `uim.MessageLog` as its runtime's recorder (`journey.recording`), and
    follows the log with `uim.Follow` on an app core made from the log's settings, as
    `tools/replay.zig` makes one: what the debug window shows of a running GitDesk
    ([ADR 0314](adr/0314-the-debug-tools-list-the-machine-once-and-follow-the-log.md))
- The order of calls
  - What: A call that changes a repository waits for the one before it, and a read starts
    beside it: a diff asked for while a push or a refresh runs, the newer diff beside the one it
    replaced, a page of the history during a push
  - Uses: The journeys; the runtime's order is the library's and tested there
- The fake git against git
  - What: The fake git of the simulation answers each effect as git through the executors does
    ([ADR 0159](adr/index.md#0159)): after every effect, a repository of the fake and one of git
    have the same result, or an error of the same name, and the same status, but for shas and
    the time of the last fetch
  - Uses: `test/fake_git_test.zig`, each test a difference someone thought of, and
    `test/fake_git_random_test.zig`, which takes both sides through its fixed cases, each a
    sequence the two once parted at, which runs to its end or fails, and then through the
    sequences of the seeds 0x159, 2 and 7, 300 effects each, about a minute in all. It draws each
    effect a session asks of an open repository: the changes, commits, branches, merges and
    rebases, what waits and its conflicts, the stash, tags, worktrees, the remotes added, renamed
    and removed under several names, fetch, pull
    and push, the repository's settings and git's global identity, the issues read, written,
    changed in each way the app changes one and synced with the remote, from the fake's example
    written into both, and a new repository, a clone
    or the top of a working tree in a folder beside the repository, in it or in a linked worktree
    of it, with now and then a cause that lasts begun or ended, a hook that refuses a message
    written or deleted, a rebase by the apply backend set or unset, a `git am` from a terminal,
    with `--3way` or without, and commits that conflict with the revert, reorder or merge that
    stops at them, after which it goes on while the file is conflicted. Each
    side writes the same text to a file. It compares the result as the app reads it: a diff by
    each hunk's header and whether it grows, and each line's kind, text and numbers, a page of the
    log and a comparison by their commits, the repository settings, the identity, the issues read
    and those a write or a sync of them left, each by its title and every field but its id, and
    where a repository was made, cloned or found with that repository's status. The status it compares
    is the branch and the default one, the branches, which are published, the remote, ahead and
    behind, whether a fetch was made, the remotes with who tracks each, the remotes' branches
    with their HEAD and who tracks each,
    the changes by kind, the stash and its files, what waits, at an `edit` or a patch not
    applied, the conflicts with what each side did and the conflicts their markers mark, the
    files resolved, the commits of the first
    page with their summary, merge, pushed, tags, author and description, and the worktrees,
    each with its branch and the name of its folder, which a move changes. Every
    difference fails it with the seed, the sequence and the step,
    and the steps that still part the two, written as a case. What it compares of neither side
    is named at its top, with why. The issues a repository keeps are read on both sides by one
    function, of the module `gitdesk_issues` (`src/issues.zig`), over git-native-issuez's
    `GitProcess` and its `GitSim`, and the tests compare a repository with none and one with the
    fake's example, written into both, so they hold the library's two backends alike

## What git and ssh ask

- What git and ssh ask
  - What: With `GIT_TERMINAL_PROMPT=0`, git asks the credential helpers first and the program
    `GIT_ASKPASS` names after them, once for the username and once for the password, tells the
    helpers to store what a remote took and to erase what it refused, and gives up where the
    program exits with 1; ssh, started by git with no terminal, asks the program `SSH_ASKPASS`
    names under `SSH_ASKPASS_REQUIRE=force` whether to trust a new host and for a key's
    passphrase. Each test records the exact questions
  - Uses: `test/credentials_test.zig`, with `git credential` and a remote over HTTP of the
    test's that answers 401, and `test/ssh_askpass_test.zig`, with an `sshd` of the test's on the
    loopback, run as the person who runs the test with keys made in the sandbox, which touches
    no `~/.ssh` and no agent. Its port is one free a moment before, and another where `sshd`
    says the port was taken by then; an `sshd` that ends before it listens fails the test at
    once with what it said. The two remotes are in `test/remotes_that_ask.zig`, each started
    and stopped by its test. Both are skipped on Windows, and the second where there is no
    `sshd`
- The executors that ask
  - What: With the askpass helper the build makes (`Sandbox.askThroughHelper`), a clone over
    HTTPS ends with `credentials` and goes on with one answer for both of git's questions; a
    credential helper that knows the answer leaves git asking nothing; a password the remote
    refuses ends as `Remote.Failed` with git's words; a fetch over ssh asks to trust the new
    host and then for the passphrase, and asks again for a wrong one; the answers a fetch went
    through with answer the sync of the issues of its call, which carries none on; the socket
    refuses a helper of no command and one whose command asks already; a command whose request
    says its call can't ask gets no helper, and fails with "terminal prompts disabled"; and a
    command given up, an answer cancelled and executors destroyed leave no git and no command
    waiting, and a clone no folder. Through a host, a fetch over HTTP asks in `SignInDialog`
    once, and fetches and syncs the issues with the answer (`test/host_git_test.zig`). The
    `sshd` of a test is held by a shell that kills it once its input ends, so none outlives the
    test's process, however it ends
    ([ADR 0252](adr/0252-git-asks-for-credentials-in-a-dialog.md))
  - Uses: `test/askpass_test.zig`, on the remotes of `test/remotes_that_ask.zig`, the effects of
    one call as jobs of one id. Skipped on Windows, and the tests over ssh where there is no
    `sshd`

## How a test with git runs

A test with git runs in a temporary folder outside every repository, with the app's state in a
folder of its own. Its settings give git a home and a config home in the folder, so git reads
and writes a global config of the test's and never the user's, and they set `noSystemConfig`,
so git reads no system config of the machine, such as the credential helper beside Apple's git
([ADR 0250](adr/0250-a-setting-turns-gits-system-config-off.md)). The commands the harness runs
itself have `GIT_CEILING_DIRECTORIES`, which keeps git inside the folder. The harness finds git
on the `PATH` of the test process, as a shell would, and a test is skipped if there is none. A
test of one executor runs it on the library's `TestJob(effect)`, which records the progress it
reports; the tests of fetch, pull and push read it. The tests through the C functions fill
`gd_settings`, and set nothing in the environment of the process.

The tests through a host and through the C functions (`test/host_git_test.zig`,
`test/stop_git_test.zig`, `test/abi_test.zig`, `test/replay_test.zig`) are its shell through
`test/recorder.zig`: what the host hands them on its threads is recorded under a lock, and the
test thread waits for what it looks for there until 60 seconds have passed since the wait began,
however often it is woken. The records of what was shown keep the first 1024; a wait that reads
past them fails with `error.TestRecordsPastCapacityDropped`. The tests through the C functions
start the core there, with its onboarding and the repository they add (`start`). The tests
through a host build their core with `test/core_harness.zig`: the app core, its runtime and a
host with the executors of the sandbox, whose events the test's own type records, and the log of
the session where the test asks for it.

## The slots

`tools/slot.sh test|smoke <command>` runs a suite, the fast tests, the tests against git, the
smoke test or a part of it in a slot shared by every worktree of this Mac: two for `test`, one
for `smoke`. Each run is a line of `~/Library/Caches/GitDesk/slots.tsv`, with tabs between: when
it was asked for, the kind, the seconds it waited and ran, its status, its folder, its command,
and the file that keeps what it printed. The command writes its output and its errors to files,
which the script passes on to the caller as the run goes, each where it would have gone, and
into the run's file in `runs/` beside the log: the file of a run that ends with 0 or gets no slot
is removed, and the newest 200 of the others are kept, so that which test failed in a run that
passed again later can still be read. It holds no pipe of the command's, so that what the command
leaves running keeps no caller waiting. `tools/slot.test.sh` runs it with slots and a log of
its own in a folder of `mktemp -d`.

## The full runs: the daily simulation, the full suite and the smoke test

`zig build test-sim-daily` runs the exploration of `test/simulation_test.zig` with seeds of the
day in place of the fixed seeds 2 to 33 of `zig build test`, which stay so that the suite repeats,
and 900000 messages each in place of the suite's 2400000.
It builds the test, the library, the machine and the app core `ReleaseSafe` whatever `-Doptimize`
says, as the app ships ([ADR 0242](adr/0242-the-core-asserts-what-must-hold-where-it-holds.md))
and as `zig build test-sim` does, on the same modules, where the exploration is five to ten times
as fast as in Debug. On a rented ccx53, Linux on x86-64 with 32 cores, its test compiles in some
13 minutes with 10 GB of memory in `ReleaseSafe`, by LLVM, and in some 4 minutes in Debug, by
Zig's own backend. The seeds of a day are ten, its
number of days since 1970-01-01, in UTC, and a digit: 2026-11-23, day 20780, has 207800 to
207809, which share the four cores of GitHub's runner. The test reads the day from its clock,
and `-Ddate=2026-11-24` names another; the build
script reads no clock, as a configuration of the build is cached and would keep the seeds of the
day it was made, so the run is one with side effects, run each time. It prints its seeds first,
with the command that runs them again,
`zig build test-sim-daily -Dseeds=207800,207801,…,207809`. With other seeds than the fixed
ones a point not reached fails nothing, and the journeys don't run: the run fails on a violation
alone, and prints how many points each seed reached, in how many rounds and messages, the seeds
beside one that ended at a violation too, how many they reached together and the points they
missed. `-Dthin=N` prints the
points fewer than N of its seeds reached. It runs in a slot, as the suite does:
`tools/slot.sh test zig build test-sim-daily`.

The job of GitHub Actions `.github/workflows/daily-simulation.yml` runs it each day at 03:17
UTC, and by hand from the repository's Actions page, where `workflow_dispatch` takes a date or
seeds, passed on as `-Ddate` or `-Dseeds`. It runs on GitHub's hosted Linux runner: the
exploration needs no git, no macOS shell and no display. It installs Zig 0.17.1 and fetches
what `build.zig.zon` names, through the cache of packages (below). GitHub mails a day that
fails to the person who last changed the workflow's schedule, and a run by hand to the person
who started it. The failed job's summary says the seeds and the command that runs them again,
and its artifact `histories`, unpacked at a checkout's root, holds `zig-out/histories/` with the
history of the round that failed, and the run's log. The day is run again in a checkout of the
commit the summary names, with `-Dseeds`. The job files no issue.

The full suite, `zig build test`, runs at a milestone's end on a server rented at Hetzner
Cloud, started from a Mac: `tools/cloud-run.sh zig build test`, some 45 minutes on the
32 cores of its default type, a ccx53, with the server's setup, within the hour Hetzner bills a
server by. The binary of `test-sim`, the exploration at the suite's budget with the journeys and the sessions through a
host, is built `ReleaseSafe` whatever `-Doptimize` says, and takes the longest: 13 minutes of
compiling and 30 of running, the exploration of its 32 seeds 1740 s of them, with 39942 s of CPU
and 9966 MiB at the peak; every other test of the suite is built in Debug. Under
`-Dsanitize-thread` the binary is built `ReleaseSafe` under the
sanitizer. It runs no slot: the server runs the
command alone. The run's log names the seeds of the simulation that failed, with what each
said, and `tools/slot.sh test zig build test-sim` runs them again, as they are fixed. The
script fetches `zig-out/histories/`, the histories of the rounds that failed, into
`histories/` of its folder of output, both cleared before the command runs, so that a kept
server hands back this command's alone. The server is Linux on x86-64, so the suite runs there
on another system and another processor than a step's checks on the Mac: undefined memory a
Mac reads as zero is Debug's marker there. uim's repository runs its suite in a job of GitHub
Actions; uim takes no package. The full suite and the whole smoke test, which this Mac runs in
the second user's session (`zig build smoke`, above), are where the full runs happen: a
milestone ends when they pass for its commit of `main`, and a Mac runs a step's checks alone
(`CLAUDE.md`, "Commands").

`tools/cloud-run.sh` runs a command on such a server, `zig build test` or
`zig build test-git`: Debian 13, with git of the version this Mac's tests
pass with, built from its release and pinned in the script, Debian's git-lfs and `sshd`, so
that the tests of Git LFS and of ssh run there too. The command runs as a user that is not
root, so that the disk refuses a test what it refuses a person. A test against git gives each
repository it commits in an identity of its own: Linux makes none up from the host's name.

A server that is kept (`-k`) and forgotten is billed until it is deleted. `tools/cloud-watch.sh`
is its reaper: `reap` deletes the servers `cloud-run.sh` rented that nothing has used for two hours
(their last command and the time until which it may run are labels of the server), `list` says
when each would go, and `install` has this Mac run `reap` every 15 minutes, `remove` stops that.

The daily job fetches through `.github/actions/zig-packages`, which keeps Zig's packages
between runs in a cache of GitHub Actions: the archives of Zig's global cache, `p/`, from which
Zig unpacks a package into `zig-pkg/` without a server. Its key is the runner's platform, Zig's
version and the hash of `build.zig.zon` and `third_party/*/build.zig.zon`, which name each
package by hash. The step
restores the cache, runs `zig build --fetch` and `zig build -l`, which configures the build and
so fetches the lazy packages it takes, and where the key was not found saves the archives of the
packages the build took at once, before a test can fail. A key that changed restores the cache
of the last key of its platform, and fetches only what changed: a server is reached for a
package the cache lacks, and a server that is down fails that step then alone. The step's log
and the job's summary say whether the packages came from the cache, and which of its keys.
mlugg/setup-zig keeps the global cache too, under keys of its own, and saves it empty where it
outgrows 2 GiB; a package is the same file in both caches.

## Coverage, the brief exploration and the thread sanitizer

The coverage of `zig build test` is the exploration's and the journeys' together. Each journey
runs with a counter of the library's on its runtime (`S.Counter`, `test/journey.zig`), which
counts the points it reaches as the simulator counts those of a session, from the same messages:
every point but a change from outside that told the app core nothing, which only the fake git
makes. The exploration's test runs the journeys itself, in its own binary, before it holds the
coverage, so the points are those of the journeys of the same build and never a list another
build left. The test fails on a point but the maker's `never` that no round and no journey
reached, and names each: where it can be reached, a journey that reaches it is written. It prints
how many points the journeys alone hold, and `-Dthin=N` lists them.

`test-fast` holds the journeys to the machine's points without the exploration: the binary of the
journeys gathers the points of each as it runs, and its last test, in `test/rounds_alone.zig`,
fails on a point that no journey reached, the maker's `never` doesn't name and the list of the
points the rounds alone reach in that file doesn't hold, naming each as a Zig literal. The list
only shrinks: the fast tests fail on an entry a journey reaches, the `never` names or the machine
no longer has, and the exploration of `zig build test-sim` on one no round reached
([architecture-simulation.md](architecture-simulation.md)). A binary that holds no journey, as
that of `zig build test-sim-daily`, skips that test.

A place the exploration comes to only by a rare conjunction of choices is a script of
`test/scripts.zig`, its steps named by what they are, which the exploration goes on from beside
the places its rounds find ([architecture-simulation.md](architecture-simulation.md)). A
script that a change of the machine or of the fake git left behind fails the test of the
scripts, which names the step it can't take and what was shown instead, as a journey fails.

`zig build test-fast` runs the exploration in brief beside the machine, the app core, the
journeys, the copy of markdownz's document into the machine's and back (`src/markdown/`, whose
reading and writing markdownz's own `zig build test` tests), the layers, the executors' parsers,
the tokeniser and its comparison with vscode-textmate, the
check of the grammars' notices and the scripts: seeds 2 and 3, 25000 messages each, in Debug,
held to the invariants alone, each round in English or German by its seed
([architecture-simulation.md](architecture-simulation.md), "Payloads and invariants"), and each
script once, with the tests named in the filters of the brief exploration in `build.zig`, those of
`test/simulation_test.zig` and of the other files that run beside it, which explore nothing: each
takes one situation of the machine, such as the seeds of a day, a change from outside beside a
switch or a fetch told to stop, and checks what it must give. It takes four minutes in a slot
after a change to the machine (`tools/slot.sh test zig build test-fast`), most of them the compile
of the four binaries that hold the machine. The tests of the fake git alone and of the
recorder run with the tests against git, in `zig build test` and `test-git`: their
binary compiles the core with its executors, which would add more than half again to
`test-fast`. A violation a change brings shows in the first messages of a seed
most often; what the exploration reaches, and the points it misses, are the suite's to check,
while the journeys' points against the list of those the rounds alone reach are the fast
tests'.

`zig build test -Dsanitize-thread` builds the library, the machine, the app core, the core with
its executors and the copy of nightwatch they import, and the journeys and the tests of the
core, under the thread sanitizer, which fails a test on a data race it sees: in the random
sessions through a host with the fake git on its threads, all 128 of which run on threads in
such a build as well as on the simulator's scheduler; in the brief exploration of `test-fast`,
whose seeds run on threads of their own, each with schedulers whose fibers the sanitizer
follows, while the exploration at the suite's budget, seven times as slow under it, skips; and
in a host with the real executors and the
runs of its sources on their threads, in the integration, C ABI, watcher and replay tests. It
doesn't see into git, a process of its own, into the system's FSEvents beyond what it
intercepts of its dispatch queues, or into a shell.

## Planted faults

Planted faults hold the tests themselves. `tools/mutate.zig` changes one line of the app core,
`src/app.zig` and every file under `src/app/`, which it reads from the folder: an operator for
its opposite, a call or a value for one that means otherwise, or a statement dropped, outside
the files' own tests and their checks (assertions, invariants). `count` and `list` name its
places, and each swap that matches none, and then fail; `apply <n>` plants one, another
invocation prints the usage, and `git checkout -- src` takes it back.
`tools/mutants-run.sh <prefix> <messages> <n>...`, run through `tools/slot.sh test` in a
worktree of its own, plants each in turn and runs `zig build test-fast` on it
(`tools/mutants.sh fast`), then `zig build probe` (`tools/mutants.sh probe`) on those it let
through: the exploration of `zig build test` at <messages> a seed, with no round replayed
through its message log, which finds no fault the mutator plants, and 128 sessions through a
host (`test/mutant_probe_test.zig`). Each fault builds anew in the worktree's own `.zig-cache`,
which is emptied past 8 GB, and never in the cache a session names, which other builds use.
`results/` keeps the runs, each with a summary of the
faults no test caught. A fault no input can show marks code that is dead, which is deleted, or
an assertion, which stays.

## Sample repositories

Ten sample repositories are worked in GitDesk by someone who doesn't know it, each with five
tasks, so that where its UI is not found or is misread shows. `zig build sample-repos -- <dir>`
builds them anew in a folder outside every repository, which it refuses where git finds one
around it, and a relative path is read from the folder `zig build` runs in. Each is made by
git with fixed authors, committers and dates, and a config of the build's alone (no person's,
no system's), so that two builds give the same commits, refs and status. Its tasks are written
to `<dir>/tasks/<name>.md`, as a person would ask them, by what is to hold, never by GitDesk's
names for its controls, from easy to hard.
`zig build sample-check -- <dir>` says of each task whether it holds, by what git reads in the
repository; it holds none on the repositories as built. The checks are in the code alone, apart
from the tasks, so that who works the tasks can't read them.

- `pantry`, a small Python program: changes staged, not staged and new; a file to throw away,
  a hunk to discard and another to commit, and an older commit's message to reword
- `trailmap`, a club's website: branches that diverged, one merged, one stale, one whose merge
  conflicts; a branch deleted and one renamed, two merges, one resolved by hand, and a commit
  cherry-picked onto a release branch
- `ledger`, a Go library, with the bare repository `server/ledger.git` beside it: main behind
  and ahead of it, a branch of the remote to follow, a branch to push, the remote renamed, and
  a commit reverted and pushed
- `kitchen-notes`, recipes in Markdown with a history of eighteen commits and two tags: two
  stashes, one dropped and one applied and committed, the last commit undone keeping its
  changes, a file deleted in the history brought back, and a tag moved
- `kettle`, a TypeScript library whose issues `git issue` keeps (`git issue` must be on the
  `PATH`): an issue closed, one moved to a workflow state, one created with a label and a
  milestone, one made a sub-issue, and one closed by the commit that fixes it
- `atlas`, a command line tool in Rust whose history is tidied: the last commit amended with
  a file it left out, a change folded into an older commit as its fixup, three commits squashed,
  one moved to the top, and a branch rebased onto main
- `harbor`, a C library with the submodules `data` and `vendor/unity`, their bare repositories
  in `server/` beside it: the output of a build ignored by a committed rule, an identity of the
  repository's own, a submodule brought back to the commit recorded and one recorded at the
  commit it is at, and a fix ready on a branch of its own picked onto a release branch in a
  second worktree
- `quarry`, a Python tool with a history of fifteen commits to search: a commit found by the
  words of its message and tagged, one by its author, a file's last change undone, the commit
  that wrote a line found by its blame, and a commit a reset lost brought back from the reflog
- `meadow`, a field guide in Markdown kept with git-flow, with the bare repository
  `server/meadow-photos.git` beside it: a file's changes discarded, a rename committed, some
  lines of a file discarded, that repository cloned, and a release finished
- `beacon`, a Ruby program with the bare repository `server/beacon.git` beside it: a tag made
  and pushed, one changed file stashed alone, a photograph committed with Git LFS, a branch
  merged as one squashed commit, and a patch file applied as its commit

A clone is looked for beside the samples and in the folder the app proposes, the home's
`Documents/GitDesk`, of the `HOME` the check runs with. The submodules are cloned in the build
with git's `protocol.file.allow`, as git clones no submodule from a folder by default.

`git issue` gives an issue and a milestone a random id, which the build replaces, after each
is created, with one made from its title, so that its refs are the same in every build. The
code is `tools/sample_repos/`: `main.zig` runs git and the checks, a file a repository builds
it and holds its checks, and `tasks/` the tasks.
