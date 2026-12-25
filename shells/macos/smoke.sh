#!/bin/bash
# Runs GitDesk without a person, in parts, each one or more sessions of the built app:
#
#   first-session        the onboarding, the blank slate's buttons and the clone dialog one opens,
#                        the folder its clone makes named under its Local Path, adding a
#                        repository, including all files and none, the filter of the changed
#                        files by a text and by an option, the diff of a changed file with
#                        a line wider than the view, lines of it selected and copied, the menu of
#                        its text and the whole file it shows and hides again, the hint of a long
#                        summary, and a commit with a description of two lines, ended by Quit from
#                        the menu bar while the clone dialog is open; the session is recorded
#   german               the app started with German first among the person's languages: the
#                        onboarding, the blank slate, the dialog that adds a repository, the
#                        changes, the history, the app menu and the menus Edit and View, and the
#                        settings, each with no text of the core's or word of the shell's in English
#   lines              lines picked in the diff's gutter by a click, a hunk's header and a drag
#                        down and up, and committed; a line discarded from the gutter's menu
#   commit-options       an empty commit allowed in the menu of the commit options, and made; the
#                        session is recorded
#   commit-template      the commit form started from the template git's commit.template names,
#                        its comments taken out, a commit made from it, and the form started from
#                        it again
#   commit-templates     GitDesk's commit templates: two added and named in the settings' pane
#                        Templates and one removed, the menu of the button Templates under the
#                        description with git's template first, a pick that replaces the message
#                        and ⌘Z that brings it back, and Edit Templates…
#   co-authors           the field Co-Authors shown by its button beside Templates: the people of
#                        the history listed for what is typed, light and dark, one picked by Return,
#                        Escape, a name with an e-mail taken whole, the last token deleted, and a
#                        commit whose trailers name the co-authors, who stay; the field hidden again
#   placeholders         a template's placeholders drawn as pills in the settings' Message, light
#                        and dark; a pick that selects the first in the summary, Tab to the second
#                        in the description and ⇧Tab back, the first typed over, Tab to the
#                        second, typed over, ⌘Z that brings it back, and the commit of the message
#                        typed
#   placeholder-values   the values of the starter's type in the settings, dimmed until its pill is
#                        clicked, light and dark, a value added, renamed, refused, given back by
#                        Escape and dragged first; listed under its pill as a pick selects it,
#                        light and dark, and told to VoiceOver; Tab on to the next pill and ⇧Tab
#                        back, the value added clicked, one narrowed by typing and taken by Return,
#                        a pill without values clicked, and the commit of the type picked
#   split               a diff side by side, as the saved state says, a removed line beside the
#                        added one and a run of more removed lines than added, light and dark, a
#                        line of the new side left out from its gutter, and lines of the new side
#                        selected and copied
#   hunk-controls        the controls of hunks' headers and the row after the last hunk, side by
#                        side and unified, light and dark, a short gap shown whole and a hunk
#                        grown down
#   diff-settings        the diff settings: side by side, and hiding white space
#   file-marks           the changed files and the files of a commit as first drawn, one path too
#                        long for its row: the marks of their kinds in one column, and the folder
#                        cut at its head with no room before its ellipsis
#   several-files        changed files selected together by ⇧ and ⌘ with a click and by ⇧ with an
#                        arrow key, the diff area saying how many, light and dark; Space leaving
#                        out each of them and including it again; a filter that hides one of
#                        two, which leaves the other selected alone with its diff; and the menu
#                        of one of them and the menu bar acting on all: copied, ignored, left out
#                        of a commit and discarded, read back with git
#   under-popovers      the changes under a popover: Clear Filter pressed under the filter's
#                        options once they hide every file, a click on the options' button that
#                        closes them, and one click on the commit button under the diff
#                        settings, which closes them and commits
#   text-selection       part of a line of the diff's text selected and copied, a word, the
#                        characters from the middle of one line to the middle of another, a click
#                        that selects nothing; side by side, part of a line of the new side, and a
#                        drag that stays in the side it starts in
#   find                 the find bar of the diff's text: a word found by typing, the next and the
#                        previous match, and Escape, which selects the match as the core's
#                        selection; side by side, over the side that has the focus alone, light
#                        and dark
#   diff-colors          a diff of a Python file coloured by its language: keywords, strings and
#                        comments on removed, added and context lines, and the part of a line that
#                        differs in the text's colour, unified and side by side, light and dark,
#                        and in the history
#   words                a diff by words, chosen in the diff settings: the words removed and added
#                        in a changed line and a removed line break, unstruck, light and dark, text
#                        selected and copied as drawn, the gutter's menu and a click that leave out
#                        a whole change, committed, and Unified chosen again
#   images               the diff of an image that changed, side by side with its sizes, light and
#                        dark, by a swipe, one over the other and by their difference; of an image
#                        added; and of one of a commit in the history
#   diff-warnings        a diff's warnings over its rows, light and dark: a change with a
#                        bidirectional control whose line endings git converts, a file not tracked
#                        whose line endings it converts, and side by side a commit's file with the
#                        control in the history, and one with no warning
#   line-breaks          lines that hold a line separator and a lone CR, each a row of the diff
#                        drawn with a stand-in: the line after them left out from its gutter, a
#                        word of it picked in its text, and committed; in Files a line of them
#                        copied as it is
#   history         the history's pages, a merge marked, a selected commit and the way back;
#                        the window titled by the repository, wide and 800 points wide, the
#                        sidebar and the toolbar hidden and shown, and the app, Edit, View,
#                        Branch and Repository menus, the last with its keys
#   history-pages      the history's second page, a branch's after it, and another branch's
#   history-search     the history's search field: reached by Edit › Find › Find…, a message's
#                        text found past the first page, a prefix of a sha, a text nothing holds,
#                        and Escape that lists the history again
#   history-author       the history narrowed to one person's commits from a commit's menu, its
#                        bar, light and dark, with a search, a text none of theirs holds, and
#                        everyone's again by the bar's button and by View's item
#   history-graph        the graph beside the history's commits, a branch merged and another, by
#                        date and by topology, light and dark, View's options checked as they are,
#                        the graph hidden and shown, and the options kept for the next session
#   file-history        a changed file's history from its menu, its rename followed, a commit
#                        with the file's diff under its old name, searched, Show All Commits,
#                        and a file of a commit's history from the File menu, light and dark
#   commit-links        the links of a commit's message, light and dark: an issue's number of a
#                        remote on github.com, a person and an address, which the UI script
#                        answers in place of a browser, as opened and as refused, and the id of
#                        an issue of `git issue`, which selects it in the area Issues
#   history-references   the issue, the person, the file and the commit a commit's summary and
#                        description refer to drawn as chips, light and dark, with their help, and
#                        what the window knows none of as text; each chip clicked to its view, the
#                        commit's reached by Tab and followed by Return, a line copied with its
#                        chips as their words, and a paragraph that wraps in a narrow window
#   issue-commits        the commits related to an issue in its detail, light and dark: the one
#                        its Fixed-By names, marked, and one whose message names it, each selected
#                        in the history by a click, the second past the first page by a search
#   reflog               the reflog: a commit undone listed and selected with its files and a
#                        file's diff, its menu, a branch made at it, the branch reset to another
#                        entry by Commit › Reset to Entry… once that is confirmed, the Commit
#                        menu's items dimmed with no entry selected, and the Reflog hidden by
#                        View's checked item and shown again
#   files               the area Files: the tree of the last commit, a folder opened by a click,
#                        the arrow keys passing a folder, opening and entering it, a file's
#                        lines coloured beside the commits that last changed them, light and dark,
#                        two lines selected by a drag and copied, found in the find bar over them,
#                        a binary file's sentence, and
#                        the menu of a file, whose Show File History shows its history
#   blame                a file of a repository named from outside, as `gitdesk blame` names it,
#                        shown in the area Files, its blame hidden from View and shown again
#                        from the file's header, hidden from the header and shown again from
#                        View, and a click in its gutter, which shows the commit selected in the
#                        history
#   files-at-commit      View Repository at Commit from a commit's menu: its files and a file's
#                        lines and blame as they were there, under the bar that names the commit,
#                        light and dark, and Show Current Files, with nothing checked out
#   authors              the area Authors of commits by three people over some weeks and an
#                        issue assigned to a fourth: the list, a search by name, by address and
#                        one that finds no one, an author's page, its numbers and the bars of
#                        their weeks by their accessibility labels, light and dark, and the page
#                        of the person of the issue alone, without commits; a click under the last
#                        author keeps the author selected
#   refs                 the area Refs, hidden until View shows it: every ref of a repository with
#                        tags, a note, a stash, an issue and a tree, HEAD first and the others in
#                        their groups, light and dark, a group closed and opened, a search by
#                        name, by subject and one that finds none, a ref's menu copying its name
#                        and SHA, a branch's row showing its history and a tag's its commit
#   branches           the sidebar's branches in folders, their marks, their group closed and
#                        opened, a branch's history, and checkouts by a double click, the row's
#                        menu, ⇧⌘K and the Branch menu
#   branch-folders       a folder of branches opened by its triangle, its branch drawn under it and
#                        the rows after it each further down, a branch the remote lacks marked not
#                        published, light and dark
#   pinned               a branch pinned from its row's menu to the group Pinned over Branches,
#                        light and dark, its history, its pin kept across a launch and through a
#                        rename, and Unpin
#   stacked              New Branch… stacking the new branch on the one checked out, in git's
#                        config, the mark Behind parent, light and dark, and the stack kept
#                        through a rename
#   parent-branch        Parent Branch of a branch's menu and of the Branch menu: its choices,
#                        the parent checked, and a pick kept in git's config
#   restack              the bar of a branch behind its parent, light and dark, its Restack with
#                        the changes stashed, and Restack of a branch's menu, which checks out
#                        the branch checked out again
#   git-flow             Branch › Git-Flow before and after Set Up Git-Flow…, its sheet with
#                        git-flow's defaults, and Start Feature…, its sheet with the prefix
#                        before the name, which starts the branch from develop
#   git-flow-finish      Branch › Git-Flow's Finish Feature "login"… of the branch checked out,
#                        its sheet, which merges it into develop and deletes it, and Finish of a
#                        branch's menu, the box Delete the branch off
#   git-flow-release     Finish Release "1.4"…, its sheet with the tag v1.4 and a message, which
#                        merges it into main, tags it and merges the tag into develop
#   review-branches     the marks Fully merged and Stale, light and dark; Branch › Review
#                        Branches… with the merged branch picked, the warning of a branch not
#                        fully merged, nothing picked, both deleted, and a review that lists none
#   worktrees            a linked worktree in the sidebar, its group closed and opened, switching
#                        to it, renaming it while open, and back, and one added by the group's
#                        button and removed
#   submodules           the sidebar's submodules with their commits and states, light and dark,
#                        their group closed and opened; Update of a row's menu, and a double
#                        click that opens one in a window of its own
#   submodule-changes    Add Submodule from the group's button, its path checked, and Remove…
#                        of a row's menu with its confirmation
#   issues               the issues `git issue` wrote: the sidebar's count and milestones, the
#                        list with a parent closed and opened, a blocked sub-issue and the links of
#                        its detail, light and dark, the parent's fields, description and comment,
#                        a label, a milestone, the closed ones, a search that matches nothing,
#                        View › Issues by its key; an issue written in the sheet New Issue, its
#                        empty title refused, its title and description edited in place and
#                        cancelled, a label, the milestone and a blocker picked, a comment, a
#                        close and a reopen, the close a parent with an open sub-issue can't
#                        have, a description another changed meanwhile, each read back with
#                        `git issue`; the line of the issues not pushed to a local remote, Sync
#                        Issues read back from a second clone, and a title changed in both that
#                        can't be merged; and a repository with none, light and dark
#   milestone-waits     Waits For of a milestone's menu in the sidebar: the others offered, none
#                        that waits for it, a pick that makes it wait, its row's mark and help light
#                        and dark, the one it waits for checked and a pick that stops it, each read
#                        back from the milestone's ref
#   issue-refs          the branches and tags an issue is about: one the repository has none of
#                        dimmed with its help; the picker of the detail, light and dark, a branch
#                        and a tag given and the missing one taken away, none matching; New Issue's
#                        field; each read back as the window opens again
#   picker-place        a pick far down the list of a picker of several, by ↓ and Return: the row
#                        it picked still selected and in sight, and one more picked under it; opened
#                        again, on the issue and on another, at its first row and the list's top
#   issue-authors       the pop-up of the issues' authors: each address once by name, its address
#                        under it, two of one name, light and dark; an author picked, by name and
#                        by item, alone and with a label, and All Authors
#   hidden-issues        View's checked items of the sidebar's parts: the Issues hidden over a
#                        milestone's issues, with their count and milestones, the sidebar light
#                        and dark, View › Issues dimmed, kept across a launch and shown again,
#                        and the milestones hidden alone
#   issue-board          the issues as a board, from the toolbar's List | Board and from View: its
#                        columns and their counts against `git issue ls`, a column only an issue
#                        names, the cards' marks, a card selected beside its detail, the arrow keys,
#                        the search, a label and Closed picking the cards; the detail hidden from
#                        View and from the button over the board, the board across the width
#                        light and dark, and shown again by a double click on a card; many cards, a column
#                        that scrolls and more columns than fit, a narrow window, light and dark;
#                        a card dragged within its column, to another, to done work and back,
#                        against `git issue ls --sort rank`, drops refused without a line, the
#                        line of a drag held, Move to from a card's menu and Move Up and Move
#                        Down from the menu Issue and its key
#   issue-graph          the issues as a graph, from the toolbar's List | Board | Graph and from
#                        View: a blocker left of what waits for it, the sub-issues in their parent's
#                        frame, the heading over the issues no relation joins, the legend, light
#                        and dark; the commit and the person a text names shown right of it by the
#                        filter's buttons and View's items, and hidden again, light and dark; the
#                        lines as VoiceOver reads them; a card selected by a click and the arrows,
#                        light and dark, a double click showing the detail again, a commit's card
#                        showing it in the History and a person's opening their page; zoomed in,
#                        scrolled both ways; zoomed out to short ids, light and dark; View's Zoom
#                        In, Zoom Out and Actual Size and their keys stepping through the scales,
#                        from one a pinch left too, the card selected kept in view; the search
#                        and Closed narrowing it, and the core's words for none
#   issue-order         the order of the issues' list from its pull-down button and View › Sort
#                        Issues By, light and dark: by priority, then by state, the second
#                        reversed, against the rows' order; a milestone's list in the same order,
#                        its first reversed; the board's own order checked on the board; the order
#                        kept across a launch, and None taking the second away
#   issue-board-order    the board's order from the button over it and View › Sort Issues By, light
#                        and dark: by Manual a line in its column and in another; by priority a drop
#                        in its column refused with the core's words, another column ringed, no
#                        Move Up or Down; then by Manual a card reordered among its equals by a drag
#                        and by Move Down, against `git issue ls --sort rank`, refused outside them;
#                        over another column a line among its equals there, light and dark, and a
#                        ring where it has none; a card moved to another column; the list's order
#                        apart, and the board's
#                        kept across a launch
#   issue-workflow       the workflow state of the issue the list has selected: the detail's pop-up,
#                        its state checked, light and dark, closed and open, a pick read back with
#                        `git issue ls`, and Issue › Move to for it
#   issue-columns       the sheet Edit Columns, from the board's button, a column header's menu
#                        and View: a column added, a refused name with Save dimmed, a state renamed
#                        whose issue moves, rows moved by a drag, a key and a row's menu, a state
#                        with an issue removed and its note, a name edited by the keyboard alone,
#                        Tab into it, Return ending it and Return again saving, each Save against
#                        .gitissuez and `git
#                        issue ls`, Cancel writing nothing, and the command dimmed with its reason
#                        where git's config sets the states; light and dark
#   issue-mirrors       the sheet Edit Mirrors from Issue › Edit Mirrors…: the three mirrors of
#                        .gitissuez, their names, addresses and alias, the default's radio button,
#                        Cancel writing nothing; a mirror added, its name following its address,
#                        its forge picked, an alias taken refused on its row, made the default,
#                        another's alias changed, a third removed with the note on its issue, an
#                        address the executor refuses on its row, and Save writing .gitissuez as
#                        `git issue mirror` does, the issue showing its id by the new alias; light
#                        and dark; then each mirror removed till the only one left is, the sheet
#                        staying open and empty
#   sidebar-size        the sidebar at the system's small and large sizes, its icons with it
#   compare              the current branch compared with another in the history, picked from the
#                        list of the toolbar's button shown with the History alone, at the
#                        window's least width too, the list's filter, Escape and Return, the
#                        counts of the branches to compare with, its tabs, the strategies of the
#                        merge, the merge, and the comparison ended from the list; Branch ›
#                        Compare to Branch, given in the Changes, showing the History and opening
#                        the list over it in one press with the focus in its filter, which takes
#                        what is typed, and Return picking a branch
#   compare-overflow     the toolbar's button of the comparison beside a long repository's name in
#                        a window 1024 points wide, as on the smallest screen, given way to the overflow
#                        menu in a narrow window, and back as it widens; Compare to Branch there
#                        leaving the list closed
#   compare-again        the toolbar's button of the comparison drawn, its title and its chevron,
#                        each time the History is shown again: after the Changes, after a commit's
#                        menu, and from a file's menu in the Files
#   back-forward         the toolbar's Back and Forward and View's Back ⌘[ and Forward ⌘]: from the
#                        Changes to the History and the Issues, back by the toolbar and ⌘[, forward
#                        by ⌘], each dimmed where it goes nowhere and its help the place it goes
#                        to; Back enabled and Forward not, light and dark and in a narrow window
#   merge-preview       what the merge and the rebase dialogs and the comparison foresee before a
#                        merge: the files that would conflict, a clean merge, and unrelated
#                        histories, whose merge is not offered
#   settings            a confirmation turned off by its box and on again in the settings, whose
#                        panes, light and dark, change at once the editor, what a branch switch
#                        does and the default branch name for new repositories in git's global
#                        config, an email that is none not written, a change that fails to save,
#                        and the settings kept with the pane shown last
#   appearance           the settings' pane Appearance, light and dark: the diff's tab size picked,
#                        which the tabs of the diff and of a file's lines in Files take at once, and
#                        absolute dates, which the history's bylines take at once; both kept at
#                        the next start, and set back
#   new-repository      the Repository menu's items, File › Clone Repository… cancelled, the
#                        dialogs that create and add a repository opening a known one, the path
#                        carried from the one that adds to the one that creates, and a repository
#                        created with a .gitignore and a license and removed to the Trash of a
#                        disk image of its own
#   repository-settings  publishing without a remote, the remote's URL, the ignored files and a
#                        local identity
#   signing              the settings' pane Git signing commits with an SSH key of ~/.ssh picked,
#                        light and dark, git's global config written; a commit signed, its signature
#                        good in the history's details, light and dark; the repository settings
#                        turning signing off in a local config
#   ssh-key              the repository settings with no key over HTTPS, and over SSH the host and
#                        the key it connects with, light and dark, and the keys of ~/.ssh in its
#                        pop-up; a key picked and saved, read back from core.sshCommand, and SSH
#                        Agent and Config picked, which unsets it
#   tags                one of a commit's two tags deleted from its menu, the cherry-pick dialog's
#                        new branch, and amend mode entered after the warning of a force push,
#                        its box ticked, and left
#   exports              a commit's, a tag's and a branch's files exported as a ZIP and a commit
#                        saved as a patch, each to a file the UI script picks in the save panel,
#                        and the panel cancelled
#   reorder              a drag of a commit held over the history's gaps and moves by the keys to
#                        the same gaps, light and dark and in another accent color, and a move
#                        that stashes first
#   squash               commits dropped on a commit, the message the squash dialog starts with,
#                        edited, and the squash with it over a stash
#   squash-menu          the commits selected squashed from a commit's menu into it and from the
#                        menu bar's Commit into the oldest, over a stash, and Squash withheld for one
#   edit-message         an older commit's message edited from its menu over a stash, and HEAD's
#                        amended
#   fixup                the changes committed as the fixup and the squash of older commits from a
#                        commit's menu, Autosquash withheld until then, and the menu bar's
#                        Autosquash folding them in
#   completion           the list under the commit form's caret of the issues after `#`, the
#                        changed files after `\` and the commits after `c:`, closed and inserted by
#                        the keys, and the line that names those prefixes; a closing word after `#`,
#                        then the issue, which the commit closes
#   issue-completion    the list under the caret of an issue's comment, its description edited
#                        and New Issue's description, of the issues after `#`, the commits after
#                        `c:` and the files after `\`, changed or not, a path inserted in the description
#                        as a code span and saved so, and of a person after `@`, by name or by the
#                        login a `[person]` of `.gitissuez` gives, and the line by each that names
#                        the four, `@` a person's
#   issue-redraw         an issue's page drawn anew by a comment written from outside while a field
#                        is typed into, the comment and the description edited with their list
#                        open, the comment and the title with a composition, and the title edited:
#                        each field keeps the focus, its list, which Return takes, its composition,
#                        and the title the undo of its typing
#   issue-rich-text     an issue's description read and edited as rich text, light and dark: each
#                        block it knows drawn as it looks, HTML as its source and a table as its
#                        cells, a link read opened, a word made bold by ⌘B and saved, its paragraph
#                        alone written anew and read bold, the table byte for byte as it was; the
#                        paragraph style's pop-up titled in an item, a code block, a heading, a
#                        quote and over two styles; an
#                        edit after ⌘I cancelled, and `#` completed within an item of a list; a
#                        comment with a bold word and a list, read so under another,
#                        its field's placeholder and Tab in it, and New Issue's description with a
#                        heading and a task, reached by Tab and created by ⌘Return
#   code-block-paste     two lines of a code block copied and pasted into it, saved as lines of the
#                        Markdown each after a line feed
#   code-block-kind      the second of five lines of a code block made a paragraph, saved as one
#                        code block of the three lines after it, and a ⌘Z of it, saved as one of five
#   table-line-paste     a text pasted at the start of a table's line, a paragraph of its own saved
#                        and read before the table
#   replaced-undo        an undo that goes with the text it was of: ⌘Z after an issue's title and
#                        description were saved and cancelled, in a description opened after
#                        another's was edited and in a comment field a comment emptied,
#                        each leaving the text as it is, and the pick of a commit template, whose
#                        undo a commit takes, dimming Undo
#   issue-table          a table of an issue's description read as a grid, light and dark: its
#                        cells in a table view with their runs, a link of a cell opened, a table
#                        wider than the page scrolled sideways and a scroll down over one passed
#                        to the page, a selection through a table copied as rows of cells separated
#                        by tabs, a narrow window, and no table view left after an edit takes the
#                        tables away
#   issue-table-edit     a table of an issue's description edited in its grid, light and dark: a
#                        table nobody touched saved byte for byte after a paragraph was edited, and
#                        read and edited at the same widths; a cell edited, the paragraph style's
#                        pop-up Body and dimmed in it, Tab through the cells
#                        and a row added after the last, a column added from a cell's context menu
#                        and deleted there, a column centred from the Format menu, one line pasted into a
#                        cell, undo across the text and a cell, Delete that selects a table and
#                        deletes it, and Insert Table with Return and ⇧Return in its cells; the
#                        tables written anew as the core writes an edited table
#   issue-references     the issues, the person, the file and the commit an issue's description
#                        refers to drawn as chips, light and dark, in a heading, a paragraph, a list,
#                        a quote and a table's cell, and what it doesn't know as text; each chip
#                        clicked to its view and back, the person's of the description and of a
#                        comment to their page in the area Authors, the commit's reached by Tab
#                        and followed by Return, and a selection over chips copied as their words
#   patches      a `git am` stopped at patches that are not applied, skipped, and given
#                        up; one with `--3way` continued to the next patch's conflict; a rebase's
#                        `edit` stop; a stash restored over a conflict; and a rebase that applies
#                        patches stopped at commits not applied, skipped and given up, at a white
#                        space error, and at a file in the way that is not tracked
#   dialogs              the menu bar's shortcuts, the settings and About, the sidebar following
#                        git, a merge stopped on a conflict, the conflicts of its file counted
#                        as its markers are edited out, a side taken and undone, giving it
#                        up, the merge and the rebase of a branch that brings nothing, undoing a
#                        commit, a file's menu, a new branch by ⇧⌘N, deleting a branch, and
#                        publishing to a slow remote, cancelled while it runs
#   sheets-freed         Add Local Repository… and Clone Repository…, whose fields have a
#                        Choose…, and the settings, each opened and closed: `heap` counts no
#                        window of a sheet and none of the settings left
#   conflict-marks      the marks of the list of changes while a merge waits: two files
#                        conflicted, one resolved by a side taken and the other by its markers
#                        edited out
#   remote              the remote's button, menu and last fetch, a published branch rebased
#                        after the warning of a force push, its box ticked, a commit's details,
#                        files and diff, a tag made that waits for the next push, the sha and
#                        tag copied from the diff's gutter, the stash made, listed with its details,
#                        overwritten and restored, and a file in a folder
#   stash-files          a changed file stashed alone from its menu and from Branch › Stash File,
#                        over the branch's stash, and a file of the stash restored from its menu
#                        and from Branch › Restore File, the stash kept, and refused once changed;
#                        the files checked stashed from a changed file's menu, the others left;
#                        a stash made in a terminal listed above the branch's own, selected, its
#                        details, files and diff read, restored, and the branch's discarded
#   lfs                  a changed file's extension tracked with Git LFS from its menu and
#                        untracked again, Branch's items named for the file selected; with the
#                        system's search path alone, a file tracked and committed as a pointer by
#                        the app's own Git LFS, and its diff of the two sizes
#   large-files          two files over 100 MiB that Git LFS doesn't store, written sparse,
#                        listed by the question a commit of them asks, light and dark; Cancel
#                        back to the form as it was, and with one of them left out, the question
#                        of the other alone, and Commit Anyway, which commits it
#   ignore-folder       the folders that hold a changed file two folders deep, in its menu's
#                        submenu Ignore Folder, one ignored from it and one from Branch's, their
#                        files leaving the changes and their lines in .gitignore
#   diff-tools           a diff and a merge tool chosen in the settings among those installed, a
#                        changed file opened in the diff tool from its menu and from File, and a
#                        conflicted file merged in the merge tool, which the window waits for
#   custom-tools         a tool added in the sheet Custom Tools of the settings, named and given
#                        commands, chosen in the pop-up and a changed file opened in it
#   remote-branches      the remote's branches in the sidebar: marks, a fetch, a branch's history
#                        and menu, its commit dropped on a local branch, and checkouts, one of
#                        which git refuses; a commit dragged to another window's sidebar refused
#   remotes              a remote added by the button of the sidebar's group, fetched, renamed and
#                        its URL edited from its menu, fetched again by Repository › Fetch All
#                        Remotes, and origin removed, naming the branches that track it
#   remotes-menu         Repository › Remotes: a submenu for each remote, one renamed, its URL
#                        edited and removed from the menu bar, and the item dimmed with no remote
#   push-to             Push Branch… of the Branch menu and of a branch's menu: its sheet, light
#                        and dark, a branch with no upstream pushed to a second remote under
#                        another name, its hint, and the upstream it then tracks, read back with
#                        git; a push rejected, its dialog naming the branch, and Force push
#   patch-files          Branch › Create Patch… writing the changes included to the file the UI
#                        script picks in the save panel, and Apply Patch… applying it from the file
#                        picked in the open panel, refused once applied, cancelled, and a commit's
#                        patch applied as the commit
#   copying             what the menus copy, the menus File, Branch and Commit with nothing
#                        selected and acting on what is, the help of controls, of items of the
#                        menu bar withheld and of a merge stopped on conflicts, ⌘T, ⇧⌘O and ⌘⌫,
#                        and Update from main by the menu and ⇧⌘U
#   open-with            Repository › Open With…: the program chooser cancelled, two open at once,
#                        and answered by the UI script with an application of the part's folder,
#                        which opens it
#   command-line         GitDesk › Install Command Line Tool…, linking the tool of the bundle in a
#                        folder of the part's, its alert, the tool's --version, and what the system
#                        hands the app: a commit selected in the history, the history in a
#                        linked worktree, which the window switches to, and a folder in no
#                        repository, which opens Add Local Repository with it
#   help                the Help menu: GitDesk Help and Report Issue…, whose pages of the web the
#                        UI script answers in place of a browser, as opened and as refused, from
#                        a repository's window, the settings and no window
#   shortcuts            Help › Show Keyboard Shortcuts: the window that lists the menus' items
#                        with their keys, light and dark, closed by Escape and ⌘W, and opened with
#                        no window; the keys of the issues, ⌘I, ⌘R and ⌥⌘F
#   log                  Help › Show Log: the window of the log with the start's entries alone,
#                        and after a commit, its action, call and git's command listed, the
#                        newest in view, light and dark, exported as text to the file the save
#                        panel picks, closed by Escape and ⌘W
#   behind               GitDesk behind another app's window, with a completion's list open: changes
#                        of the working tree read, and a window opened by an action that came while
#                        the other app was active, leave every window of GitDesk behind it
#   about              About from the welcome: the app's name and version, the release notes and
#                        the third-party notices over it, light and dark, and Escape closing it
#   notices              the notice of a status that can't be read, between a file's path and its
#                        diff, unified and side by side, light and dark, over the find bar, under
#                        the filter's popover and a file's menu as it comes, and left out of an
#                        error dialog whose cause is its own
#   clone-cancel         a clone a hook holds, cancelled from the overlay, and a move to the Trash
#                        the system refuses
#   accessibility        what VoiceOver is told of the marks, fields and checkboxes: the kinds of
#                        the changed files and of a commit's files, the boxes that include them,
#                        the arrow of a commit not pushed, the checkmark of the branch checked
#                        out and the toolbar's symbols; Space including and leaving out the file
#                        selected; and a merge dialog whose branch picked is deleted, with the
#                        branch's error in red under the list
#   repositories         two repositories more: the filter with a selection and a commit of a file
#                        it hides, the toolbar's repository button, light and dark, and its list
#                        with the items that add a repository, switching between them from it, and
#                        an alias given and removed
#   repository-groups    the settings' pane Repositories, light and dark: two groups made and named,
#                        a name taken refused, repositories moved in and out by their pop-ups and
#                        by a drag onto a group, held for a snapshot, a group removed; the list of
#                        repositories in sections under the groups' names and Other, the filter
#                        over them, Edit Groups…, and the groups read again after a restart
#   trust                git taking every repository for another user's: the window whose
#                        repository it refuses, light and dark, trusted by Trust Repository, and
#                        the dialog that adds one, light and dark, which offers Trust Repository
#                        while its path is the one refused, and adds it then
#   missing              the window of a repository whose folder moved, light and dark, Locate…
#                        cancelled, refused a folder of no repository and given the folder it
#                        moved to, which opens it; then its folder deleted, and Clone Again, which
#                        clones it from the URL kept with the clone's progress, and opens it
#   git-asks         git's questions through the askpass helper of the bundle, over HTTP and
#                        ssh, answered and cancelled, in a recorded session that holds none of
#                        what was typed into a secure field
#   login-shell          the app started without PWD, as from the Dock: a fetch over ssh by the
#                        GIT_SSH_COMMAND a login shell of the part's sets, which the app asked;
#                        then a login shell whose profile hangs, which the app ends
#   reopen               a click on the icon in the Dock: with the window minimized, which comes
#                        back and no other opens; with the last window closed, which opens the
#                        window of no repository
#   quit-at-start        ⌘Q twice while the start reads git's version: the app ends, having saved
#                        no windows over those saved
#   quit-waits           Quit while two windows each commit, held by a hook: the overlay of the
#                        quit, light and dark, with GitDesk's heading over a row for each commit
#                        and nothing to cancel, and the app ending once both are made
#   drive               a driven session (below) given a person's commands by gitdesk-drive, by
#                        points of its pictures, which `place` finds by the names of their rows
#                        and titles: with TextEdit in front, a row of the
#                        sidebar clicked; the menu Branch opened, then View, by their titles, and
#                        an item of View picked; a branch's context menu opened, Rename… picked
#                        from it, a name typed and Return pressed, read back from git; the branch
#                        double-clicked, which checks it out; a diff scrolled sideways and a
#                        file's lines in Files scrolled down by the wheel, and back
#   choose-panel         a driven session's Add Local Repository…: its field's Choose… opens the
#                        app's sheet in place of the system's panel, a folder typed in it is
#                        picked by Return, and the dialog adds the folder picked
#
#   smoke.sh --list                    the names of the parts, in the order of a whole run
#   smoke.sh <http-remote>                every part, in that order, on this display
#   smoke.sh <http-remote> <part> ...     the parts named, in the order named, on this display
#   smoke.sh --in <folder> <http-remote> [<part> ...]
#                                         so, with the run in the empty folder named
#   smoke.sh --runner <folder> <http-remote> [<part> ...]
#                                         so, in the session of another user, by the runner the
#                                         folder holds (below)
#   smoke.sh [--in <folder> | --runner <folder>] <http-remote> --drive <sample> [<dir>]
#                                         a driven session in place of the parts (below)
#
# The programs gitdesk-drive and gitdesk-sample-repos are beside <http-remote>, as `zig build`
# puts them.
#
# A driven session (Sources/GitDesk/Drive.swift, tools/drive.zig) is the app on the sample
# repository named, which gitdesk-sample-repos builds in the run, with the onboarding finished
# and the repository added: it takes the commands of `gitdesk-drive <dir> …` one at a time and
# answers each with a picture of the screen, until `end` or until none came for 10 minutes; then
# gitdesk-sample-repos checks the sample's tasks. <dir>, an absolute path outside every
# repository, empty or not there, gets the pictures, in order, the log of the commands, the run
# as run/, the check as check.txt, and `ended`, which holds the script's status, as it ends.
# `zig build drive -- <sample> <dir>` runs it in the session of the second user, as the parts
# run, and holds the smoke slot for as long as it runs.
#
# On this display the app takes the focus from whoever works at the Mac, and a key typed meanwhile
# fails a part. So `zig build smoke` hands the run to a second user logged in by fast user
# switching, `gitdesk-smoke` or the one `-Dsmoke-user` names, and `zig build smoke
# -Dsmoke-display` runs it here, for a person who asks for it. The
# runner is tools/smoke-runner.sh, a LaunchAgent of that user, which `zig build smoke-runner`
# stages in /Users/Shared/GitDesk/<user>, the folder named after the user, and that user installs
# once. This script hands it the app, http-remote, itself and what it reads of the repository in a
# job of the folder's jobs/, and a ticket in its queue/, which launchd starts the runner on; prints
# the run's output as it comes, from the job's pipe `output`; and moves the run, which the runner
# makes in the job, into a folder of this user's, which the output names in place of the job's,
# however the run ends: a run that was ended keeps what it left, its snapshots and hung.log too.
# The job's pipe `cancel`, open here for as long as this script runs, ends the run where it ends.
# It fails at once, with one line that says what to do, where the run can't go there:
#   67  there is no such user, or it has no session: not logged in since the Mac started
#   78  the runner is not installed, or is not the one staged last
#   76  the runner did not take the job in 30 seconds
#   70  the runner ended without the run's status
#   124 the run took longer than 7 minutes a part, or a driven session longer than 3 hours, and
#       was ended
#
# Each part is a function `part_<name>`, dashes as underscores, and starts from nothing: a folder
# of its own in the run's, with a repository, a state and a home of its own, where git, the app's
# and that of this script, finds its global config, with no system config. It builds what it
# needs with the functions below (numbers_repo, open_repo and the others), and starts the app on
# it, so it passes alone and in any order; a whole run is each part alone, one after the other.
# A part runs in a subshell and a process group of its own, which end with it. A part that fails
# keeps its folder, and the run goes on with the next; at its end the run names every part that
# failed and the command that runs those alone, and ends with 1. A part disturbed by another app
# runs again, three times at most; another GitDesk that runs, or an interrupt, ends the run at
# once (at the end). A new part is written so, and named in `parts`.
#
# The script drives the app with its UI script (Sources/GitDesk/UIScript.swift) and leaves PNGs of
# each step in the folder it prints, by the same names whichever parts run: `snapshot <name>`
# leaves the window as <name>.png and what is over it as <name>.sheet.png, <name>.menu.png and
# the like. It leaves the logs of the sessions it records there too, session.log, asking.log,
# reopen.log, quit-at-start.log, drive.log and choose-panel.log (`zig build replay -- <folder>/session.log`
# replays one). Copies land on the user's clipboard.
#
# Build first: `zig build shell`. Its argument is the program that serves a remote over HTTP
# that asks for a password, `tools/http_remote.zig`, which `zig build smoke` builds and hands it,
# with what follows `--`: `zig build smoke -- history`.
set -e
parts="first-session german lines commit-options commit-template commit-templates co-authors placeholders
placeholder-values split hunk-controls
diff-settings file-marks several-files
under-popovers text-selection find diff-colors words images diff-warnings line-breaks history history-pages
history-search
history-author
history-graph
file-history
commit-links history-references
issue-commits reflog files blame files-at-commit authors refs branches branch-folders pinned stacked
parent-branch restack git-flow git-flow-finish git-flow-release
review-branches worktrees submodules submodule-changes issues milestone-waits issue-refs picker-place
issue-authors hidden-issues
issue-board issue-graph issue-order issue-board-order issue-workflow issue-columns issue-mirrors
sidebar-size compare compare-overflow compare-again back-forward merge-preview settings appearance new-repository
repository-settings signing ssh-key tags exports reorder squash squash-menu edit-message fixup completion
issue-completion issue-redraw issue-rich-text code-block-paste code-block-kind table-line-paste replaced-undo
issue-table issue-table-edit issue-references
patches dialogs sheets-freed conflict-marks remote stash-files lfs large-files ignore-folder
diff-tools custom-tools remote-branches remotes remotes-menu push-to patch-files copying
open-with command-line help shortcuts log behind about notices clone-cancel accessibility repositories repository-groups
trust missing git-asks login-shell reopen quit-at-start quit-waits drive choose-panel"
samples="pantry trailmap ledger kitchen-notes kettle atlas harbor quarry meadow beacon"
usage() {
    echo "usage: smoke.sh --list | smoke.sh [--in <folder> | --runner <folder>] <http-remote>" \
        "[part ... | --drive <sample> [<dir>]]; the parts:" $parts "; the samples:" $samples >&2
    exit 64
}
if [ "${1:-}" = --list ]; then
    printf '%s\n' $parts
    exit 0
fi
run= runner=
case ${1:-} in
--in) [ $# -ge 2 ] || usage; run=$2; shift 2 ;;
--runner) [ $# -ge 2 ] || usage; runner=$2; shift 2 ;;
esac
[ $# -ge 1 ] || usage
app="$(cd "$(dirname "$0")" && pwd)/.build/GitDesk.app/Contents/MacOS/GitDesk"
# The bundle carries the third-party notices among its resources, as the repository has them,
# whichever parts run.
notices="$(dirname "$app")/../Resources/THIRD_PARTY_NOTICES.md"
cmp -s "$notices" "$(dirname "$0")/../../THIRD_PARTY_NOTICES.md" ||
    { echo "smoke: the bundle has no THIRD_PARTY_NOTICES.md, or another than the repository's" >&2; exit 1; }
# GitDesk's version, as build.zig.zon states it, which About shows.
version="$(sed -n 's/^    \.version = "\(.*\)",$/\1/p' "$(dirname "$0")/../../build.zig.zon")"
remote="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
shift
# The programs of a driven session, beside the remote's.
drive_client="$(dirname "$remote")/gitdesk-drive"
sample_repos="$(dirname "$remote")/gitdesk-sample-repos"
# A driven session: the sample, and the folder of its pictures, which the run in the second
# user's session has none of.
drive= drive_dir=
if [ "${1:-}" = --drive ]; then
    [ $# -ge 2 ] && [ $# -le 3 ] || usage
    drive=$2 drive_dir=${3:-}
    case " $samples " in *" $drive "*) ;; *) echo "smoke: no sample $drive" >&2 && usage ;; esac
    if [ -n "$drive_dir" ]; then
        case $drive_dir in /*) ;; *) echo "smoke: $drive_dir is not an absolute path" >&2 && exit 64 ;; esac
        mkdir -p "$drive_dir"
        if [ -n "$(ls -A "$drive_dir")" ]; then
            echo "smoke: $drive_dir is not empty: name a folder of its own for the session" >&2
            exit 64
        fi
        if top="$(git -C "$drive_dir" rev-parse --show-toplevel 2> /dev/null)"; then
            echo "smoke: $drive_dir is in the repository $top: name a folder outside it" >&2
            exit 64
        fi
    fi
    set --
fi
chosen="${*:-$parts}"
[ -z "$drive" ] || chosen=
for part in $chosen; do
    case " $(echo $parts) " in *" $part "*) ;; *) echo "smoke: no part $part" >&2 && usage ;; esac
done

# ---- the run in another user's session, by its runner (at the top) ----
if [ -n "$runner" ]; then
    user="$(basename "$runner")"
    instead="or run the parts on this display: zig build smoke -Dsmoke-display"
    if ! id -u "$user" > /dev/null 2>&1; then
        echo "smoke: there is no user $user: make it, a standard user, in System Settings › Users &" \
            "Groups, and run zig build smoke-runner; $instead" >&2
        exit 67
    fi
    if [ "$(stat -f %Su "$runner/installed.plist" 2>/dev/null)" != "$user" ] ||
        ! cmp -s "$runner/installed.plist" "$runner/runner.plist"; then
        echo "smoke: the runner in $user's session is not installed, or not the one staged last: run" \
            "zig build smoke-runner, which says how; $instead" >&2
        exit 78
    fi
    if ! pgrep -qx -U "$user" Dock; then
        echo "smoke: $user has no session: log in as $user by fast user switching, and switch back;" \
            "$instead" >&2
        exit 67
    fi
    # The job: the app, the remote and the programs beside it, this script and what it reads of the
    # repository, the parts or the driven session.
    job="$(mktemp -d "$runner/jobs/XXXXXX")"
    chmod 775 "$job"
    if [ -n "$drive" ]; then
        # The client of a driven session finds its folder in the job by this.
        [ -n "$drive_dir" ] || { echo "smoke: a driven session in $user's session needs a <dir>" >&2; exit 64; }
        back="$drive_dir/run"
        echo "$job/run/drive" > "$drive_dir/session"
    else
        back="$(cd "$(mktemp -d)" && pwd -P)"
    fi
    why="$(mktemp)"
    reader= watch= closed=
    # What is left of the job and the wait at the end, however it comes: a run that still runs,
    # ended by the cancel closed and waited for, 20 seconds at most, and the run moved into $back,
    # with what it left, whether it ended or was ended; a driven session's folder says it ended,
    # with the status.
    leave() {
        status=$?
        [ -z "$reader" ] || kill "$reader" 2> /dev/null || true
        [ -z "$watch" ] || kill -- "-$watch" 2> /dev/null || true
        exec 3>&-
        tries=0
        while [ -z "$closed" ] && [ -e "$job/taken" ] && [ ! -e "$job/status" ] && [ "$tries" -lt 200 ]; do
            tries=$((tries + 1))
            sleep 0.1
        done
        if [ -d "$job/run" ]; then
            [ -n "$drive" ] || rmdir "$back" 2> /dev/null || true
            mv "$job/run" "$back" || true
        fi
        rm -rf "$job" "$why" 2> /dev/null || true
        if [ -n "$drive" ]; then
            rm -f "$drive_dir/session"
            [ ! -f "$back/drive/check.txt" ] || cp "$back/drive/check.txt" "$drive_dir/check.txt" || true
            echo "$status" > "$drive_dir/ended"
        fi
    }
    trap leave EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    trap 'exit 129' HUP
    mkdir -p "$job/tree/shells/macos/.build"
    cp -cR "$(cd "$(dirname "$app")/../.." && pwd)" "$job/tree/shells/macos/.build/GitDesk.app"
    cp "$0" "$job/tree/shells/macos/smoke.sh"
    cp "$(dirname "$0")/../../THIRD_PARTY_NOTICES.md" "$(dirname "$0")/../../build.zig.zon" "$job/tree/"
    cp "$remote" "$job/tree/http-remote"
    cp "$drive_client" "$sample_repos" "$job/tree/"
    if [ -n "$drive" ]; then echo --drive "$drive" > "$job/parts"; else echo $chosen > "$job/parts"; fi
    [ -z "${GITDESK_UI_TRACE:-}" ] || : > "$job/trace"
    mkfifo -m 660 "$job/output" "$job/cancel"
    # Open while this script runs: its end, however it comes, ends the run.
    exec 3<> "$job/cancel"
    # The output as it comes, the job's run named as the folder it is moved into. The watch below
    # may end it while it waits to open the pipe, which says nothing then.
    sed -l "s|$job/run|$back|g" 2> /dev/null < "$job/output" 3>&- &
    reader=$!
    # The wait's bounds: the job taken in 30 seconds, and the run ended in 7 minutes a part, or a
    # driven session in 3 hours. The watch is a process group of
    # its own, which ends whole.
    bound=$((420 * $(echo $chosen | wc -w)))
    [ -z "$drive" ] || bound=10800
    set -m
    (
        sleep 30
        [ -e "$job/taken" ] || { echo untaken > "$why"; kill "$reader"; exit; }
        sleep "$bound"
        echo late > "$why"
        kill "$reader"
    ) > /dev/null 2>&1 3>&- &
    watch=$!
    set +m
    : > "$runner/queue/$(basename "$job")"
    if [ -n "$drive" ]; then
        echo "drive: the session on $drive starts in $user's session; give it commands with" \
            "zig-out/bin/gitdesk-drive $drive_dir <command>, which waits for it, and end it with" \
            "zig-out/bin/gitdesk-drive $drive_dir end; gitdesk-drive alone names the commands"
    fi
    wait "$reader" || true
    # The runner closed the output, after the status where it wrote one: the run ended.
    [ -s "$why" ] || closed=1
    case $(cat "$why") in
    untaken)
        rm -f "$runner/queue/$(basename "$job")"
        echo "smoke: the runner in $user's session did not take the job in 30 seconds: its log is" \
            "$runner/runner.log" >&2
        exit 76
        ;;
    late)
        echo "smoke: the run in $user's session took longer than $bound seconds, and was ended;" \
            "what it left is in $back" >&2
        exit 124
        ;;
    esac
    if ! status="$(cat "$job/status" 2>/dev/null)"; then
        echo "smoke: the runner in $user's session ended without the run's status: its log is" \
            "$runner/runner.log" >&2
        exit 70
    fi
    exit "$status"
fi

out="$(cd "${run:-$(mktemp -d)}" && pwd -P)"

# The folder of a part, $tmp, in the run's: the repository, the state of the app and a home of
# its own, where git, the app's and that of this script, finds its global config. git reads no
# system config, such as the credential helper beside Apple's git (ADR 0250); the global config
# names the branch a repository this script makes starts on, as the tests' does.
begin() {
    tmp="$out/$1"
    # What a run of the part that was disturbed left stays beside it, under the number of that run.
    [ "$attempt" -eq 1 ] || [ ! -d "$tmp" ] || mv "$tmp" "$tmp.disturbed-$((attempt - 1))"
    mkdir "$tmp" "$tmp/state" "$tmp/repo" "$tmp/home"
    export GITDESK_STATE_DIR="$tmp/state" HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/.config"
    export GIT_CONFIG_NOSYSTEM=1
    printf '[init]\n\tdefaultBranch = main\n' > "$tmp/home/.gitconfig"
    cd "$tmp/repo"
}

# The identity the onboarding of the first session writes into the global config.
identity() {
    git config --global user.name "Ada Lovelace"
    git config --global user.email ada@example.com
}

# The identity of the onboarding, and a repository of no commit on main in the part's folder.
empty_repo() {
    identity
    git init -q -b main .
}

# The bare repository $tmp/remote.git, origin, with the branches given pushed to it, which track it.
bare_origin() {
    git init -q --bare "$tmp/remote.git"
    git remote add origin "$tmp/remote.git"
    git push -q -u origin "$@"
}

# The repository the first session leaves: numbers.txt, with 200 spelled in the last commit, and
# new.txt, of 400 lines, not tracked. The identity is that of the onboarding.
numbers_repo() {
    empty_repo
    seq 1 400 > numbers.txt
    git add numbers.txt
    git commit -q -m "Add numbers"
    sed -i '' "s/^200\$/$(printf 'two hundred %.0s' $(seq 1 40))/" numbers.txt
    git commit -qam "Spell a number"
    seq 1 400 > new.txt
}

# numbers_repo, with a mirror of .gitissuez, github:ada/engine, on whose forge Ada, the author of
# everything, has a login by a `[person]`, committed as "Add the mirror" with the options given to
# the commit: $spelled is the commit that spelled 200, and $short its id of 7 characters.
mirrored_repo() {
    numbers_repo
    printf '[mirror "github"]\n    url = github:ada/engine\n' > .gitissuez
    printf '[person "ada"]\n    name = Ada Lovelace\n    email = ada@example.com\n    github = ada-l\n' >> .gitissuez
    git add .gitissuez
    git commit -q "$@" -m "Add the mirror"
    spelled="$(git rev-parse HEAD~1)"
    short="$(printf %.7s "$spelled")"
}

# numbers_repo, with lines.txt of 1 to 30, committed, and committed again without line 5.
lines_repo() {
    numbers_repo
    seq 1 30 > lines.txt
    git add lines.txt
    git commit -qm "Add lines"
    seq 1 30 | sed '5d' > lines.txt
    git commit -qam "Remove five"
}

# lines.txt of lines_repo changed in one hunk of two runs: 4 replaced by "four", and 12 to 14 by
# "twelve to fourteen".
change_lines() {
    { seq 1 3; echo four; seq 6 11; echo "twelve to fourteen"; seq 15 30; } > lines.txt
}

# lines_repo, with more commits than a page of the history holds over a merge, $merge: the newest
# is "Commit 60".
history_repo() {
    lines_repo
    git commit -q --allow-empty -m "Nothing changed"
    git checkout -q -b side
    git commit -q --allow-empty -m "Side"
    git checkout -q main
    git merge -q --no-ff -m "Merge side" side
    git branch -q -d side
    merge="$(git rev-parse HEAD)"
    for i in $(seq 1 60); do git commit -q --allow-empty -m "Commit $i"; done
}

# numbers_repo, with moved.txt committed on main as "Main moves", $main, and tagged v1; the
# branch feature over it, which commits new.txt and is checked out; both pushed to the bare
# repository $tmp/remote.git, origin, which they track, whose default branch is main; and two
# changes: moved.txt changed, and docs/notes.txt not tracked.
published_repo() {
    numbers_repo
    echo moved > moved.txt
    git add moved.txt
    git commit -qm "Main moves"
    git tag v1
    main="$(git rev-parse HEAD)"
    git checkout -q -b feature
    git add new.txt
    git commit -qm "Add new"
    bare_origin main feature
    # The remote's default branch, which a fetch in the app would have read.
    git remote set-head origin main > /dev/null
    echo more >> moved.txt
    mkdir docs
    echo notes > docs/notes.txt
}

# A session of the app that runs the UI script $tmp/script, with the arguments given to the app.
# The variables set before it at a call reach the app: `GITDESK_RECORD="$out/a.log" session`.
# A session that runs longer than $hung seconds, which none does, hangs where its UI script would
# have failed: `hung` ends it, and leaves what shows why in the part's folder. It returns the
# app's exit code, after the watch ended, and sets no trap: a part cleans up in an EXIT trap of
# its own, which runs however the part ends.
hung=300
session() {
    # This shell, the app's parent, which a part's subshell is: the parent of the sh that takes the
    # place of the command substitution's subshell (the bash of macOS has no $BASHPID).
    shell=$(exec sh -c 'echo $PPID')
    hung "$shell" &
    watch=$!
    local session_status=0
    GITDESK_UI_SCRIPT="$tmp/script" "$app" "$@" || session_status=$?
    kill "$watch" 2> /dev/null || true
    wait "$watch" 2> /dev/null || true
    return "$session_status"
}

# After $hung seconds, the app the shell $1 runs, if it still runs: what is in front, the app's
# processes and those it started, as hung.log, the stacks of its threads, as hung.sample.log, and
# the screen, as hung-screen.png, each in the part's folder; then the app is ended, with the
# processes it started.
hung() {
    trap 'kill "$sleeping" 2> /dev/null; exit 0' TERM
    sleep "$hung" &
    sleeping=$!
    wait "$sleeping"
    pid="$(pgrep -P "$1" -x GitDesk)" || exit 0
    started() { for child in $(pgrep -P "$1"); do echo "$child"; started "$child"; done; }
    {
        echo "in front: $(lsappinfo info -only name "$(lsappinfo front)")"
        ps -o pid=,ppid=,stat=,etime=,command= -p "$(echo "$pid" $(started "$pid") | tr ' ' ,)"
    } > "$tmp/hung.log" 2>&1
    sample "$pid" 3 -file "$tmp/hung.sample.log" > /dev/null 2>&1 || true
    screencapture -x "$tmp/hung-screen.png" || true
    echo "smoke: $part: a session ran for $hung s, and was ended; $tmp/hung.log says what ran" >&2
    kill -9 "$pid" $(started "$pid")
}

# The lines of a UI script that finish the onboarding, from the global config, and add the
# repository of the part, or the one at the path $1. A script has it as `$(onboarding $long)`.
onboarding() {
    cat <<SCRIPT
expect welcome.name Ada Lovelace
click welcome.finish
wait blank.addLocal
click blank.addLocal
$(submit_path "${1:-$tmp/repo}")
wait changes.filesLabel
SCRIPT
}

# The lines of a UI script that type the path $1 into the open dialog's field and submit it, which
# closes the dialog. A script has it as `$(submit_path $tmp/other)`.
submit_path() {
    cat <<SCRIPT
type field:path $1
wait dialog.submit
click dialog.submit
gone dialog.title
SCRIPT
}

# The lines of a UI script that open a new window, of no repository, and add the repository at the
# path $1 in it by Add Local Repository… of the menu bar. A script has it as
# `$(add_in_new_window $tmp/other)`.
add_in_new_window() {
    cat <<SCRIPT
menubar menubar.window.new
wait blank.addLocal
menubar menubar.repository.addLocal.open
expect dialog.title Add Local Repository
$(submit_path "$1")
SCRIPT
}

# A session that finishes the onboarding and adds the repository of the part, or the one at the
# path $1: the app starts on it from then on.
open_repo() {
    { onboarding "$@"; echo quit; } > "$tmp/script"
    session
}

# The hook $1 of git in the folder $tmp/hooks, which holds what runs it until $tmp/go is there, 30
# seconds at most.
holding_hook() {
    mkdir "$tmp/hooks"
    printf '#!/bin/sh\nfor i in $(seq 300); do [ -e %s ] && exit 0; sleep 0.1; done\n' "$tmp/go" \
        > "$tmp/hooks/$1"
    chmod +x "$tmp/hooks/$1"
}

# The saved state shows diffs side by side, or unified.
layout() {
    case $1 in split) was=unified ;; unified) was=split ;; esac
    sed -i '' "s/\"$was\"/\"$1\"/" "$tmp/state/state.json"
    grep -q "\"$1\"" "$tmp/state/state.json"
}

# The id of the issue `git issue create` reports on its output, read from standard input; where it
# reports none, the part fails.
created() {
    set -- "$(sed -n 's/^Created issue //p')"
    [ -n "$1" ] || { echo "smoke: $part: git issue create reported no issue" >&2; return 1; }
    echo "$1"
}

# An issue named $1 that records its export to the forge $2, as `github:ada/engine`, as number $3:
# the id of the issue. A part has it in a command substitution, where `set -e` holds not, so each
# command that fails ends it.
on_forge() {
    made="$(git issue create "$1" | created)" || return
    ref="$(git for-each-ref --format='%(refname)' "refs/issues/$made*")" || return
    record="$(git commit-tree "$ref^{tree}" -p "$ref" -m "Record export #$3" -m "Provider-ID: $2#$3")" || return
    git update-ref "$ref" "$record" || return
    echo "$made"
}

# An issue with the label todo titled $3, of the author named $1 with the address $2: its id.
issue_by() { GIT_AUTHOR_NAME="$1" GIT_AUTHOR_EMAIL="$2" git issue create -l todo "$3" | created; }

# How many open issues are in the workflow state $1, as `git issue ls` lists them: the cards of its
# column.
count_in_state() { git issue ls --workflow "$1" -f oneline | wc -l | tr -d ' '; }

# The open issue $2 is in the workflow state $1.
in_state() { git issue ls --workflow "$1" -f oneline | grep -q "^$2 "; }

# The whole id of the milestone named $1 of `git issue`, which names its row of the sidebar; where
# there is none, the part fails.
milestone_id() {
    set -- "$(git issue milestone show "$1" --json | sed -n '1,3s/^  "id": "\(.*\)",$/\1/p')" "$1"
    [ -n "$1" ] || { echo "smoke: $part: there is no milestone $2" >&2; return 1; }
    echo "$1"
}

# The id of the open issue of `git issue` titled $1, a pattern of sed; where there is none, the part
# fails.
issue_id() {
    set -- "$(git issue ls -f oneline | sed -n "s/^\([0-9a-f]*\) [a-z]* $1\$/\1/p")" "$1"
    [ -n "$1" ] || { echo "smoke: $part: there is no open issue titled $2" >&2; return 1; }
    echo "$1"
}

# The text $1 holds the text $2; where it does not, the part fails, saying $3 and what the text is.
holds_text() {
    case "$1" in *"$2"*) return 0 ;; esac
    echo "smoke: $part: $3:" >&2
    printf '%s\n' "$1" >&2
    return 1
}

# Waits up to 10 seconds for the command after $1 to succeed; where it does not, the part fails,
# saying $1.
await() {
    tries=0
    until "${@:2}"; do
        tries=$((tries + 1))
        [ "$tries" -lt 100 ] || { echo "smoke: $part: $1" >&2; return 1; }
        sleep 0.1
    done
}

# A driven session of the app, as `zig build drive` starts one, recorded as $out/$1, in the
# background: `give` hands it a command of gitdesk-drive, with its folder of pictures,
# $tmp/pictures, which `ended` ends, holding the app's exit code. $driven is the subshell that runs
# it, whose processes a part ends as it ends: `trap 'pkill -P "$driven" 2> /dev/null || true' EXIT`.
driven_session() {
    mkdir "$tmp/drive" "$tmp/pictures"
    echo "$tmp/drive" > "$tmp/pictures/session"
    (
        status=0
        GITDESK_UI_DRIVE="$tmp/drive" GITDESK_RECORD="$out/$1" "$app" || status=$?
        echo "$status" > "$tmp/pictures/ended"
    ) &
    driven=$!
}
give() { "$drive_client" "$tmp/pictures" "$@"; }

# The lines of a UI script that take a snapshot of the window light, $1, and dark, $2, and leave
# it light. A script has it as `$(light_and_dark $out/a-light $out/b-dark)`.
light_and_dark() {
    echo appearance light
    echo "snapshot $1"
    echo appearance dark
    echo "snapshot $2"
    echo appearance light
}

# The lines of a UI script that take a snapshot, $2, of the pop-up menu $1 that is open, light,
# close it, and open it again for one dark, $2-dark, which they close and leave light.
popup_light_and_dark() {
    echo "snapshot $2"
    echo closemenu
    echo appearance dark
    echo "popupmenu $1"
    echo "snapshot $2-dark"
    echo closemenu
    echo appearance light
}

# The lines of a UI script that clear the clipboard, run the lines given but the last, and check
# that the clipboard holds the text of the last, as `pasteboard` reads it. A script has it as
# `$(copies "key cmd+c" '199\n200')`.
copies() {
    echo "run printf nothing | pbcopy"
    printf '%s\n' "${@:1:$#-1}" "pasteboard ${!#}"
}

# copies, where the clipboard is the last whole: `$(copies_exactly "menubar menubar.branch.copyName" feature)`.
copies_exactly() {
    echo "run printf nothing | pbcopy"
    printf '%s\n' "${@:1:$#-1}" "holds test \"\$(pbpaste)\" = ${!#}"
}

# The lines of a UI script that answer the Switch Branch dialog that shows with Bring my changes,
# its second choice, and wait for it to close.
switch_bringing_changes() {
    cat <<'SCRIPT'
expect dialog.title Switch Branch
click choice:1
click dialog.submit
gone dialog.title
SCRIPT
}

# The lines of a UI script that answer the warning that shows of the force push that $1, Amend or
# Rebase, will require: its box ticked, which turns Settings › Prompts › Force pushing off, a
# snapshot, $2, and Begin.
force_push_warning() {
    cat <<SCRIPT
expect dialog.title $1 Will Require Force Push
expect dialog.submit Begin $1
expect dialog.dontShowAgain Do not show this message again
state dialog.dontShowAgain off
click dialog.dontShowAgain
state dialog.dontShowAgain on
snapshot $2
click dialog.submit
gone dialog.title
holds grep -Eq '"forcePushing": ?false' $tmp/state/state.json
SCRIPT
}

# The lines of a UI script that check the open issues in the workflow state $1, by their rank as
# `git issue` sorts them, are those of the ids $2, in that order.
ranked() {
    local listed="git issue ls --sort rank -f oneline --workflow $1 | cut -d' ' -f1 | xargs"
    printf '%s\n' "holds test \"\$($listed)\" = \"$2\""
}

# The lines of a UI script that select the issue $1, titled $2, in the area Issues.
open_issue() {
    echo select sidebar.issues
    echo "select issue:$1"
    echo "expect issue.title $2"
}

# A command that fails says which part it is of and what it is, as the script has it (the shell
# gives no line in a function), and where the folder of the part is; one of a command
# substitution, whose status the part tests itself, says nothing. A session that fails ends the
# app with exit code 1, after the UI script printed the command and why, and left the window as
# script.failed.png beside the script it ran, in the part's folder; an app the system killed ends
# with 137, and a session that failed after another app was made active with $disturbed.
failed() {
    local command=$2
    # The shell names a session that failed by the last command it ran, the return of `session`.
    [ "$command" != 'return "$session_status"' ] || command=session
    [ "$BASH_SUBSHELL" -gt 1 ] ||
        echo "smoke: $part: \`$command\` failed with exit code $1; the part is in $tmp" >&2
}

# ---- the first session ----
part_first_session() {
begin first-session
git init -q -b main .
seq 1 400 > numbers.txt
git add .
git -c user.name=Test -c user.email=test@example.com commit -q -m "Add numbers"
# A line longer than the diff is wide.
sed -i '' "s/^200\$/$(printf 'two hundred %.0s' $(seq 1 40))/" numbers.txt
seq 1 400 > new.txt

cat > "$tmp/script" <<SCRIPT
wait welcome.name
type welcome.name Ada Lovelace
type welcome.email ada@example.com
wait welcome.finish
snapshot $out/1-welcome
click welcome.finish
wait blank.addLocal
expect blank.create New Repository
expect blank.clone Clone Repository
wait blank.settings
expect blank.about About GitDesk…
wait blank.quit
snapshot $out/1a-blank
# With no repository, Branch › Update from Default Branch shows, disabled.
menubartitle menubar.branch.updateFromDefault Update from Default Branch
menubardisabled menubar.branch.updateFromDefault
click blank.clone
expect dialog.title Clone a Repository
wait field:source
# Under the Local Path, the core's line names the folder the clone makes, once a URL names one.
type field:path $tmp/clones
gone field:path.line
type field:source https://example.com/ada/engine.git
expect field:path.line Clones into $tmp/clones/engine
snapshot $out/1b-clone
click dialog.cancel
gone dialog.title
click blank.addLocal
wait field:path
expect dialog.title Add Local Repository
expect dialog.createRepository New Repository
type field:path $tmp/repo
wait dialog.submit
snapshot $out/2-add
click dialog.submit
rows changes.files 2
is changes.filesLabel 2 changed files
expect file:numbers.txt numbers.txt
expect diff.placeholder Select a file to see its changes
state changes.includeAll on
click changes.includeAll
state changes.includeAll off
expect commit.submit Commit to main
click changes.includeAll
state changes.includeAll on
click changes.filter
type changes.filter NUMB
rows changes.files 1
is changes.filesLabel 1 of 2 changed files
type changes.filter nothing holds this
rows changes.files 0
expect changes.filterHidesAll None of the 2 changed files matches the filter
# Clear Filter, a button, leaves the focus in the field, which shows the text the core cleared.
click changes.filter.clear
rows changes.files 2
is changes.filesLabel 2 changed files
is changes.filter
type changes.filter NUMB
rows changes.files 1
click changes.filter
key escape
rows changes.files 2
click changes.filterOptions
wait filter:2
expect filter:2 New files (1)
click filter:2
state filter:2 on
wait changesFilter.clear
# The list under the popover follows the option while the popover is open.
rows changes.files 1
expect file:new.txt new.txt
snapshot $out/3-filter
closepopover
rows changes.files 1
expect file:new.txt new.txt
# The filter's options open over the field typed into, and Clear Filter among them empties it.
click changes.filter
type changes.filter new
rows changes.files 1
click changes.filterOptions
wait changesFilter.clear
click changesFilter.clear
state filter:2 off
rows changes.files 2
is changes.filter
closepopover
rows changes.files 2
snapshot $out/3-changes
click file:numbers.txt
# The header of the first hunk grows it up, and the row after it grows it down.
rows diff.lines 10
wider diff.lines
wait expand.up:0
help expand.up:0 Expand up
wait expand.down:0
help expand.down:0 Expand down
snapshot $out/3-diff
click expand.down:0
rows diff.lines 30
# The text of the diff: a drag from the start of 199 to the end of -200 selects the two lines, and
# ⌘C copies them without the sign (onto the user's clipboard).
textdrag diff.lines 3 4:99
textselected diff.lines 3
textselected diff.lines 4
textunselected diff.lines 5
$(copies "key cmd+c" '199\n200')
# The menu of the text: Copy, Select All, and Expand Whole File, which shows the file whole; View
# › Collapse Expanded Lines hides again what it showed.
righttext diff.lines 6
item menu.copy
item menu.selectAll
item menu.expandWholeFile Expand Whole File
menu 4
snapshot $out/3b-text-menu
closemenu
# The row after the last hunk is no text: a right click on it opens no menu (none open: -1). It is
# the last row, which a window no taller than a display of 768 points shows only scrolled to.
scroll diff.lines 29
righttext diff.lines 29
menu -1
righttext diff.lines 6
item menu.expandWholeFile Expand Whole File
pick menu.expandWholeFile
rows diff.lines 402
menubar menubar.diff.collapseExpanded
rows diff.lines 10
# A new file is shown whole: its hunk grows no way.
click file:new.txt
rows diff.lines 401
gone expand.up:0
gone expand.down:0
scroll diff.lines 400
snapshot $out/4-long-diff
click include:new.txt
state changes.includeAll mixed
type commit.summary This summary is a good deal longer than git would like it
expect commit.hint Summary is longer than 50 characters
snapshot $out/4a-hint
# An input method's composition in the summary stays marked through the edit it sends and the
# event that answers it.
click commit.summary
compose commit.summary か
idle
composing commit.summary か
type commit.summary Spell a number
gone commit.hint
type commit.description Two hundred is words now.\nIt was a number.
expect commit.description It was a number.
expect commit.submit Commit 1 file to main
click commit.submit
expect commit.last Committed: Spell a number
rows changes.files 1
snapshot $out/5-committed
menubar menubar.repository.clone.open
expect dialog.title Clone a Repository
menubar menubar.app.quit
wait the.app.did.not.end.at.the.quit
SCRIPT
GITDESK_RECORD="$out/session.log" session

# The session was recorded, a line as each message was done: the machine and the build it was
# recorded on, the commit's short hash with `+changes` where the checkout had changes
# (docs/adr/0281-a-log-names-the-build-it-was-recorded-on.md), then `start`. Quit from the menu
# bar while a dialog was open, which the core took, ended it: the shell sent it to the app, with
# no window, and the core saved the windows open before it ended.
test -s "$out/session.log"
head -1 "$out/session.log" |
    grep -q '^{"machine":"[0-9a-f]\{16\}","build":"[0-9a-f]\{7,\}\(+changes\)\{0,1\}","settings":{'
sed -n 2p "$out/session.log" | grep -q '^{"message":{"start":{}},"check":{'
grep -q '^{"message":{"send":{"window":null,"action":"app.quit"' "$out/session.log"
tail -1 "$out/session.log" | grep -q '"result":{"State.Windows":{}}'
test "$(git log -1 --format='%an <%ae> %s')" = "Ada Lovelace <ada@example.com> Spell a number"
test "$(git log -1 --format=%b)" = "$(printf 'Two hundred is words now.\nIt was a number.')"
test "$(git status --porcelain)" = "?? new.txt"
# The onboarding wrote the identity into the global config in the home of the test.
grep -q "name = Ada Lovelace" "$tmp/home/.gitconfig"
}

# ---- the app in German ----
part_german() {
begin german
published_repo
# The app started as macOS starts it for a person whose first language is German: macOS gives it
# the bundle's localization de, the core speaks German and the shell's words are its catalog's.
# Each view, menu and window is checked for a text in English before its snapshot
# (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).
cat > "$tmp/script" <<SCRIPT
wait welcome.finish
speaks de
snapshot $out/german-1-welcome
click welcome.finish
wait blank.addLocal
speaks de
snapshot $out/german-2-blank
click blank.addLocal
wait field:path
type field:path $tmp/repo
wait dialog.submit
speaks de
snapshot $out/german-3-add
click dialog.submit
gone dialog.title
rows changes.files 2
speaks de
snapshot $out/german-4-changes
select sidebar.history
rows history.commits 4
speaks de
snapshot $out/german-5-history
menubarmenu GitDesk
item menubar.app.hide GitDesk ausblenden
speaks de
snapshot $out/german-6-menubar-app
closemenu
menubarmenu Bearbeiten
item menubar.edit.findMenu Suchen
speaks de
snapshot $out/german-7-menubar-edit
closemenu
menubarmenu Darstellung
item menubar.view.sidebar Seitenleiste ausblenden
speaks de
snapshot $out/german-8-menubar-view
closemenu
key cmd+,
keytitle Integrationen
speaks de
snapshot $out/german-9-settings
quit
SCRIPT
session -AppleLanguages '(de)'
}

# ---- lines of a file ----
part_lines() {
begin lines
numbers_repo
open_repo
# A file with a changed line in each of two hunks. Rows of the diff, from 0: the header of the
# first hunk, 3 lines of context, -5, +five, 3 lines of context; the header of the second hunk,
# 3 lines of context, -25, +twenty-five, 3 lines of context.
seq 1 30 > lines.txt
git add lines.txt
git commit -qm "Add lines"
sed -i '' 's/^5$/five/; s/^25$/twenty-five/' lines.txt
changed="$(cat lines.txt)"
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
click include:new.txt
state include:new.txt off
click file:lines.txt
# The rows of the hunks, and the row after the last, under which lines 29 and 30 are hidden.
rows diff.lines 19
mark diff.lines 0 on
mark diff.lines 1 none
mark diff.lines 4 on
mark diff.lines 5 on
# A click leaves the added line of the first hunk out: the hunk and the file are included in part.
gutter diff.lines 5
mark diff.lines 5 off
mark diff.lines 4 on
mark diff.lines 0 mixed
markhelp diff.lines 5 Left out of the next commit
markhelp diff.lines 0 Partly included in the next commit
state include:lines.txt mixed
state changes.includeAll mixed
# A click on the header of the second hunk leaves it out, a drag over its lines picks them, and
# a click on the header, now included whole, leaves it out again.
gutter diff.lines 9
mark diff.lines 9 off
mark diff.lines 13 off
mark diff.lines 14 off
drag diff.lines 13 14
mark diff.lines 13 on
mark diff.lines 14 on
mark diff.lines 9 on
# A drag upwards from a line left out onto an included one includes them both, as the line it
# starts on says.
gutter diff.lines 14
mark diff.lines 14 off
mark diff.lines 13 on
drag diff.lines 14 13
mark diff.lines 13 on
mark diff.lines 14 on
mark diff.lines 9 on
snapshot $out/5a-lines
gutter diff.lines 9
mark diff.lines 9 off
mark diff.lines 14 off
mark diff.lines 4 on
state include:lines.txt mixed
type commit.summary Remove five
expect commit.submit Commit 1 file to main
click commit.submit
expect commit.last Committed: Remove five
state include:lines.txt on
snapshot $out/5b-lines-committed
quit
SCRIPT
session
# The commit holds the removed line of the first hunk, and nothing else; the rest is still a change.
test "$(git show HEAD:lines.txt)" = "$(seq 1 30 | sed '5d')"
test "$(git show --name-only --format= HEAD)" = "lines.txt"
test "$(cat lines.txt)" = "$changed"
test "$(git status --porcelain)" = "$(printf ' M lines.txt\n?? new.txt')"

# A line discarded from the gutter's menu: the added line of the first hunk, row 4 now, after a
# confirmation.
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
click file:lines.txt
rows diff.lines 18
mark diff.lines 4 on
rightgutter diff.lines 4
item menu.discardLines Discard Line
item menu.discardHunk Discard Hunk
pick menu.discardLines
expect dialog.title Discard Changes
snapshot $out/5c-discard-line
click dialog.submit
gone dialog.title
rows diff.lines 10
quit
SCRIPT
session
test "$(cat lines.txt)" = "$(seq 1 30 | sed '5d; s/^25$/twenty-five/')"
git checkout -q -- lines.txt
test "$(git status --porcelain)" = "?? new.txt"

# A run discarded from the gutter's menu: the removed and the added line of the first hunk are one
# run, discarded together from the menu of the removed line (row 4), after a confirmation.
sed -i '' 's/^6$/six/' lines.txt
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
click file:lines.txt
rows diff.lines 10
rightgutter diff.lines 4
item menu.discardRun Discard Modified Lines
item menu.discardHunk Discard Hunk
pick menu.discardRun
expect dialog.title Discard Changes
snapshot $out/5d-discard-run
click dialog.submit
gone dialog.title
quit
SCRIPT
session
test "$(cat lines.txt)" = "$(seq 1 30 | sed '5d')"
test "$(git status --porcelain)" = "?? new.txt"
}

# ---- the options of the next commit ----
part_commit_options() {
begin commit-options
numbers_repo
open_repo
# The options of the next commit: their menu by the commit button, an empty commit allowed in it,
# marked there and counted on the button, and the commit made with nothing included.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
click include:new.txt
state include:new.txt off
type commit.summary Nothing changed
disabled commit.submit
wait commit.options
help commit.options Options of the next commit
click commit.options
menu 3
item commitOption:0 Bypass Commit Hooks
item commitOption:1 Add Signed-off-by
item commitOption:2 Allow Empty Commit
pick commitOption:2
is commit.options 1 option
wait commit.submit
click commit.options
checked commitOption:2
snapshot $out/5d-commit-options
closemenu
is commit.options 1 option
click commit.submit
expect commit.last Committed: Nothing changed
is commit.options 1 option
quit
SCRIPT
session
test "$(git log -1 --format=%s)" = "Nothing changed"
test -z "$(git show --name-only --format= HEAD)"
test "$(git status --porcelain)" = "?? new.txt"
}

# ---- the commit template ----
part_commit_template() {
begin commit-template
numbers_repo
printf '# A summary of fifty characters\nAdd: \n\n# Why it changed\nWhy:\n' > "$tmp/home/.gitmessage"
git config --global commit.template '~/.gitmessage'
open_repo
# The form starts from the template, its comments taken out; a commit made from it empties the
# form, which starts from the template again.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
is commit.summary Add:
is commit.description Why:
snapshot $out/5e-commit-template
type commit.summary Add: new.txt
wait commit.submit
click commit.submit
expect commit.last Committed: Add: new.txt
is commit.summary Add:
is commit.description Why:
quit
SCRIPT
session
test "$(git log -1 --format=%B)" = "$(printf 'Add: new.txt\n\nWhy:')"
}

# ---- GitDesk's commit templates ----
part_commit_templates() {
begin commit-templates
numbers_repo
printf '# A summary of fifty characters\nAdd: \n' > "$tmp/home/.gitmessage"
git config --global commit.template '~/.gitmessage'
open_repo
# The settings' pane Templates: a new installation has the starter, selected, with the Message's
# help under it; + adds a template, selected, whose name and message apply once left, and + applies
# the Message still edited before it adds the next; − removes the one selected (ADR 0292). The
# starter's type names its values (ADR 0315).
types='feat|fix|build|chore|ci|docs|perf|refactor|revert|style|test'
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
is commit.summary Add:
key cmd+,
toolbar settings.pane.templates
keytitle Templates
toolbarselected settings.pane.templates
rows settings.templates 1
expect field:templateName Conventional Commits
expect field:templateText <#type|$types#>(<#optional scope#>): <#description#>
expect field:templateText.hint The first line is the summary.
expect field:templateText.hint Type <#name#> for what is yours to replace.
$(light_and_dark $out/5f-settings-templates $out/5g-settings-templates-dark)
click settings.template.remove
rows settings.templates 0
disabled settings.template.remove
holds grep -Eq '"commitTemplates": ?\[\]' $tmp/state/state.json
click settings.template.add
rows settings.templates 1
expect field:templateName New Template
type field:templateName Fix
leave field:templateName
holds grep -Eq '"name": ?"Fix"' $tmp/state/state.json
click field:templateText
focused field:templateText
type field:templateText fix: \n\n# What broke\nBroke:
click settings.template.add
rows settings.templates 2
type field:templateName Docs
leave field:templateName
click settings.template.add
rows settings.templates 3
click settings.template.remove
rows settings.templates 2
select settings.template:0
expect field:templateName Fix
expect field:templateText Broke:
snapshot $out/5f2-settings-templates-added
key cmd+w
gone field:templateName
# The button Templates under the description: git's template first, then GitDesk's by name, and
# Edit Templates…; a pick replaces the message, which ⌘Z brings back.
type commit.summary Mine
help commit.templates Fill the message from a template
click commit.templates
menu 5
item commitTemplate:0 Git's Template
item commitTemplate:1 Fix
item commitTemplate:2 Docs
item commitTemplates.edit Edit Templates…
snapshot $out/5h-commit-templates-menu
pick commitTemplate:1
is commit.summary fix:
is commit.description Broke:
snapshot $out/5i-commit-template-picked
key cmd+z
is commit.summary Mine
is commit.description
click commit.templates
pick commitTemplates.edit
keytitle Templates
toolbarselected settings.pane.templates
rows settings.templates 2
quit
SCRIPT
session
grep -Eq '"name": ?"Docs"' "$tmp/state/state.json"
}

# ---- the co-authors of a commit ----
part_co_authors() {
begin co-authors
numbers_repo
# Two more people in the history, whom the field offers.
echo grace > grace.txt
git add grace.txt
git commit -qm "Add grace" --author "Grace Hopper <grace@example.com>"
echo alan > alan.txt
git add alan.txt
git commit -qm "Add alan" --author "Alan Turing <alan@example.com>"
open_repo
# The button beside Templates shows the field Co-Authors, which takes the focus; what is typed lists
# the people of the history, a row picked by Return is a token, Escape closes the list, a name with
# an e-mail typed whole is taken by Return, and Delete takes the last token out. The commit names
# the co-authors in its trailers, who stay; the button hides the field again.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
help commit.coAuthors.toggle Add Co-Authors
label commit.coAuthors.toggle Add Co-Authors
gone commit.coAuthors
click commit.coAuthors.toggle
focused commit.coAuthors
help commit.coAuthors.toggle Remove Co-Authors
label commit.coAuthors.toggle Remove Co-Authors
label commit.coAuthors Co-Authors
typeat commit.coAuthors gra
rows completion.list 1
key return
gone completion.list
is commit.coAuthors Grace Hopper
typeat commit.coAuthors ala
rows completion.list 1
$(light_and_dark $out/co-authors-1-offered $out/co-authors-1-offered-dark)
key escape
gone completion.list
key delete
key delete
key delete
is commit.coAuthors Grace Hopper
typeat commit.coAuthors Katherine Johnson <katherine@example.com>
gone completion.list
key return
is commit.coAuthors Grace Hopper,Katherine Johnson
typeat commit.coAuthors ala
rows completion.list 1
key return
is commit.coAuthors Grace Hopper,Katherine Johnson,Alan Turing
$(light_and_dark $out/co-authors-2-tokens $out/co-authors-2-tokens-dark)
key delete
is commit.coAuthors Grace Hopper,Katherine Johnson
type commit.summary Add new
wait commit.submit
click commit.submit
expect commit.last Committed: Add new
is commit.coAuthors Grace Hopper,Katherine Johnson
click commit.coAuthors.toggle
gone commit.coAuthors
help commit.coAuthors.toggle Add Co-Authors
quit
SCRIPT
session
test "$(git log -1 --format='%(trailers:key=Co-authored-by,valueonly,separator=%x2C)')" = \
    "Grace Hopper <grace@example.com>,Katherine Johnson <katherine@example.com>"
}

# ---- the placeholders of a template ----
part_placeholders() {
begin placeholders
numbers_repo
open_repo
# A template whose placeholders, <#name#>, the settings' Message draws as pills; a pick selects the
# first, in the summary; Tab selects the second, in the description, and ⇧Tab the first again,
# which is typed over; Tab selects the second, typed over too, and ⌘Z brings it back (ADR 0307).
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
key cmd+,
toolbar settings.pane.templates
rows settings.templates 1
click settings.template.remove
rows settings.templates 0
click settings.template.add
rows settings.templates 1
type field:templateName Fix
leave field:templateName
type field:templateText fix: <#what broke#>\n\n<#why#>
expect field:templateText <#why#>
leave field:templateText
holds grep -q 'what broke' $tmp/state/state.json
$(light_and_dark $out/5j-placeholders-settings $out/5k-placeholders-settings-dark)
key cmd+w
gone field:templateName
click commit.templates
item commitTemplate:0 Fix
pick commitTemplate:0
is commit.summary fix: <#what broke#>
is commit.description <#why#>
focused commit.summary
disabled commit.submit
$(light_and_dark $out/5l-placeholder-selected $out/5m-placeholder-selected-dark)
key tab
focused commit.description
snapshot $out/5l2-placeholder-tabbed
key shift+tab
focused commit.summary
key p
key a
key r
key s
key e
key r
is commit.summary fix: parser
snapshot $out/5n-placeholder-typed
key tab
focused commit.description
key c
key r
key a
key s
key h
is commit.description crash
key cmd+z
is commit.description <#why#>
snapshot $out/5o-placeholder-undone
key cmd+shift+z
is commit.description crash
wait commit.submit
click commit.submit
expect commit.last Committed: fix: parser
quit
SCRIPT
session
test "$(git log -1 --format=%B)" = "$(printf 'fix: parser\n\ncrash')"
}

# ---- the values of a placeholder ----
part_placeholder_values() {
begin placeholder-values
numbers_repo
open_repo
# The settings' pane Templates: the values under the starter's Message are empty and dimmed with
# the core's note until a click on the type's pill lists its eleven; + adds "value" last, selected
# and edited, renamed wip with Return; renamed feat it is refused under the list, and Escape gives
# wip back; a drag moves it first, and the Message is saved with it. A click on the scope's pill,
# which has no values, lists none, and a click in the Message's text dims the list again.
# The starter in the commit form, whose type names its values: a pick selects the type, a pill
# with a chevron, whose values open in a list under it, wip and feat first, which VoiceOver is told,
# and ↓ the row it selects. Tab goes on to the scope, which has none, and ⇧Tab back to the type,
# which lists them again, as Escape closes it; a click on wip, the value added, puts it in the
# type's place and selects the scope. Picked again, the type is typed over, `fi` narrowing the list
# to fix, which Return puts in its place. The scope and the description are typed; a click on the
# body's pill in the description lists nothing, and the message typed there commits (ADR 0315).
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
key cmd+,
toolbar settings.pane.templates
expect field:templateName Conventional Commits
rows settings.values 0
expect settings.values.note Select a placeholder in the message to edit its values.
disabled settings.value.add
disabled settings.value.remove
textclick field:templateText <#type
rows settings.values 11
is settings.value:0 feat
is settings.value:1 fix
gone settings.values.note
disabled settings.value.remove
$(light_and_dark $out/placeholder-values-4-settings $out/placeholder-values-4-settings-dark)
click settings.value.add
rows settings.values 12
is settings.value:11 value
rowselected settings.value:11
focused settings.value:11
type settings.value:11 wip
key return
focused settings.values
is settings.value:11 wip
holds grep -q 'test|wip#>' $tmp/state/state.json
key return
focused settings.value:11
type settings.value:11 feat
expect field:templateValue.error The placeholder has the value feat already
snapshot $out/placeholder-values-5-refused
key escape
is settings.value:11 wip
gone field:templateValue.error
drop settings.value:11 0
is settings.value:0 wip
is settings.value:1 feat
rowselected settings.value:0
holds grep -q 'type|wip|feat|fix' $tmp/state/state.json
snapshot $out/placeholder-values-6-moved
textclick field:templateText <#optional scope
rows settings.values 0
gone settings.values.note
disabled settings.value.remove
textclick field:templateText ):
rows settings.values 0
expect settings.values.note Select a placeholder
key cmd+w
gone field:templateName
click commit.templates
item commitTemplate:0 Conventional Commits
pick commitTemplate:0
expect commit.summary <#type|wip|feat|fix|
focused commit.summary
rows completion.list 12
announced completion.list wip, feat, fix
$(light_and_dark $out/placeholder-values-1-listed $out/placeholder-values-1-listed-dark)
key down
announced completion.list feat
key tab
focused commit.summary
gone completion.list
key shift+tab
rows completion.list 12
key escape
gone completion.list
key tab
key shift+tab
rows completion.list 12
click completion:wip
is commit.summary wip(<#optional scope#>): <#description#>
gone completion.list
focused commit.summary
click commit.templates
pick commitTemplate:0
rows completion.list 12
key f
key i
rows completion.list 1
snapshot $out/placeholder-values-2-narrowed
key return
is commit.summary fix(<#optional scope#>): <#description#>
gone completion.list
key p
key a
key r
key s
key e
key r
key tab
key c
key o
key u
key n
key t
is commit.summary fix(parser): count
textclick commit.description <#optional body#>
focused commit.description
gone completion.list
snapshot $out/placeholder-values-3-body
type commit.description Counts to ten.
wait commit.submit
click commit.submit
expect commit.last Committed: fix(parser): count
quit
SCRIPT
session
test "$(git log -1 --format=%B)" = "$(printf 'fix(parser): count\n\nCounts to ten.')"
}

# ---- a diff side by side ----
part_split() {
begin split
lines_repo
open_repo
# A session with the diffs side by side as the saved state says. One hunk of lines.txt, which has
# no line 5 since its last commit, with two runs: 4 replaced by "four", a removed line beside an
# added one, and 12 to 14 by one line, the two removed lines left beside nothing. Its rows, from
# 0: the header, 1 to 3, -4 beside +four, 6 to 11, -12 beside +twelve to fourteen, -13, -14, 15
# to 17.
layout split
change_lines
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
click file:lines.txt
rows diff.lines 18
wait diff.right
# The hunk starts at the first line: its header has no control, and the row after it grows it
# down, as in the unified layout.
wait expand.down:0
gone expand.up:0
mark diff.lines 0 on
mark diff.lines 1 none
mark diff.lines 4 on
mark diff.lines 4r on
mark diff.lines 11 on
mark diff.lines 11r on
mark diff.lines 12 on
mark diff.lines 12r none
# A click in the gutter of the new side leaves "+four" out, and "-4" beside it stays included.
gutter diff.lines 4r
mark diff.lines 4r off
mark diff.lines 4 on
mark diff.lines 0 mixed
markhelp diff.lines 4r Left out of the next commit
state include:lines.txt mixed
$(light_and_dark $out/6a-split-pairs-light $out/6b-split-pairs-dark)
gutter diff.lines 4r
mark diff.lines 4r on
mark diff.lines 0 on
# A drag over the text of the new side, from the start of "+twelve to fourteen" to the end of 15,
# selects its lines on that side alone, over the rows where it has none; ⌘C copies them.
textdrag diff.lines 11r 14r:99
textselected diff.lines 11r
textselected diff.lines 14r
textunselected diff.lines 11
textunselected diff.lines 14
$(copies "key cmd+c" 'twelve to fourteen\n15')
snapshot $out/6c-split-text
# Select All from the menu of the new side's text selects that side's lines: the copy has "four"
# after 3, and no 4.
righttext diff.lines 4r
item menu.selectAll
snapshot $out/6d-split-text-menu
pick menu.selectAll
textselected diff.lines 1r
textunselected diff.lines 4
$(copies "key cmd+c" '3\nfour\n6')
click file:new.txt
rows diff.lines 401
wait diff.right
snapshot $out/6-split
quit
SCRIPT
session
git checkout -q -- lines.txt
test "$(git status --porcelain)" = "?? new.txt"
}

# ---- the controls of the hunks' headers ----
part_hunk_controls() {
begin hunk-controls
numbers_repo
open_repo
layout split
# The controls of the hunks' headers, side by side and then unified, light and dark. Three hunks
# of numbers.txt, of 27 to 33, 57 to 63 and 72 to 78: the first's header grows it up; 23 lines
# are hidden between it and the second, whose header grows the first down and the second up; 8
# between the second and the third, whose header shows them all; and the row after the third
# grows it down. A hunk is a header and 7 rows side by side, or 8 unified.
sed -i '' -e 's/^30$/thirty/' -e 's/^60$/sixty/' -e 's/^75$/seventy-five/' numbers.txt
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
click file:numbers.txt
rows diff.lines 25
wait diff.right
wait expand.up:0
wait expand.down:0
wait expand.up:1
wait expand.all:2
wait expand.down:2
gone expand.all:1
gone expand.up:2
help expand.all:2 Expand all
$(light_and_dark $out/6c-hunk-controls-split-light $out/6d-hunk-controls-split-dark)
# Expand all shows the 8 lines, and the second hunk and the third are one, of 57 to 78.
click expand.all:2
rows diff.lines 32
gone expand.all:2
wait expand.up:1
scroll diff.lines 31
wait expand.down:1
quit
SCRIPT
session
layout unified
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
click file:numbers.txt
rows diff.lines 28
wait expand.up:0
wait expand.down:0
wait expand.up:1
wait expand.all:2
wait expand.down:2
$(light_and_dark $out/6e-hunk-controls-unified-light $out/6f-hunk-controls-unified-dark)
# The first hunk grows down by 20 lines, to 53: three lines are hidden above the second, which
# one control shows now.
click expand.down:0
rows diff.lines 48
wait expand.all:1
gone expand.up:1
quit
SCRIPT
session
git checkout -q -- numbers.txt
test "$(git status --porcelain)" = "?? new.txt"
}

# ---- the diff settings ----
part_diff_settings() {
begin diff-settings
numbers_repo
open_repo
# The diff settings: side by side, and hiding white space.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
click file:new.txt
rows diff.lines 401
gone diff.right
click diff.settings
wait diffSettings.hideWhitespace
label diffSettings.layouts Diff display
click layout:1
wait diff.right
click diffSettings.hideWhitespace
state diffSettings.hideWhitespace on
snapshot $out/15-settings
closepopover
gone diffSettings.hideWhitespace
quit
SCRIPT
session
grep -q '"split"' "$tmp/state/state.json"
}

# ---- the marks of a list of files ----
part_file_marks() {
begin file-marks
empty_repo
mkdir -p docs lib/beacon assets/photos patches/for-the-beacon-timing
echo notes > docs/operations.md
echo schedule > lib/beacon/schedule.rb
git add .
git commit -q -m "Add the beacon"
# Two changed and two added, of which one has a path too long for a row: in a commit, $added, and
# again in the working tree.
changes() {
    echo "$1" >> docs/operations.md
    echo "$1" >> lib/beacon/schedule.rb
    echo light > "assets/photos/$2-light.jpg"
    echo fix > "patches/for-the-beacon-timing/$3-Fix-the-beacon-timer.patch"
}
changes once north 0001
git add .
git commit -q -m "Add a photo and a patch"
added="$(git rev-parse HEAD)"
changes twice south 0002
long=patches/for-the-beacon-timing/0002-Fix-the-beacon-timer.patch
open_repo
# The first drawing of the changed files and of those of the commit: every mark at the trailing
# end of its row, and a folder cut at its head with no room before its ellipsis.
cat > "$tmp/script" <<SCRIPT
rows changes.files 4
snapshot $out/15b-file-marks
trailing file.kind:$long file.kind:docs/operations.md
trailing file.kind:assets/photos/south-light.jpg file.kind:docs/operations.md
trailing file.kind:lib/beacon/schedule.rb file.kind:docs/operations.md
select sidebar.history
click commit:$added
rows history.files 4
snapshot $out/15c-file-marks-history
trailing commitFile.kind:${long/0002/0001} commitFile.kind:docs/operations.md
trailing commitFile.kind:assets/photos/north-light.jpg commitFile.kind:docs/operations.md
quit
SCRIPT
session
}

# ---- several changed files selected ----
part_several_files() {
begin several-files
empty_repo
for name in apple banana cherry damson; do echo "$name" > "$name.txt"; done
git add .
git commit -q -m "Add the fruit"
for name in apple banana cherry damson; do echo ripe >> "$name.txt"; done
open_repo
# A click selects one file and shows its diff; ⇧ with a click selects the rows between, ⌘ with a
# click takes one out, and the diff area says how many are selected in place of a diff. Space
# leaves out each file selected and includes it again; ⇧ with an arrow key selects the next row
# too; a filter that hides one of two leaves the other selected alone, with its diff.
cat > "$tmp/script" <<SCRIPT
rows changes.files 4
click file:apple.txt
rowselected file:apple.txt
wait diff.lines
click file:cherry.txt shift
selected changes.files 3
rowselected file:banana.txt
rowunselected file:damson.txt
gone diff.lines
expect diff.placeholder 3 files selected
$(light_and_dark $out/15d-several-files-light $out/15d-several-files-dark)
click file:banana.txt cmd
selected changes.files 2
rowunselected file:banana.txt
expect diff.placeholder 2 files selected
key space
state include:apple.txt off
state include:cherry.txt off
state include:banana.txt on
state include:damson.txt on
state changes.includeAll mixed
snapshot $out/15e-several-files-left-out
key space
state include:apple.txt on
state include:cherry.txt on
state changes.includeAll on
click file:damson.txt
selected changes.files 1
wait diff.lines
key shift+up
selected changes.files 2
rowselected file:cherry.txt
expect diff.placeholder 2 files selected
type changes.filter damson
rows changes.files 1
selected changes.files 1
rowselected file:damson.txt
wait diff.lines
gone diff.placeholder
quit
SCRIPT
session
# The menu of a file that is one of several selected acts on all of them, in its words and the menu
# bar's, as GitHub Desktop's does (docs/decisions.md); its items of one file are absent, and
# disabled in the menu bar. Two new files of two extensions are copied and ignored; two changed
# ones left out of a commit, included again and left out, and then discarded; git reads each back.
echo fig > fig.md
echo grape > grape.json
cat > "$tmp/script" <<SCRIPT
rows changes.files 6
click file:fig.md
click file:grape.json shift
selected changes.files 2
rightclick file:fig.md
item menu.discard Discard 2 Selected Changes
item menu.ignore Ignore 2 Selected Files
item menu.ignoreExtension:.md Ignore All *.md Files
item menu.ignoreExtension:.json Ignore All *.json Files
item menu.includeSelected Include Selected Files
item menu.excludeSelected Exclude Selected Files
item menu.copyPath Copy Paths
item menu.copyRelativePath Copy Relative Paths
noitem menu.stashFile
noitem menu.lfs
noitem menu.reveal
noitem menu.fileHistory
snapshot $out/15f-several-files-menu
run printf nothing | pbcopy
pick menu.copyRelativePath
holds test "\$(pbpaste | tr '\n' ' ')" = "fig.md grape.json"
menubartitle menubar.changes.file.discard Discard 2 Selected Changes
menubartitle menubar.changes.file.ignore Ignore 2 Selected Files
menubartitle menubar.changes.file.ignoreExtension Ignore All *.md Files
menubartitle menubar.changes.file.ignoreExtension:.json Ignore All *.json Files
menubartitle menubar.file.copyPath Copy Paths
menubardisabled menubar.file.reveal
menubarhelp menubar.file.reveal Select one file
menubarmenu Branch
item menubar.changes.files.include Include Selected Files
snapshot $out/15g-several-files-menubar
closemenu
menubar menubar.changes.file.ignore
rows changes.files 5
gone file:fig.md
gone file:grape.json
holds test "\$(git -C $tmp/repo check-ignore fig.md grape.json | tr '\n' ' ')" = "fig.md grape.json "
click file:apple.txt
menubarhelp menubar.changes.files.include Select two or more changed files
click file:banana.txt shift
rightclick file:banana.txt
pick menu.excludeSelected
state include:apple.txt off
state include:banana.txt off
state include:cherry.txt on
menubar menubar.changes.files.include
state include:apple.txt on
state include:banana.txt on
rightclick file:apple.txt
pick menu.excludeSelected
state include:apple.txt off
type commit.summary Ripen the rest
click commit.submit
expect commit.last Committed: Ripen the rest
rows changes.files 2
holds test "\$(git -C $tmp/repo show --name-only --format= HEAD | tr '\n' ' ')" = ".gitignore cherry.txt damson.txt "
click file:apple.txt
click file:banana.txt shift
selected changes.files 2
rightclick file:apple.txt
pick menu.discard
expect dialog.title Discard Changes
expect dialog.message Are you sure you want to discard all changes to 2 changed files?
snapshot $out/15h-several-files-discard
click dialog.submit
gone dialog.title
rows changes.files 0
holds test -z "\$(git -C $tmp/repo status --porcelain)"
quit
SCRIPT
session
}

# ---- what is under a popover ----
part_under_popovers() {
begin under-popovers
numbers_repo
open_repo
# The changes under a popover draw what they offer now, and a click on them under it closes the
# popover and does what was clicked (ADR 0279): Clear Filter under the filter's options once they
# hide every file, and one click on the commit button under the diff settings.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
click changes.filterOptions
wait filter:1
click filter:1
state filter:1 on
rows changes.files 0
expect changes.filterHidesAll The changed file doesn't match the filter
wait changes.filter.clear
snapshot $out/16-clear-under-options
click changes.filter.clear
rows changes.files 1
gone changesFilter.clear
# A click on the button of the options, which they are open under, closes them.
click changes.filterOptions
wait filter:1
click changes.filterOptions
gone filter:1
rows changes.files 1
type commit.summary Add new
click file:new.txt
rows diff.lines 401
click diff.settings
wait diffSettings.hideWhitespace
snapshot $out/16a-commit-under-settings
click commit.submit
expect commit.last Committed: Add new
gone diffSettings.hideWhitespace
quit
SCRIPT
session
test "$(git log -1 --format=%s)" = "Add new"
test -z "$(git status --porcelain)"
}

# ---- selecting part of the diff's text ----
part_text_selection() {
begin text-selection
lines_repo
open_repo
# The diff of numbers.txt, 50 spelled, unified. Its rows, from 0: the header, 47 to 49, -50,
# "+fifty and then some", 51 to 53, and the row after the hunk.
sed -i '' 's/^50$/fifty and then some/' numbers.txt
change_lines
cat > "$tmp/script" <<SCRIPT
rows changes.files 3
click file:numbers.txt
rows diff.lines 10
# A drag from the middle of a line to the middle of it selects those characters, and ⌘C copies
# them (onto the user's clipboard).
textdrag diff.lines 5:6 5:14
textselection and then
textselected diff.lines 5
textunselected diff.lines 4
$(copies "key cmd+c" "and then")
snapshot $out/16-text-part
# A double click selects a word.
textword diff.lines 3:1
textselection 49
$(copies "key cmd+c" 49)
# A drag from the middle of one line to the middle of another selects the characters between,
# the lines between whole, and the copy has no sign.
textdrag diff.lines 2:1 4:1
textselection 8\n49\n5
textselected diff.lines 2
textselected diff.lines 3
textselected diff.lines 4
textunselected diff.lines 1
textunselected diff.lines 5
$(copies "menubar menubar.edit.copy" '8\n49\n5')
snapshot $out/16a-text-lines
# A click puts the insertion point in the text, which selects nothing: Copy is disabled.
text diff.lines 6:1
textselection
textunselected diff.lines 3
menubardisabled menubar.edit.copy
quit
SCRIPT
session

# Side by side: a selection stays in the side it starts in. Rows of lines.txt, from 0: the header,
# 1 to 3, -4 beside +four, 6 to 11, -12 beside +twelve to fourteen, -13, -14, 15 to 17.
layout split
cat > "$tmp/script" <<SCRIPT
rows changes.files 3
click file:lines.txt
rows diff.lines 18
wait diff.right
textdrag diff.lines 11r:2 11r:9
textselection elve to
textselected diff.lines 11r
textunselected diff.lines 11
$(copies "key cmd+c" "elve to")
snapshot $out/16b-text-split-part
# A drag that goes over to the other side stays in the side it starts in.
textdrag diff.lines 4r:1 6:1
textselected diff.lines 4r
textselected diff.lines 6r
textunselected diff.lines 4
textunselected diff.lines 6
$(copies "key cmd+c" 'our\n6')
quit
SCRIPT
session
git checkout -q -- numbers.txt lines.txt
test "$(git status --porcelain)" = "?? new.txt"
}

# ---- finding in the diff's text ----
part_find() {
begin find
lines_repo
open_repo
# The diff of lines.txt, unified, in which "four" is twice. Its rows, from 0: the header, 1 to 3,
# -4, +four, 6 to 11, -12, -13, -14, "+twelve to fourteen", 15 to 17, and the row after the hunk.
change_lines
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
wait file:lines.txt
click file:lines.txt
rows diff.lines 20
findbar diff.lines none
# With the list of the changes in focus, Find… has nothing to act on.
menubardisabled menubar.edit.find
# A click gives the text the focus; ⌘F opens the find bar over it, in the diff's pane; typing
# shows the matches and marks the first "four", and ⌘G the next, in "twelve to fourteen".
text diff.lines 1
key cmd+f
findbar diff.lines old
findtype four
key cmd+g
$(light_and_dark $out/16c-find-unified-light $out/16d-find-unified-dark)
# Escape closes the bar, gives the focus back to the text and selects the match marked, which the
# core holds: Copy copies it, as the core words it.
run printf nothing | pbcopy
key escape
findbar diff.lines none
focused diff.text
textselected diff.lines 15
textunselected diff.lines 5
textselection four
key cmd+c
pasteboard four
# ⌘F again, and ⇧⌘G marks the match before the selection, which Escape selects.
key cmd+f
findbar diff.lines old
key cmd+shift+g
key escape
findbar diff.lines none
textselected diff.lines 5
textunselected diff.lines 15
quit
SCRIPT
session

# Side by side, the bar searches the side that has the focus and stands over it alone, the rows of
# the other side level with it. Rows, from 0: the header, 1 to 3, -4 beside +four, 6 to 11, -12
# beside "+twelve to fourteen", -13, -14, 15 to 17.
layout split
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
wait file:lines.txt
click file:lines.txt
rows diff.lines 18
wait diff.right
text diff.lines 1r
key cmd+f
findbar diff.lines new
findtype four
key cmd+g
$(light_and_dark $out/16e-find-split-light $out/16f-find-split-dark)
run printf nothing | pbcopy
key escape
findbar diff.lines none
focused diff.right
textselected diff.lines 11r
textunselected diff.lines 4r
textunselected diff.lines 11
key cmd+c
pasteboard four
# A click into the old side and ⌘F search that side.
text diff.lines 1
key cmd+f
findbar diff.lines old
key escape
findbar diff.lines none
quit
SCRIPT
session
git checkout -q -- lines.txt
test "$(git status --porcelain)" = "?? new.txt"
}

# ---- the colours of a diff's language ----
part_diff_colors() {
begin diff-colors
empty_repo
# greet.py, whose third line says "Hi" in the first commit, "Hello" in the second, $said, and "Hi"
# again in the working tree: a keyword, a string and a comment on a removed, an added and a line
# of context, and the part that differs inside a string.
greet() {
    printf '# Greets a person.\ndef greet(name):\n    return "%s, " + name  # by name\n\n\n' "$1"
    printf 'def leave(name):\n    return "Bye, " + name  # by name\n'
}
greet Hi > greet.py
git add greet.py
git commit -qm "Add greet.py"
greet Hello > greet.py
git commit -qam "Say hello"
said="$(git rev-parse HEAD)"
greet Hi > greet.py
open_repo
# Unified, the rows of the changes from 0: the header, the comment, "def greet", -Hello, +Hi, two
# empty lines, "def leave", and the row after the hunk. The part that differs, "ello" of -Hello
# and "i" of +Hi from character 13, after the "H" at 12, is the text's colour over its tint; the
# string around it is a string's.
cat > "$tmp/script" <<SCRIPT
appearance light
rows changes.files 1
click file:greet.py
rows diff.lines 9
textcolor diff.lines 1:0 comment
textcolor diff.lines 1:0 #6a737d
textcolor diff.lines 2:0 keyword
textcolor diff.lines 2:3 text
textcolor diff.lines 2:4 function
textcolor diff.lines 3:4 keyword
textcolor diff.lines 3:4 #d73a49
textcolor diff.lines 3:11 string
textcolor diff.lines 3:12 string
textcolor diff.lines 3:13 text
textcolor diff.lines 3:17 string
textcolor diff.lines 3:29 comment
textcolor diff.lines 4:4 keyword
textcolor diff.lines 4:11 string
textcolor diff.lines 4:13 text
textcolor diff.lines 4:14 string
textcolor diff.lines 4:26 comment
textcolor diff.lines 7:0 keyword
snapshot $out/41a-diff-colors-unified-light
appearance dark
textcolor diff.lines 1:0 #959da5
textcolor diff.lines 3:4 #f97583
textcolor diff.lines 4:11 #ffab70
textcolor diff.lines 4:13 text
snapshot $out/41b-diff-colors-unified-dark
appearance light
# The diff of the commit that said "Hello", in the history: -Hi and +Hello.
select sidebar.history
click commit:$said
click commitFile:greet.py
rows diff.lines 9
textcolor diff.lines 3:4 keyword
textcolor diff.lines 3:13 text
textcolor diff.lines 3:26 comment
textcolor diff.lines 4:11 string
textcolor diff.lines 4:13 text
textcolor diff.lines 4:29 comment
textcolor diff.lines 7:4 function
snapshot $out/41e-diff-colors-history
quit
SCRIPT
session

# Side by side, the rows from 0: the header, the comment, "def greet", -Hello beside +Hi, two
# empty lines, "def leave", and the row after the hunk.
layout split
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
click file:greet.py
rows diff.lines 8
wait diff.right
textcolor diff.lines 1:0 comment
textcolor diff.lines 1r:0 comment
textcolor diff.lines 2r:4 function
textcolor diff.lines 3:4 keyword
textcolor diff.lines 3:11 string
textcolor diff.lines 3:13 text
textcolor diff.lines 3:29 comment
textcolor diff.lines 3r:4 keyword
textcolor diff.lines 3r:11 string
textcolor diff.lines 3r:13 text
textcolor diff.lines 3r:26 comment
textcolor diff.lines 6:0 keyword
textcolor diff.lines 6r:4 function
snapshot $out/41c-diff-colors-split-light
appearance dark
textcolor diff.lines 3r:4 #f97583
textcolor diff.lines 3r:26 #959da5
snapshot $out/41d-diff-colors-split-dark
appearance light
quit
SCRIPT
session
test "$(git status --porcelain)" = " M greet.py"
}

# ---- a diff by words ----
part_words() {
begin words
empty_repo
printf 'the quick brown fox\njumps\nalpha beta\ngamma delta\none\n' > words.txt
git add words.txt
git commit -qm "Add words"
printf 'the slow brown fox\njumps\nalpha beta gamma delta\none\n' > words.txt
open_repo
# Words, chosen in the diff settings. Its rows from 0: the header; "the quickslow brown fox", quick
# removed and slow added; jumps; "alpha beta⏎ gamma delta", the line break removed, over red
# unstruck in the diff's own font, and a space added, which stands for the three lines of its
# change; and one.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
click file:words.txt
rows diff.lines 8
click diff.settings
wait layout:2
click layout:2
closepopover
gone layout:2
rows diff.lines 5
textmark diff.lines 1:0 none
textmark diff.lines 1:4 removed
textmark diff.lines 1:8 removed
textmark diff.lines 1:9 added
textmark diff.lines 1:12 added
textmark diff.lines 1:13 none
textcolor diff.lines 1:4 text
textmark diff.lines 2:0 none
textmark diff.lines 3:9 none
textmark diff.lines 3:10 linebreak
textmark diff.lines 3:11 added
textmark diff.lines 3:12 none
mark diff.lines 0 on
mark diff.lines 1 on
mark diff.lines 2 none
mark diff.lines 3 on
$(light_and_dark $out/42a-words-light $out/42b-words-dark)
# A drag over part of a row selects its text as drawn, the removed words too, and ⌘C copies it.
textdrag diff.lines 1:4 1:13
textselection quickslow
textselected diff.lines 1
textunselected diff.lines 2
$(copies "key cmd+c" quickslow)
# From one row to another, the rows between whole.
textdrag diff.lines 1:14 3:5
textselected diff.lines 2
$(copies "menubar menubar.edit.copy" 'brown fox\njumps\nalpha')
# The removed line break is copied as drawn.
textdrag diff.lines 3:6 3:17
$(copies "key cmd+c" "beta⏎ gamma")
# The gutter's menu of the joined line names the three lines of its change.
rightgutter diff.lines 3
item menu.discardLines Discard 3 Lines
closemenu
# A click in its gutter leaves its whole change out: the file is included in part.
gutter diff.lines 3
mark diff.lines 3 off
mark diff.lines 1 on
mark diff.lines 0 mixed
state include:words.txt mixed
snapshot $out/42c-words-left-out
type commit.summary Take the fox
click commit.submit
expect commit.last Committed: Take the fox
click file:words.txt
rows diff.lines 5
# Unified again: the change left out is two lines removed and one added.
click diff.settings
wait layout:0
click layout:0
closepopover
gone layout:0
rows diff.lines 7
quit
SCRIPT
session
# The commit holds the first change, and none of the lines of the second.
test "$(git show HEAD:words.txt)" = "$(printf 'the slow brown fox\njumps\nalpha beta\ngamma delta\none')"
test "$(git status --porcelain)" = " M words.txt"
grep -q '"unified"' "$tmp/state/state.json"
}

# ---- the diff of an image ----
part_images() {
begin images
empty_repo
# Icons of the system as PNGs of 128 pixels a side, and as a GIF of 48 by 64.
icons=/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources
icon() { sips -s format "$1" -z "$2" "$3" "$icons/$4.icns" --out "$5" > /dev/null; }
icon png 128 128 GenericFolderIcon logo.png
git add logo.png
git commit -qm "Add the logo"
icon png 128 128 ApplicationsFolderIcon logo.png
git commit -qam "Change the logo"
changed="$(git rev-parse HEAD)"
icon png 128 128 DocumentsFolderIcon logo.png
icon gif 64 48 GenericDocumentIcon new.gif
open_repo
# The logo changed: side by side at first, each version under its title with its size, and the
# change of the size under both; then by a swipe, one over the other, and by their difference,
# without the sizes. An image added shows alone, with its size, and no way to compare.
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
click file:logo.png
wait diff.image.compare
segment diff.image.compare 2-up
is diff.image.previous.title Deleted
is diff.image.current.title Added
expect diff.image.previous.caption W: 128px | H: 128px | Size:
expect diff.image.current.caption W: 128px | H: 128px | Size:
expect diff.image.sizeChange Diff:
label diff.image.current Added
gone diff.image.slider
$(light_and_dark $out/43a-images-2-up-light $out/43b-images-2-up-dark)
choose diff.image.compare Swipe
segment diff.image.compare Swipe
wait diff.image.slider
wait diff.image.overlaid
gone diff.image.previous.caption
gone diff.image.sizeChange
snapshot $out/43c-images-swipe
choose diff.image.compare Onion Skin
segment diff.image.compare Onion Skin
wait diff.image.slider
snapshot $out/43d-images-onion-skin
choose diff.image.compare Difference
segment diff.image.compare Difference
gone diff.image.slider
snapshot $out/43e-images-difference
choose diff.image.compare 2-up
wait diff.image.sizeChange
click file:new.gif
is diff.image.current.title Added
expect diff.image.current.caption W: 48px | H: 64px | Size:
gone diff.image.compare
gone diff.image.previous
snapshot $out/43f-images-added
wait sidebar.history
select sidebar.history
click commit:$changed
click commitFile:logo.png
wait diff.image.compare
expect diff.image.previous.caption W: 128px | H: 128px
snapshot $out/43g-images-history
quit
SCRIPT
session
}

# ---- a diff's warnings ----
part_diff_warnings() {
begin diff-warnings
numbers_repo
printf 'one\n' > bidi.txt
git add bidi.txt
git commit -qm "Add bidi"
spelled="$(git rev-parse HEAD~1)"
# A line with U+202E, RIGHT-TO-LEFT OVERRIDE, in a file whose LF line endings git converts to CRLF
# as it checks it out; new.txt, not tracked, has LF line endings too.
git config core.autocrlf true
printf 'one\nis \342\200\256 reversed\n' > bidi.txt
open_repo
# The change warns of both, the control first, a line each over its rows; the file not tracked
# of its line endings alone.
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
click file:bidi.txt
expect diff.warning.0 This diff contains bidirectional Unicode text that may be interpreted
expect diff.warning.1 This file uses 'LF' line endings, but Git is configured to convert them to 'CRLF'
gone diff.warning.2
$(light_and_dark $out/46a-diff-warnings-light $out/46b-diff-warnings-dark)
click file:new.txt
expect diff.warning.0 This file uses 'LF' line endings
gone diff.warning.1
quit
SCRIPT
session
git commit -qam "Reverse" 2> /dev/null
reversed="$(git rev-parse HEAD)"
# Side by side in the history: the commit's file warns of the control, as git reads no file of the
# working tree for it; a commit's file without one warns of nothing.
layout split
cat > "$tmp/script" <<SCRIPT
wait sidebar.history
select sidebar.history
click commit:$reversed
click commitFile:bidi.txt
wait diff.right
expect diff.warning.0 This diff contains bidirectional Unicode text
gone diff.warning.1
$(light_and_dark $out/46c-diff-warnings-history-light $out/46d-diff-warnings-history-dark)
click commit:$spelled
click commitFile:numbers.txt
wait diff.right
gone diff.warning.0
quit
SCRIPT
session
}

# ---- lines that hold a character the text system breaks a line at ----
part_line_breaks() {
begin line-breaks
numbers_repo
seq 1 12 > breaks.txt
git add breaks.txt
git commit -qm "Add breaks"
# Lines 5 to 7 changed: the fifth holds U+2028, LINE SEPARATOR, the sixth a lone CR. Rows of the
# diff, from 0: the header, 2 to 4, -5, -6, -7, the two lines that hold them, +seven, 8 to 10, and
# the row after the hunk, under which 11 and 12 are hidden.
separator="$(printf '\342\200\250')"
printf '%s\n' 1 2 3 4 "five${separator}and a half" "$(printf 'six\rand a half')" seven 8 9 10 11 12 > breaks.txt
open_repo
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
click include:new.txt
state include:new.txt off
click file:breaks.txt
rows diff.lines 14
mark diff.lines 7 on
mark diff.lines 9 on
snapshot $out/47a-line-breaks
# A click in the gutter of +seven leaves it out alone; a double click in its text picks its word,
# and in the text of 10 that one.
gutter diff.lines 9
mark diff.lines 9 off
mark diff.lines 8 on
mark diff.lines 7 on
mark diff.lines 0 mixed
textword diff.lines 9:1
textselection seven
textword diff.lines 12:0
textselection 10
snapshot $out/47b-line-breaks-left-out
type commit.summary Break lines
click commit.submit
expect commit.last Committed: Break lines
quit
SCRIPT
session
# The commit holds the two lines that hold the breaks, and not +seven.
test "$(git show HEAD:breaks.txt)" = "$(printf '%s\n' 1 2 3 4 "five${separator}and a half" \
    "$(printf 'six\rand a half')" 8 9 10 11 12)"
# Files: the lines of HEAD's file, a row each, the fifth copied with its line separator.
cat > "$tmp/script" <<SCRIPT
wait sidebar.files
select sidebar.files
wait files.tree
select treeFile:breaks.txt
expect files.name breaks.txt
textline files.lines 7 8
$(copies "linedrag files.lines 5 5" "key cmd+c" "five${separator}and a half")
snapshot $out/47c-line-breaks-files
quit
SCRIPT
session
}

# ---- the history ----
part_history() {
begin history
history_repo
open_repo
# A session on more commits than a page holds, a merge among them: switch to the history, load
# the next page, find the merge marked, select a commit, and switch back to the changes.
total="$(git rev-list --count HEAD)"
cat > "$tmp/script" <<SCRIPT
wait sidebar.history
select sidebar.history
rows history.commits 50
expect commit:$(git rev-parse HEAD) Commit 60
gone merge:$(git rev-parse HEAD)
scroll history.commits 49
rows history.commits $total
scroll history.commits $((total - 1))
expect commit:$(git rev-list --max-parents=0 HEAD) Add numbers
expect commit:$merge Merge side
wait merge:$merge
help merge:$merge A merge commit
snapshot $out/7-merge
scroll history.commits 0
click commit:$(git rev-parse HEAD~1)
selected history.commits 1
idle
selected history.commits 1
snapshot $out/7-history
wait sidebar.changes
select sidebar.changes
wait changes.filesLabel
wait sidebar.history
snapshot $out/8-changes-again
# The window is titled by the repository. Its snapshots, looked at before a change of its layout:
# in a wide window and in one of 800 points, in the changes and in the history, with the sidebar
# shown and hidden. View › Hide Sidebar and Show Sidebar say what they do; below the width of the
# three panes the sidebar collapses, and showing it makes the window as wide as the three.
title repo
gone sidebar.stash
snapshot $out/8a-window-changes-1100
menubartitle menubar.view.sidebar Hide Sidebar
menubar menubar.view.sidebar
gone sidebar.changes
menubartitle menubar.view.sidebar Show Sidebar
snapshot $out/8b-window-changes-1100-hidden
menubar menubar.view.sidebar
wait sidebar.history
select sidebar.history
wait history.commits
snapshot $out/8c-window-history-1100
key ctrl+cmd+s
gone sidebar.history
snapshot $out/8d-window-history-1100-hidden
key ctrl+cmd+s
wait sidebar.history
width 800
gone sidebar.history
menubartitle menubar.view.sidebar Show Sidebar
snapshot $out/8e-window-history-800-hidden
menubar menubar.view.sidebar
wait sidebar.history
snapshot $out/8f-window-history-800-shown
width 800
gone sidebar.history
key cmd+1
wait changes.filesLabel
snapshot $out/8g-window-changes-800-hidden
menubar menubar.view.sidebar
wait sidebar.changes
$(light_and_dark $out/8h-window-changes-800-shown-light $out/8h-window-changes-800-shown-dark)
width 1100
wait sidebar.changes
# View › Hide Toolbar and Show Toolbar say what they do, and ⌥⌘T does the same.
menubartitle menubar.view.toolbar Hide Toolbar
menubar menubar.view.toolbar
menubartitle menubar.view.toolbar Show Toolbar
snapshot $out/8k-window-changes-1100-no-toolbar
key alt+cmd+t
menubartitle menubar.view.toolbar Hide Toolbar
# The menus of the menu bar: the app menu with Services and the items that hide apps, Edit with
# Delete and Find, View with the toolbar's item, and Branch with Update from main.
menubarmenu GitDesk
item menubar.app.services Services
item menubar.app.hide Hide GitDesk
item menubar.app.hideOthers Hide Others
item menubar.app.showAll Show All
snapshot $out/8l-menubar-app
closemenu
menubarmenu Edit
item menubar.edit.delete Delete
item menubar.edit.findMenu Find
snapshot $out/8m-menubar-edit
closemenu
menubarmenu View
item menubar.view.toolbar Hide Toolbar
item menubar.view.sidebar Hide Sidebar
snapshot $out/8n-menubar-view
closemenu
menubarmenu Branch
item menubar.branch.updateFromDefault Update from main
snapshot $out/8o-menubar-branch
closemenu
# The Repository menu, whose Push and Pull have GitHub Desktop's keys, Print's and Page Setup's in
# Apple's table, which GitDesk doesn't have, and whose Open in Terminal has none.
menubarkey menubar.remote.push cmd+p
menubarkey menubar.remote.pull shift+cmd+p
menubarkey menubar.repository.openInTerminal none
menubarmenu Repository
item menubar.remote.push Push
item menubar.repository.openInTerminal Open in Terminal
snapshot $out/8p-menubar-repository
closemenu
quit
SCRIPT
session
# A commit whose description is longer than its box has the disclosure button beside it, which
# shows it whole and collapses it again; one whose description fits has none, and selecting
# another commit collapses the description, as GitHub Desktop's expander does.
git commit -q --allow-empty -m "Explain the numbers" -m "$(seq -f 'Line %g of why the numbers are spelled.' 1 30)"
git commit -q --allow-empty -m "Short note" -m "One line."
cat > "$tmp/script" <<SCRIPT
wait sidebar.history
select sidebar.history
click commit:$(git rev-parse HEAD~1)
expect history.description Line 30 of why
wait history.descriptionToggle
state history.descriptionToggle off
help history.descriptionToggle Expand
label history.descriptionToggle Expand commit description
$(light_and_dark $out/7a-description-collapsed-light $out/7a-description-collapsed-dark)
click history.descriptionToggle
state history.descriptionToggle on
help history.descriptionToggle Collapse
label history.descriptionToggle Collapse commit description
$(light_and_dark $out/7b-description-expanded-light $out/7b-description-expanded-dark)
click commit:$(git rev-parse HEAD)
expect history.description One line.
gone history.descriptionToggle
snapshot $out/7c-description-short
click commit:$(git rev-parse HEAD~1)
wait history.descriptionToggle
state history.descriptionToggle off
click history.descriptionToggle
state history.descriptionToggle on
click history.descriptionToggle
state history.descriptionToggle off
quit
SCRIPT
session
}

# ---- the pages of one history after another ----
part_history_pages() {
begin history-pages
history_repo
open_repo
# The history scrolled to its second page, then a branch's, then another branch's: each list
# loads its next page at its end.
git branch -q other HEAD~2
git branch -q third HEAD~1
total="$(git rev-list --count HEAD)"
cat > "$tmp/script" <<SCRIPT
wait sidebar.history
select sidebar.history
rows history.commits 50
scroll history.commits 49
rows history.commits $total
click sidebar.refs/heads/other
expect history.title other
rows history.commits 50
scroll history.commits 49
rows history.commits $((total - 2))
click sidebar.refs/heads/third
expect history.title third
rows history.commits 50
scroll history.commits 49
rows history.commits $((total - 1))
quit
SCRIPT
session
}

# ---- the search of the history ----
part_history_search() {
begin history-search
history_repo
open_repo
# The history searched by the text of a message, whatever the case of its letters, finds commits
# past its first page; a prefix of a sha finds its commit; a text that nothing holds says so, and
# Escape lists the history again.
total="$(git rev-list --count HEAD)"
fifth="$(git rev-parse HEAD~55)"
cat > "$tmp/script" <<SCRIPT
wait sidebar.history
select sidebar.history
rows history.commits 50
# Edit › Find › Find… ⌘F, where no text of a diff has the focus, goes to the search field.
click commit:$(git rev-parse HEAD)
key cmd+f
focused history.search
type history.search add
rows history.commits 2
expect history.count 2 commits found
expect commit:$(git rev-list --max-parents=0 HEAD) Add numbers
click commit:$(git rev-list --max-parents=0 HEAD)
selected history.commits 1
snapshot $out/history-search-1-message
type history.search $(echo "$fifth" | cut -c1-8 | tr a-f A-F)
rows history.commits 1
expect commit:$fifth Commit 5
expect history.count 1 commit found
type history.search nothing holds this
rows history.commits 0
expect history.count No commits found
snapshot $out/history-search-2-none
click history.search
key escape
rows history.commits 50
expect history.count $total commits
snapshot $out/history-search-3-cleared
quit
SCRIPT
session
}

# ---- one person's commits in the history ----
part_history_author() {
begin history-author
history_repo
# Three commits of Grace Hopper's among Ada Lovelace's, the newest Ada's.
grace() { GIT_AUTHOR_NAME="Grace Hopper" GIT_AUTHOR_EMAIL=grace@example.com git commit -q --allow-empty -m "$1"; }
grace "Fix the compiler"
git commit -q --allow-empty -m "Commit 61"
grace "Add a debugger"
grace "Fix a moth"
git commit -q --allow-empty -m "Commit 62"
moth="$(git rev-parse HEAD~1)"
total="$(git rev-list --count HEAD)"
open_repo
# A commit's menu lists its author's commits alone, under a bar that names them, the count theirs;
# the search finds among them, a text none of theirs holds says so, and the bar's button and View's
# item list everyone's again.
cat > "$tmp/script" <<SCRIPT
wait sidebar.history
select sidebar.history
rows history.commits 50
gone history.authorFilter
menubardisabled menubar.history.author.clear
rightclick commit:$moth
item menu.authorCommits Show Commits by Grace Hopper
snapshot $out/history-author-1-menu
pick menu.authorCommits
expect history.authorFilter Commits by Grace Hopper
rows history.commits 3
expect history.count 3 commits by Grace Hopper
expect commit:$moth Fix a moth
click commit:$moth
selected history.commits 1
$(light_and_dark $out/history-author-2-light $out/history-author-2-dark)
# Her commit's menu has no item of hers while the list holds her commits.
rightclick commit:$moth
item menu.copySha
noitem menu.authorCommits
closemenu
type history.search fix
rows history.commits 2
expect history.count 2 commits by Grace Hopper
expect history.authorFilter Commits by Grace Hopper
type history.search nothing holds this
rows history.commits 0
expect history.count No commits by Grace Hopper
snapshot $out/history-author-3-none
click history.author.clear
gone history.authorFilter
expect history.count No commits found
click history.search
key escape
rows history.commits 50
expect history.count $total commits
rightclick commit:$moth
pick menu.authorCommits
rows history.commits 3
menubar menubar.history.author.clear
gone history.authorFilter
rows history.commits 50
expect history.count $total commits
menubardisabled menubar.history.author.clear
quit
SCRIPT
session
}

# ---- the graph of the history ----
part_history_graph() {
begin history-graph
numbers_repo
# A branch, feature, made beside main and merged into it, then topic, merged too: each commit an
# hour after the one before, so the order by date puts main's commits between feature's.
at=$(( $(date +%s) + 60 ))
dated() {
    GIT_AUTHOR_DATE="@$at +0000" GIT_COMMITTER_DATE="@$at +0000" "$@"
    at=$((at + 3600))
}
git checkout -q -b feature
dated git commit -q --allow-empty -m "Start the feature"
git checkout -q main
dated git commit -q --allow-empty -m "Fix a typo"
git checkout -q feature
dated git commit -q --allow-empty -m "Finish the feature"
git checkout -q main
dated git commit -q --allow-empty -m "Update the docs"
dated git merge -q --no-ff -m "Merge feature" feature
merge="$(git rev-parse HEAD)"
git checkout -q -b topic
dated git commit -q --allow-empty -m "Try an idea"
git checkout -q main
dated git commit -q --allow-empty -m "Release 1.0"
dated git merge -q --no-ff -m "Merge topic" topic
open_repo
# The graph beside the commits, with View's options checked as they are: by date, then by
# topology, light and dark; then hidden, and shown again.
cat > "$tmp/script" <<SCRIPT
wait sidebar.history
select sidebar.history
rows history.commits 10
wait graph:$merge
expect commit:$merge Merge feature
menubarmenu View
item menubar.history.graph.toggle Show Commit Graph
checked menubar.history.graph.toggle
checked menubar.history.order.set.date
item menubar.history.order.set.topology Sort Commits by Topology
snapshot $out/history-graph-1-menu
closemenu
$(light_and_dark $out/history-graph-2-date-light $out/history-graph-2-date-dark)
menubar menubar.history.order.set.topology
menubarmenu View
checked menubar.history.order.set.topology
closemenu
rows history.commits 10
$(light_and_dark $out/history-graph-3-topology-light $out/history-graph-3-topology-dark)
menubar menubar.history.graph.toggle
gone graph:$merge
expect commit:$merge Merge feature
snapshot $out/history-graph-4-hidden
menubar menubar.history.graph.toggle
wait graph:$merge
menubar menubar.history.order.set.date
menubarmenu View
checked menubar.history.order.set.date
closemenu
quit
SCRIPT
session
# The options are kept: the next session lists the history by date with the graph.
cat > "$tmp/script" <<SCRIPT
wait sidebar.history
select sidebar.history
rows history.commits 10
menubarmenu View
checked menubar.history.graph.toggle
checked menubar.history.order.set.date
closemenu
quit
SCRIPT
session
}

# ---- the links of a commit's message ----
part_commit_links() {
begin commit-links
numbers_repo
# origin is on github.com, which a fetch reaches as a bare repository of the part's folder.
git init -q --bare "$tmp/remote.git"
git config --global url."$tmp/remote.git".insteadOf https://github.com/ada/engine.git
git remote add origin https://github.com/ada/engine.git
issue="$(git issue create -l todo "Links in a message" | created)"
short="$(printf %.7s "$issue")"
git commit -q --allow-empty -m "Fix the list (#12)" -m "Builds $short. Thanks @grace!
See https://example.com/notes"
first="$(git rev-parse HEAD)"
# Two issues on the forge of the only mirror of .gitissuez, whose alias is gh: 40 and 41 there, as
# a mirror records an issue it exported, by an update of its Provider-ID alone.
printf '[mirror "github"]\n    url = github:ada/engine\n    alias = gh\n' > .gitissuez
git add .gitissuez
forty="$(on_forge "On the forge" github:ada/engine 40)"
forty_one="$(on_forge "Numbered there too" github:ada/engine 41)"
git commit -q -m "Close gh#40 and #41" -m "See #40."
open_repo
# The summary's issue of github.com, the description's person and address open in the browser,
# which the script answers in place of one, once as refused; the id of an issue of `git issue`
# selects it in the area Issues, and so do its ids on the forge, `#41` of the default mirror's on
# github.com too, the row and the detail showing them.
cat > "$tmp/script" <<SCRIPT
wait sidebar.history
select sidebar.history
click commit:$first
expect history.summary Fix the list (#12)
expect history.description See https://example.com/notes
$(light_and_dark $out/commit-links-1-light $out/commit-links-1-dark)
link history.summary #12
browser https://github.com/ada/engine/issues/12
link history.description @grace
browser https://github.com/grace
link history.description https://example.com/notes
browserrefuses https://example.com/notes No browser is set.
expect dialog.title Couldn't Open the Link
expect error.cause No browser is set.
snapshot $out/commit-links-2-refused
click dialog.submit
gone dialog.title
link history.description $short
rowselected issue:$issue
expect issue.title Links in a message
snapshot $out/commit-links-3-issue
select sidebar.history
click commit:$(git rev-parse HEAD)
expect history.summary Close gh#40 and #41
link history.summary gh#40
rowselected issue:$forty
expect issue.title On the forge
expect issue.forgeIds gh#40
expect issue:$forty.forgeIds gh#40
snapshot $out/commit-links-4-forge
select sidebar.history
click commit:$(git rev-parse HEAD)
link history.summary #41
rowselected issue:$forty_one
expect issue.title Numbered there too
select sidebar.history
click commit:$(git rev-parse HEAD)
link history.description #40
rowselected issue:$forty
quit
SCRIPT
session
}

# ---- the references of a commit's message, drawn as chips ----
part_history_references() {
begin history-references
mirrored_repo
issue="$(git issue create -l todo "Spell the numbers" | created)"
ishort="$(printf %.7s "$issue")"
# numbers.txt modified: a change of the status, which the core knows without the area Files.
echo 401 >> numbers.txt
# A summary that refers to the issue and the file; a description that refers to Ada, the file and
# the commit, and again to the commit at the end of a paragraph long enough to wrap; and to what
# the window knows none of.
git commit -q --allow-empty -m "Fix #$ishort in numbers.txt" -m "Ada @ada-l changed numbers.txt in $short.

The words of this sentence go on for long enough that the line breaks well before its end, \
which is where it refers to the commit once more, $short

Unknown: #fffffff, @nobody, gone.txt and fffffff."
cited="$(git rev-parse HEAD)"
open_repo
# The issues are read first, whose logins name Ada. Each reference the core knows is a chip, its
# help what the core says of it, and what it knows none of text. The summary's chip of the issue
# selects it in the area Issues, its chip of the file shows it in the area Files; the
# description's chip of Ada shows her commits, its commit's selects that commit; Tab from the
# words before the file's chip selects it, and the commit's next, which Return follows. A drag
# over the first line copies the chips as their words.
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
select sidebar.issues
wait issue:$issue
select sidebar.history
click commit:$cited
expect history.summary Fix #$ishort in numbers.txt
chips history.summary #$ishort numbers.txt
chips history.description @ada-l numbers.txt $short $short
expect history.description Unknown: #fffffff, @nobody, gone.txt and fffffff.
chiphelp history.summary #$ishort Spell the numbers
chiphelp history.summary numbers.txt numbers.txt
chiphelp history.description @ada-l ada@example.com
chiphelp history.description $short Spell a number
$(light_and_dark $out/history-references-1-light $out/history-references-1-dark)
link history.summary #$ishort
rowselected issue:$issue
expect issue.title Spell the numbers
select sidebar.history
click commit:$cited
expect history.summary Fix #$ishort in numbers.txt
link history.summary numbers.txt
wait files.name
expect files.name numbers.txt
select sidebar.history
click commit:$cited
expect history.summary Fix #$ishort in numbers.txt
link history.description @ada-l
expect history.authorFilter Commits by Ada Lovelace
select commit:$cited
expect history.summary Fix #$ishort in numbers.txt
link history.description $short
rowselected commit:$spelled
expect history.summary Spell a number
select commit:$cited
expect history.summary Fix #$ishort in numbers.txt
textfind history.description changed
key tab
key tab
key return
rowselected commit:$spelled
expect history.summary Spell a number
select commit:$cited
expect history.summary Fix #$ishort in numbers.txt
linedrag history.description 1 1
$(copies "key cmd+c" "Ada @ada-l changed numbers.txt in $short.")
width 760
snapshot $out/history-references-2-narrow
quit
SCRIPT
session
}

# ---- the reflog ----
part_reflog() {
begin reflog
numbers_repo
open_repo
# A commit undone, which no branch holds: the reflog lists it, a branch is made at it, and the
# branch is reset to another entry once that is confirmed.
spelled="$(git rev-parse HEAD)"
# No change, so the new branch is checked out without asking what to do with one.
rm new.txt
printf 'parse\nthe numbers\n' > parser.txt
git add parser.txt
git commit -q -m "Fix the parser"
lost="$(git rev-parse HEAD)"
git reset -q --hard HEAD~1
cat > "$tmp/script" <<SCRIPT
wait sidebar.reflog
select sidebar.reflog
wait reflog.entries
rows reflog.entries 4
expect reflog.count 4 entries
expect entry:0 reset: moving to HEAD~1
expect entry:1 commit: Fix the parser
expect reflog.placeholder No entry selected
snapshot $out/reflog-1-list
# The Commit menu has the items of an entry's menu, dimmed while no entry is selected.
menubardisabled menubar.reflog.createBranch
menubarhelp menubar.reflog.reset Select an entry of the reflog
click entry:1
selected reflog.entries 1
expect history.summary Fix the parser
expect reflog.moved commit: Fix the parser
# The files of the entry's commit, and the diff of the one picked, as the history shows them.
rows reflog.files 1
is reflog.filesLabel 1 changed file
click commitFile:parser.txt
rows diff.lines 3
expect diff.name:parser.txt parser.txt
snapshot $out/reflog-2-entry
rightclick entry:1
item menu.reflogCreateBranch Create Branch from Entry…
item menu.reflogReset Reset to Entry…
snapshot $out/reflog-3-menu
pick menu.reflogCreateBranch
wait field:name
type field:name parser
wait dialog.submit
click dialog.submit
gone dialog.title
holds test "\$(git rev-parse parser)" = $lost
rows reflog.entries 5
# Commit › Reset to Entry… resets to the entry selected, as the entry's menu does.
click entry:3
selected reflog.entries 1
menubarmenu Commit
item menubar.reflog.createBranch Create Branch from Entry…
item menubar.reflog.reset Reset to Entry…
snapshot $out/reflog-3b-commit-menu
closemenu
menubar menubar.reflog.reset
expect dialog.title Reset to Entry
expect dialog.submit Reset
snapshot $out/reflog-4-reset
click dialog.submit
gone dialog.title
holds test "\$(git rev-parse parser)" = $spelled
rows reflog.entries 6
# View › Show Reflog in Sidebar, checked, hides the Reflog: the sidebar lists it no more, View ›
# Reflog is dimmed, and the window shows the History; chosen again, the row is back.
menubarmenu View
checked menubar.sidebar.reflog.toggle
item menubar.sidebar.reflog.toggle Show Reflog in Sidebar
closemenu
menubar menubar.sidebar.reflog.toggle
gone sidebar.reflog
wait history.commits
holds grep -Eq '"showReflog": ?false' $tmp/state/state.json
menubardisabled menubar.area.select.reflog
menubarmenu View
unchecked menubar.sidebar.reflog.toggle
checked menubar.sidebar.issues.toggle
snapshot $out/reflog-5-view-menu
closemenu
snapshot $out/reflog-6-hidden
menubar menubar.sidebar.reflog.toggle
wait sidebar.reflog
holds grep -Eq '"showReflog": ?true' $tmp/state/state.json
menubar menubar.area.select.reflog
wait reflog.entries
quit
SCRIPT
session
}

# ---- the files of the last commit ----
part_files() {
begin files
lines_repo
mkdir -p src/lib
printf 'const one = 1;\nfunction two() {\n  return "two";\n}\n' > src/app.js
printf 'export const x = 1;\n' > src/lib/util.ts
printf 'a\000b\n' > logo.bin
git add src logo.bin
git commit -qm "Add the app"
open_repo
# HEAD's files: src closed over lines.txt, logo.bin and numbers.txt; new.txt, not committed, is
# none of them. src opened holds lib before app.js; a file selected shows its lines beside the
# commits that last changed them.
cat > "$tmp/script" <<SCRIPT
wait sidebar.files
select sidebar.files
wait files.tree
expect files.count 5 files
rows files.tree 4
expect files.placeholder Select a file to see its lines
snapshot $out/files-1-tree
click treeFile:src
rows files.tree 6
rowselected treeFile:src
# The arrow keys pass a folder, open it and enter it: Down selects lib, which stays shut, Right
# opens it, Down selects its file, which shows; Up passes back over lib, Left shuts it.
key down
rowselected treeFile:src/lib
rows files.tree 6
key right
rows files.tree 7
key down
rowselected treeFile:src/lib/util.ts
expect files.name util.ts
key down
expect files.name app.js
key up
key up
rowselected treeFile:src/lib
rows files.tree 7
expect files.name util.ts
key left
rows files.tree 6
rowselected treeFile:src/lib
select treeFile:src/app.js
expect files.name app.js
expect files.folder src/
textline files.lines 2 function two() {
wait blame:1
expect blame:1 Ada Lovelace
expect blame:2 Add the app
help blame:3 Add the app
$(light_and_dark $out/files-2-file $out/files-2a-file-dark)
# A drag from the first line to the end of the second selects across them, beside their gutter;
# Copy copies the two lines.
$(copies "linedrag files.lines 1 2" "key cmd+c" 'const one = 1;\nfunction two() {')
snapshot $out/files-2b-selection
# Edit › Find… opens the find bar over the lines, which finds as a person types.
menubar menubar.edit.find
findtype two
snapshot $out/files-2c-find
key escape
select treeFile:logo.bin
expect files.placeholder This is a binary file
snapshot $out/files-3-binary
rightclick treeFile:src/app.js
item menu.copyPath Copy File Path
item menu.fileHistory Show File History
snapshot $out/files-4-menu
pick menu.fileHistory
expect history.fileHistory History of src/app.js
rows history.commits 1
key cmd+6
wait files.tree
quit
SCRIPT
session
}

# ---- the blame of a file named from outside GitDesk ----
part_blame() {
begin blame
lines_repo
open_repo
# What `gitdesk blame lines.txt` hands the app: the file selected in the area Files, its lines
# beside the commit that last changed them, "Add lines" for each, as "Remove five" took a line out
# and changed none; the blame hidden and shown again; a click in the gutter of the first shows that
# commit selected in the history.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
handed x-gitdesk://open?path=$tmp/repo/lines.txt&show=blame
wait files.lines
expect files.name lines.txt
textline files.lines 5 6
wait blame:1
expect blame:2 Add lines
help blame:3 Add lines
snapshot $out/blame-1-file
# View › Hide Blame hides the commits of the gutter, the numbers staying, and the lines take their
# width; the header's button, Show Blame then, shows them again. The header's Hide Blame hides them,
# and View's Show Blame shows them again.
menubartitle menubar.files.blame.toggle Hide Blame
is files.blame.toggle Hide Blame
menubar menubar.files.blame.toggle
gone blame:1
is files.blame.toggle Show Blame
menubartitle menubar.files.blame.toggle Show Blame
textline files.lines 5 6
snapshot $out/blame-2-hidden
click files.blame.toggle
wait blame:1
expect blame:2 Add lines
is files.blame.toggle Hide Blame
click files.blame.toggle
gone blame:1
menubar menubar.files.blame.toggle
wait blame:1
expect blame:2 Add lines
menubartitle menubar.files.blame.toggle Hide Blame
click blame:1
wait history.commits
expect history.summary Add lines
snapshot $out/blame-3-commit
quit
SCRIPT
session
}

# ---- the files of a commit, with nothing checked out ----
part_files_at_commit() {
begin files-at-commit
lines_repo
added="$(git rev-parse HEAD~1)"
short="$(git rev-parse --short=7 HEAD~1)"
open_repo
# A commit's menu shows the files as they were at it: lines.txt with its line 5, which the commit
# after it removed, beside the commit of each line, under a bar that names the commit; Show
# Current Files shows HEAD's again, the file still selected. Nothing is checked out.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.history
wait history.count
rightclick commit:$added
item menu.viewFiles View Repository at Commit
snapshot $out/files-at-commit-1-menu
pick menu.viewFiles
wait files.tree
expect files.atCommit Files of $short Add lines
expect files.end Show Current Files
select treeFile:lines.txt
textline files.lines 5 5
wait blame:1
expect blame:2 Add lines
$(light_and_dark $out/files-at-commit-2-file $out/files-at-commit-2a-file-dark)
click files.end
gone files.atCommit
expect files.name lines.txt
textline files.lines 5 6
snapshot $out/files-at-commit-3-current
quit
SCRIPT
session
test "$(git rev-parse HEAD)" != "$added"
test "$(git symbolic-ref --short HEAD)" = main
}

# ---- the authors ----
# An empty commit titled $4, of the author named $1 with the address $2, at noon of the Monday $3
# weeks after 2026-01-05.
commit_by() {
    at=$((1767614400 + $3 * 604800))
    GIT_AUTHOR_NAME="$1" GIT_AUTHOR_EMAIL="$2" GIT_AUTHOR_DATE="@$at +0000" GIT_COMMITTER_DATE="@$at +0000" \
        git commit -q --allow-empty -m "$4"
}

part_authors() {
begin authors
empty_repo
# Commits of the weeks from Monday, 2026-01-05: Ada's in the first, second and fourth, none in the
# third; Grace's in the second and third; Margaret's one in the third.
commit_by "Ada Lovelace" ada@example.com 0 "Start the engine"
commit_by "Ada Lovelace" ada@example.com 0 "Add the cards"
commit_by "Ada Lovelace" ada@example.com 1 "Read the cards"
commit_by "Grace Hopper" grace@example.com 1 "Add a compiler"
commit_by "Grace Hopper" grace@example.com 2 "Fix a moth"
commit_by "Margaret Hamilton" margaret@nasa.example 2 "Land softly"
commit_by "Ada Lovelace" ada@example.com 3 "Note the numbers"
commit_by "Ada Lovelace" ada@example.com 3 "Add a loop"
commit_by "Ada Lovelace" ada@example.com 3 "Bernoulli numbers"
# Ada's issue, assigned to Katherine, who wrote no commit: the issues alone name her.
git issue create -a katherine@example.com "Check the orbit" > /dev/null
open_repo
# The authors, most commits first, then Katherine by her address; the search narrows them by name
# and by address, and says so where it finds no one; Ada's page counts her commits and her issue,
# and charts her four weeks, the third without a commit; Katherine's says she has none.
cat > "$tmp/script" <<SCRIPT
wait sidebar.authors
select sidebar.authors
wait authors.list
rows authors.list 4
is authors.count 4 authors
expect author:0 Ada Lovelace
expect authorEmail:0 ada@example.com
is authorCommits:0 6 commits
expect author:1 Grace Hopper
is authorCommits:1 2 commits
expect author:2 Margaret Hamilton
expect author:3 katherine@example.com
is authorCommits:3 No commits
expect authors.placeholder No author selected
selected authors.list 0
snapshot $out/authors-1-list
type authors.search grace
rows authors.list 1
is authors.count 1 of 4 authors
expect author:1 Grace Hopper
type authors.search nasa
rows authors.list 1
expect author:2 Margaret Hamilton
type authors.search nobody
rows authors.list 0
expect authors.noMatch No authors match
snapshot $out/authors-2-search
click authors.search
key escape
rows authors.list 4
gone authors.noMatch
select author:0
rowselected author:0
is author.name Ada Lovelace
is author.email ada@example.com
is author.commits 6 commits
is author.issues 1 issue worked on
is author.summary 6 commits in 3 weeks, from 2026-01-05 to 2026-01-26
label author.chart 6 commits in 3 weeks
axchildren author.chart 4
axchild author.chart 0 Week of 2026-01-05: 2 commits
axchild author.chart 2 Week of 2026-01-19: No commits
axchild author.chart 3 Week of 2026-01-26: 3 commits
gone author.chartNote
$(light_and_dark $out/authors-3-page-light $out/authors-3-page-dark)
# A click under the last author keeps the author selected, with their page.
clickbelow authors.list
rowselected author:0
is author.name Ada Lovelace
# The search keeps the author selected where it still lists them.
type authors.search ada
rows authors.list 1
rowselected author:0
is author.name Ada Lovelace
click authors.search
key escape
rows authors.list 4
select author:2
is author.name Margaret Hamilton
is author.summary 1 commit in the week of 2026-01-19
axchildren author.chart 1
is author.issues No issues worked on
select author:3
is author.name katherine@example.com
is author.commits No commits
is author.issues 1 issue worked on
is author.chartNote No commits
gone author.chart
$(light_and_dark $out/authors-4-no-commits-light $out/authors-4-no-commits-dark)
menubar menubar.area.select.changes
wait changes.filesLabel
menubar menubar.area.select.authors
wait authors.list
rowselected author:3
quit
SCRIPT
session
}

# ---- every ref ----
part_refs() {
begin refs
numbers_repo
git branch first HEAD~1
git tag v1.0 HEAD~1
git tag -a -m "Release 1.1" v1.1
git notes add -m "Checked by hand" HEAD
git stash push -q -u -m "Half a change"
git issue create "Check the orbit" > /dev/null
issue="$(git for-each-ref --format='%(refname)' refs/issues/)"
git update-ref refs/trees/root "$(git rev-parse 'HEAD^{tree}')"
short="$(git rev-parse --short=7 HEAD)"
added="$(git rev-parse HEAD~1)"
spelled="$(git rev-parse HEAD)"
note="$(git rev-parse refs/notes/commits)"
open_repo
# The area is hidden at first: View's item, unchecked, shows it after Authors, ⌘8, and the
# settings keep it. HEAD is first, naming main, then the groups: the branches, the tags, the
# others as git sorts them and the stash, right under refs/, last; a tree and an annotated tag
# say their kind, which a commit doesn't.
cat > "$tmp/script" <<SCRIPT
gone sidebar.refs
menubardisabled menubar.area.select.refs
menubarkey menubar.area.select.refs cmd+8
menubarmenu View
unchecked menubar.sidebar.refs.toggle
item menubar.sidebar.refs.toggle Show Refs in Sidebar
closemenu
menubar menubar.sidebar.refs.toggle
wait sidebar.refs
holds grep -Eq '"showRefs": ?true' $tmp/state/state.json
help sidebar.refs Show every ref of the repository
select sidebar.refs
wait refs.list
rows refs.list 15
is refs.title Refs
is refs.count 9 refs
is ref:HEAD HEAD
is refTarget:HEAD refs/heads/main
is refSha:HEAD $short
is refSubject:HEAD Spell a number
is refGroup:refs/heads/ refs/heads/
is refGroupCount:refs/heads/ 2 refs
is ref:refs/heads/main main
gone refTarget:refs/heads/main
gone refKind:refs/heads/main
is refGroupCount:refs/tags/ 2 refs
is ref:refs/tags/v1.0 v1.0
is refSubject:refs/tags/v1.0 Add numbers
gone refKind:refs/tags/v1.0
is refKind:refs/tags/v1.1 tag
is refSubject:refs/tags/v1.1 Spell a number
is refSubject:$issue Check the orbit
is ref:refs/notes/commits commits
is refKind:refs/trees/root tree
is refGroup:refs/ refs/
is ref:refs/stash stash
expect refSubject:refs/stash Half a change
$(light_and_dark $out/refs-1-list-light $out/refs-1-list-dark)
# A group closed and opened again by its disclosure control.
disclose refGroup:refs/tags/
rows refs.list 13
gone ref:refs/tags/v1.0
disclose refGroup:refs/tags/
rows refs.list 15
reveal ref:refs/tags/v1.0
# The search narrows the refs by name and by subject, and says so where it finds none.
type refs.search v1
rows refs.list 3
is refs.count 2 of 9 refs
is refGroupCount:refs/tags/ 2 refs
type refs.search orbit
rows refs.list 2
is refs.count 1 of 9 refs
is refSubject:$issue Check the orbit
type refs.search nothing-here
rows refs.list 0
expect refs.noMatch No refs match
snapshot $out/refs-2-no-match
click refs.search
key escape
rows refs.list 15
gone refs.noMatch
# A ref's menu copies its full name and the SHA of what it points at, onto the user's clipboard.
run printf nothing | pbcopy
rightclick ref:refs/notes/commits
item menu.copyRefName Copy Ref Name
item menu.copyRefSha Copy SHA
snapshot $out/refs-3-menu
pick menu.copyRefName
pasteboard refs/notes/commits
rightclick ref:refs/notes/commits
pick menu.copyRefSha
pasteboard $note
# A branch's row shows its history, and a tag's its commit selected in the history.
click ref:refs/heads/first
expect history.title first
expect commit:$added Add numbers
gone commit:$spelled
snapshot $out/refs-4-branch
key cmd+8
wait refs.list
click ref:refs/tags/v1.0
rowselected commit:$added
expect history.summary Add numbers
snapshot $out/refs-5-tag
menubar menubar.area.select.changes
wait changes.filesLabel
key cmd+8
wait refs.list
rows refs.list 15
quit
SCRIPT
session
}

# ---- the history of a file ----
part_file_history() {
begin file-history
lines_repo
# lines.txt renamed to counted.txt, changed in a commit, and changed again in the working tree.
git mv lines.txt counted.txt
git commit -qm "Rename lines"
seq 1 31 | sed '5d' > counted.txt
git commit -qam "Count to 31"
added="$(git rev-parse HEAD~3)"
newest="$(git rev-parse HEAD)"
echo 32 >> counted.txt
open_repo
# A changed file's menu shows its history: the commits that changed it, the rename followed, and
# one selected shows the file's diff under the name it had there; the search field searches them,
# and Show All Commits lists every commit again. A file of a commit shows it from the menu bar.
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
rightclick file:counted.txt
item menu.fileHistory Show File History
pick menu.fileHistory
expect history.fileHistory History of counted.txt
rows history.commits 4
expect history.count 4 commits
expect commit:$added Add lines
click commit:$added
expect diff.name:lines.txt lines.txt
gone history.filesLabel
snapshot $out/file-history-1-renamed
type history.search remove
rows history.commits 1
expect history.count 1 commit found
click history.search
key escape
rows history.commits 4
click fileHistory.end
gone history.fileHistory
rows history.commits 6
click commit:$newest
click commitFile:counted.txt
menubar menubar.file.history
expect history.fileHistory History of counted.txt
rows history.commits 4
$(light_and_dark $out/file-history-2-light $out/file-history-2-dark)
quit
SCRIPT
session
}

# ---- the commits related to an issue ----
part_issue_commits() {
begin issue-commits
numbers_repo
issue="$(git issue create -l todo "Related commits" | created)"
other="$(git issue create "Nothing names it" | created)"
short="$(printf %.7s "$issue")"
git commit -q --allow-empty -m "Start on $short"
named="$(git rev-parse HEAD)"
# More commits after it than a page of the history holds: the commits loaded first don't hold it.
for n in $(seq 1 55); do git commit -q --allow-empty -m "Commit $n"; done
git commit -q --allow-empty -m "Draw the commits of an issue"
fix="$(git rev-parse HEAD)"
git issue close "$issue" --fixed-by "$(printf %.7s "$fix")" > /dev/null
open_repo
# The detail of the closed issue lists the commit it was closed with, marked, and the one whose
# message names it by its id; a click on each selects it in the history: the newest among the
# commits loaded, the older one by a search of the history by its sha. An issue that nothing
# names has no such section.
cat > "$tmp/script" <<SCRIPT
wait sidebar.issues
select sidebar.issues
choose issues.state Closed
segment issues.state Closed
select issue:$issue
rowselected issue:$issue
expect issue.commits.label Commits
expect issue.commit:$fix Draw the commits of an issue
expect issue.commit:$fix.fixes Fixed by
expect issue.commit:$named Start on $short
expect issue.commit:$named.author Ada Lovelace
$(light_and_dark $out/issue-commits-1-light $out/issue-commits-1-dark)
click issue.commit:$fix
wait history.summary
expect history.summary Draw the commits of an issue
rowselected commit:$fix
is history.search
snapshot $out/issue-commits-2-loaded
select sidebar.issues
rowselected issue:$issue
click issue.commit:$named
expect history.summary Start on $short
is history.search $named
expect history.count 1 commit found
rowselected commit:$named
snapshot $out/issue-commits-3-searched
select sidebar.issues
choose issues.state Open
segment issues.state Open
select issue:$other
expect issue.title Nothing names it
gone issue.commits.label
quit
SCRIPT
session
}

# ---- the branches of the sidebar ----
part_branches() {
begin branches
history_repo
open_repo
# Branches with slashes, in folders of the tree: the folders start closed and open by a click,
# the branch checked out is marked, by a checkmark and a background, a row's marks give way in a
# narrow sidebar, and selecting a branch shows its history, titled by it, until History is
# selected again. The changed file comes along each checkout: by a double click, by the row's
# menu, by ⇧⌘K and by Branch › Check Out, the last back to main.
git branch -q feature/a HEAD~2
git branch -q feature/b/c HEAD~1
git branch -q release-next HEAD~3
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
expect sidebar.branches Branches
wait sidebar.refs/heads/main.current
gone sidebar.refs/heads/main.symbol
wait sidebar.refs/heads/release-next.symbol
gone sidebar.refs/heads/release-next.current
# The branch checked out has a dark background, and it alone.
wait sidebar.refs/heads/main.background
gone sidebar.refs/heads/release-next.background
# The group closes and opens by its header's disclosure control, light and dark.
$(light_and_dark $out/8q-sidebar-open-light $out/8q-sidebar-open-dark)
appearance dark
disclose sidebar.branches
gone sidebar.refs/heads/main
wait sidebar.branches
snapshot $out/8r-sidebar-closed-dark
appearance light
snapshot $out/8r-sidebar-closed-light
disclose sidebar.branches
wait sidebar.refs/heads/main.current
# A row shows its marks while the sidebar has room for the whole name beside them, and none at
# the sidebar's least width, where the name comes first; its help names it all the same.
sidebarwidth 280
wait sidebar.refs/heads/main.default
expect sidebar.refs/heads/main.default Default
gone sidebar.refs/heads/main.notPublished
help sidebar.refs/heads/main main
wait sidebar.refs/heads/release-next
gone sidebar.refs/heads/release-next.notPublished
sidebarwidth 180
gone sidebar.refs/heads/release-next.notPublished
wait sidebar.refs/heads/release-next
help sidebar.refs/heads/release-next release-next
sidebarwidth 280
gone sidebar.refs/heads/release-next.notPublished
sidebarwidth 200
wait sidebar.refs/heads/feature/
gone sidebar.refs/heads/feature/a
click sidebar.refs/heads/feature/
wait sidebar.refs/heads/feature/a
wait sidebar.refs/heads/feature/b/
gone sidebar.refs/heads/feature/b/c
click sidebar.refs/heads/feature/b/
wait sidebar.refs/heads/feature/b/c
help sidebar.refs/heads/feature/b/c feature/b/c
gone sidebar.refs/heads/feature/a.current
gone sidebar.refs/heads/feature/a.default
rowunselected sidebar.refs/heads/feature/
# Selecting a branch shows its history, and leaves the checkout as it is.
click sidebar.refs/heads/feature/a
rowselected sidebar.refs/heads/feature/a
rowunselected sidebar.changes
expect history.title feature/a
expect commit:$(git rev-parse feature/a) Commit 58
gone commit:$(git rev-parse HEAD)
wait sidebar.refs/heads/main.current
# The branch selected is told apart from the branch checked out, which keeps its background.
wait sidebar.refs/heads/main.background
gone sidebar.refs/heads/feature/a.background
menubartitle menubar.branch.checkoutSelected Check Out feature/a
$(light_and_dark $out/8i-window-history-branch-1100 $out/8i-window-history-branch-1100-dark)
select sidebar.history
rowselected sidebar.history
rowunselected sidebar.refs/heads/feature/a
expect history.title main
expect commit:$(git rev-parse HEAD) Commit 60
menubartitle menubar.branch.checkoutSelected Check Out Branch
select sidebar.changes
wait changes.filesLabel
snapshot $out/8j-window-changes-branches-1100
# A double click checks a branch out.
doubleclick sidebar.refs/heads/feature/a
$(switch_bringing_changes)
wait sidebar.refs/heads/feature/a.current
gone sidebar.refs/heads/main.current
expect history.title feature/a
# The background goes with the checkout; on the row selected the selection alone is drawn.
rowselected sidebar.refs/heads/feature/a
gone sidebar.refs/heads/feature/a.background
gone sidebar.refs/heads/main.background
# The row's menu checks its branch out; the default branch's has no Delete….
rightclick sidebar.refs/heads/main
item menu.checkOut Check Out
item menu.checkoutInWorktree
item menu.renameBranch Rename
item menu.copyBranchName Copy Branch Name
item menu.pinBranch Pin
item menu.parentBranch Parent Branch
menu 8
pick menu.checkOut
$(switch_bringing_changes)
wait sidebar.refs/heads/main.current
select sidebar.changes
expect changes.branchLabel Branch: main
wait sidebar.refs/heads/main.background
gone sidebar.refs/heads/feature/a.background
rightclick sidebar.refs/heads/feature/b/c
item menu.deleteBranch Delete
menu 10
closemenu
# Branch › Check Out by its key checks out the branch shown, which stays selected.
click sidebar.refs/heads/feature/b/c
expect history.title feature/b/c
menubartitle menubar.branch.checkoutSelected Check Out feature/b/c
key cmd+shift+k
$(switch_bringing_changes)
wait sidebar.refs/heads/feature/b/c.current
rowselected sidebar.refs/heads/feature/b/c
gone sidebar.refs/heads/feature/b/c.background
expect history.title feature/b/c
click sidebar.refs/heads/main
expect history.title main
wait sidebar.refs/heads/feature/b/c.background
gone sidebar.refs/heads/main.background
menubar menubar.branch.checkoutSelected
$(switch_bringing_changes)
wait sidebar.refs/heads/main.current
rowselected sidebar.refs/heads/main
gone sidebar.refs/heads/main.background
quit
SCRIPT
session
test "$(git branch --show-current)" = "main"
test "$(git status --porcelain)" = "?? new.txt"
}

# ---- a folder of branches that opens by its triangle ----
part_branch_folders() {
begin branch-folders
published_repo
open_repo
# A folder opened by its triangle draws its rows each in its own place at once: its branch under
# it, and the branches and the remote after it, each a row further down, not over another.
git branch -q export/pdf HEAD~1
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/heads/feature.current
wait sidebar.refs/remotes/origin/
wait sidebar.refs/heads/export/
gone sidebar.refs/heads/export/pdf
disclose sidebar.refs/heads/export/
wait sidebar.refs/heads/export/pdf
# The repository has a remote, which lacks the branch export/pdf: its row has the mark, and a
# branch the remote has has none.
sidebarwidth 280
wait sidebar.refs/heads/export/pdf.notPublished
expect sidebar.refs/heads/export/pdf.notPublished Not published
gone sidebar.refs/heads/feature.notPublished
sidebarwidth 200
snapshot $out/8s-sidebar-folder-opened
disclose sidebar.refs/heads/export/
gone sidebar.refs/heads/export/pdf
snapshot $out/8s-sidebar-folder-closed
quit
SCRIPT
session
}

# ---- a branch pinned to the top of the sidebar ----
part_pinned() {
begin pinned
history_repo
open_repo
# A branch deep in its folder is pinned from its row's menu: the group Pinned shows over Branches
# with the branch by its whole name, its folder, left empty, goes, and a click on its row shows its
# history. The pin is kept across a launch and follows a rename in GitDesk; Unpin puts the branch
# back in its folder, and the group goes.
git branch -q release/2026-12 HEAD~2
git branch -q feature/a HEAD~1
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/heads/main.current
gone sidebar.pinned
click sidebar.refs/heads/release/
wait sidebar.refs/heads/release/2026-12
rightclick sidebar.refs/heads/release/2026-12
item menu.copyBranchName Copy Branch Name
item menu.pinBranch Pin
menu 10
snapshot $out/31a-branch-menu-pin
pick menu.pinBranch
expect sidebar.pinned Pinned
wait sidebar.refs/heads/release/2026-12
gone sidebar.refs/heads/release/
help sidebar.refs/heads/release/2026-12 release/2026-12
click sidebar.refs/heads/release/2026-12
rowselected sidebar.refs/heads/release/2026-12
expect history.title release/2026-12
$(light_and_dark $out/31b-pinned-light $out/31b-pinned-dark)
quit
SCRIPT
session
grep -q '"release/2026-12"' "$tmp/state/state.json"
cat > "$tmp/script" <<SCRIPT
expect sidebar.pinned Pinned
wait sidebar.refs/heads/release/2026-12
gone sidebar.refs/heads/release/
rightclick sidebar.refs/heads/release/2026-12
item menu.unpinBranch Unpin
menu 10
snapshot $out/31c-branch-menu-unpin
pick menu.renameBranch
expect dialog.title Rename
type field:name release/2027-01
click dialog.submit
gone dialog.title
wait sidebar.refs/heads/release/2027-01
gone sidebar.refs/heads/release/2026-12
expect sidebar.pinned Pinned
rightclick sidebar.refs/heads/release/2027-01
pick menu.unpinBranch
gone sidebar.pinned
wait sidebar.refs/heads/release/
quit
SCRIPT
session
test "$(git branch --list 'release/*')" = "  release/2027-01"
if grep -q '"release/' "$tmp/state/state.json"; then echo "smoke: $part: a release/ branch is pinned" >&2; false; fi
}

# ---- a branch stacked on the branch it is made from ----
part_stacked() {
begin stacked
history_repo
git checkout -q -b feature/api
git config branch.feature/api.gitdeskParent main
git commit -q --allow-empty -m "Api"
open_repo
# New Branch… on feature/api says the new branch is stacked on it, and git's config keeps it.
# Commits on feature/api mark feature/ui "Behind parent"; feature/api, stacked on main, the
# default branch, has no mark. A rename of feature/api in GitDesk keeps the stack.
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/heads/feature/api.current
menubar menubar.branch.new.open
expect dialog.title Create a Branch
expect dialog.explanation checked out branch (feature/api), and stacked on it.
type field:name feature/ui
snapshot $out/60a-new-branch-stacked
click dialog.submit
expect dialog.title Switch Branch
click dialog.submit
wait sidebar.refs/heads/feature/ui.current
gone sidebar.refs/heads/feature/ui.behindParent
quit
SCRIPT
session
test "$(git config branch.feature/ui.gitdeskParent)" = "feature/api"
test "$(git config branch.feature/ui.gitdeskBase)" = "$(git rev-parse feature/api)"
git checkout -q feature/api
git commit -q --allow-empty -m "Review fixes"
git checkout -q feature/ui
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/heads/feature/ui.current
sidebarwidth 320
expect sidebar.refs/heads/feature/ui.behindParent Behind parent
gone sidebar.refs/heads/feature/api.behindParent
$(light_and_dark $out/60b-behind-parent-light $out/60b-behind-parent-dark)
rightclick sidebar.refs/heads/feature/api
pick menu.renameBranch
expect dialog.title Rename
type field:name feature/server
click dialog.submit
gone dialog.title
wait sidebar.refs/heads/feature/server
expect sidebar.refs/heads/feature/ui.behindParent Behind parent
quit
SCRIPT
session
test "$(git config branch.feature/ui.gitdeskParent)" = "feature/server"
test "$(git config branch.feature/server.gitdeskParent)" = "main"
}

# ---- Parent Branch, of a branch's menu and of the Branch menu ----
part_parent_branch() {
begin parent-branch
history_repo
git branch feature/api
git config branch.feature/api.gitdeskParent main
git branch feature/ui feature/api
git config branch.feature/ui.gitdeskParent feature/api
git checkout -q feature/ui
open_repo
# The submenu of feature/api offers None and main, checked, and not feature/ui, which is stacked
# on it; a pick stacks feature/ui on main. Branch › Parent Branch, for feature/ui checked out,
# stacks it on feature/api again, then on none.
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/heads/feature/ui.current
rightclick sidebar.refs/heads/feature/api
item menu.parentBranch Parent Branch
checked menu.parentBranch:main
unchecked menu.parentBranch:
noitem menu.parentBranch:feature/ui
snapshot $out/61a-parent-branch-menu
closemenu
rightclick sidebar.refs/heads/feature/ui
checked menu.parentBranch:feature/api
pick menu.parentBranch:main
holds test "\$(git config branch.feature/ui.gitdeskParent)" = main
menubarmenu Branch
item menubar.branch.parent Parent Branch
snapshot $out/61b-parent-branch-menubar
closemenu
menubartitle menubar.branch.parent.set.feature/api feature/api
menubar menubar.branch.parent.set.feature/api
holds test "\$(git config branch.feature/ui.gitdeskParent)" = feature/api
menubar menubar.branch.parent.set.
holds ! git config branch.feature/ui.gitdeskParent
quit
SCRIPT
session
}

# ---- Restack, of the bar of the history, of a branch's menu and of the Branch menu ----
part_restack() {
begin restack
lines_repo
git checkout -q -b feature/api
echo api > api.txt
git add api.txt
git commit -qm "Api"
git config branch.feature/api.gitdeskParent main
git config branch.feature/api.gitdeskBase "$(git rev-parse main)"
git checkout -q -b feature/ui
echo ui > ui.txt
git add ui.txt
git commit -qm "Ui"
git config branch.feature/ui.gitdeskParent feature/api
git config branch.feature/ui.gitdeskBase "$(git rev-parse feature/api)"
git checkout -q feature/api
echo fix > fix.txt
git add fix.txt
git commit -qm "Review fixes"
git checkout -q feature/ui
echo notes > notes.txt
open_repo
# The history of feature/ui says it is behind feature/api; its Restack stashes the changes first,
# brings it onto feature/api, and the bar and the mark go. Branch › Restack is dimmed then.
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/heads/feature/ui.current
select sidebar.history
expect history.behindParent feature/ui is 1 commit behind its parent feature/api.
$(light_and_dark $out/62a-restack-bar-light $out/62a-restack-bar-dark)
click history.restack
expect dialog.title Stash Changes and Restack
snapshot $out/62b-restack-stash
click dialog.submit
gone dialog.title
gone history.behindParent
gone sidebar.refs/heads/feature/ui.behindParent
menubardisabled menubar.branch.restack
quit
SCRIPT
session
test "$(git rev-list --count feature/api..feature/ui)" = 1
git merge-base --is-ancestor feature/api feature/ui
test "$(git config branch.feature/ui.gitdeskBase)" = "$(git rev-parse feature/api)"
test "$(git branch --show-current)" = feature/ui
test -f notes.txt
# Once main moves on, feature/api's menu restacks it onto main, and feature/ui is checked out
# again; feature/ui, which feature/api left behind, is marked so.
git checkout -q main
echo main > main.txt
git add main.txt
git commit -qm "Main moves"
git checkout -q feature/ui
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/heads/feature/ui.current
sidebarwidth 320
rightclick sidebar.refs/heads/feature/api
item menu.restack Restack
snapshot $out/62c-restack-menu
pick menu.restack
expect dialog.title Stash Changes and Restack
click dialog.submit
gone dialog.title
holds git merge-base --is-ancestor main feature/api
expect sidebar.refs/heads/feature/ui.behindParent Behind parent
quit
SCRIPT
session
test "$(git branch --show-current)" = feature/ui
test "$(git rev-list --count main..feature/api)" = 2
test "$(git config branch.feature/api.gitdeskBase)" = "$(git rev-parse main)"
test -f notes.txt
}

# ---- git-flow: Branch › Git-Flow, its setup and a branch started ----
part_git_flow() {
begin git-flow
lines_repo
open_repo
# Before the setup only Set Up Git-Flow… is offered; its sheet proposes git-flow's defaults, and
# makes develop. Then Start Feature… starts feature/login from develop, which is checked out,
# with the base in git-flow's key.
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/heads/main.current
menubardisabled menubar.gitflow.edit.open
menubardisabled menubar.gitflow.start.open.feature
menubarmenu Git-Flow
item menubar.gitflow.setup.open Set Up Git-Flow
snapshot $out/63a-git-flow-menu-before
closemenu
menubar menubar.gitflow.setup.open
expect dialog.title Set Up Git-Flow
is field:production main
is field:development develop
is field:feature feature/
snapshot $out/63b-git-flow-setup
click dialog.submit
gone dialog.title
wait sidebar.refs/heads/develop
holds test "\$(git config gitflow.branch.develop)" = develop
menubardisabled menubar.gitflow.setup.open
menubarmenu Git-Flow
item menubar.gitflow.start.open.feature Start Feature
snapshot $out/63c-git-flow-menu-after
closemenu
menubar menubar.gitflow.start.open.feature
expect dialog.title Start Feature
is field:name.prefix feature/
type field:name login
expect dialog.explanation feature/login will be made from develop, stacked on it, and checked out.
snapshot $out/63d-git-flow-start-feature
click dialog.submit
expect dialog.title Switch Branch
click dialog.submit
wait sidebar.refs/heads/feature/login.current
quit
SCRIPT
session
test "$(git config gitflow.branch.master)" = main
test "$(git config gitflow.prefix.feature)" = feature/
test "$(git config gitflow.branch.feature/login.base)" = develop
test "$(git config branch.feature/login.gitdeskParent)" = develop
test "$(git rev-parse feature/login)" = "$(git rev-parse develop)"
}

# ---- git-flow: a feature finished, of Branch › Git-Flow and of a branch's menu ----
part_git_flow_finish() {
begin git-flow-finish
lines_repo
git branch develop
git config gitflow.branch.master main
git config gitflow.branch.develop develop
git config gitflow.prefix.feature feature/
git checkout -q -b feature/api develop
git config gitflow.branch.feature/api.base develop
echo api > api.txt
git add api.txt
git commit -qm "Api"
git checkout -q -b feature/login develop
git config gitflow.branch.feature/login.base develop
echo login > login.txt
git add login.txt
git commit -qm "Log in"
echo again >> login.txt
git commit -qam "Log in again"
login=$(git rev-parse feature/login)
open_repo
# Branch › Git-Flow names the feature checked out; its sheet says what Finish does, which merges
# its two commits into develop with a merge commit and deletes it. feature/api's menu has its
# Finish too; the box off, it is kept.
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/heads/feature/login.current
# The menu is worded once the repository's git-flow settings are read, after its branches.
menubartitle menubar.gitflow.finish.open Finish Feature “login”…
menubarmenu Git-Flow
item menubar.gitflow.finish.open Finish Feature “login”…
snapshot $out/64a-git-flow-finish-menu
closemenu
menubar menubar.gitflow.finish.open
expect dialog.title Finish Feature “login”
expect dialog.message Merges feature/login into develop and deletes it.
gone field:tagName
snapshot $out/64b-git-flow-finish-feature
click dialog.submit
gone dialog.title
wait sidebar.refs/heads/develop.current
gone sidebar.refs/heads/feature/login
menubardisabled menubar.gitflow.finish.open
rightclick sidebar.refs/heads/feature/api
item menu.gitFlowFinish Finish Feature “api”…
snapshot $out/64c-git-flow-finish-branch-menu
pick menu.gitFlowFinish
expect dialog.title Finish Feature “api”
click field:deleteBranch
expect dialog.message Merges feature/api into develop.
click dialog.submit
gone dialog.title
holds git merge-base --is-ancestor feature/api develop
quit
SCRIPT
session
# login's two commits merged with a merge commit; api's one, which develop had moved past since,
# merged after it with another.
test "$(git rev-parse develop^1^2)" = "$login"
test "$(git rev-parse develop^2)" = "$(git rev-parse feature/api)"
test -z "$(git branch --list feature/login)"
test -z "$(git config --get-regexp '^gitflow\.branch\.feature/login\.' || true)"
test "$(git config gitflow.branch.feature/api.base)" = develop
}

# ---- git-flow: a release finished, tagged, and its tag merged into develop ----
part_git_flow_release() {
begin git-flow-release
lines_repo
git branch develop
git config gitflow.branch.master main
git config gitflow.branch.develop develop
git config gitflow.prefix.release release/
git config gitflow.prefix.versiontag v
git checkout -q -b release/1.4 develop
git config gitflow.branch.release/1.4.base develop
echo 1.4 > version.txt
git add version.txt
git commit -qm "Bump the version"
release=$(git rev-parse release/1.4)
open_repo
# Branch › Git-Flow names the release checked out; its sheet proposes the tag v1.4, by the version
# tag's prefix, and takes a message. Finish merges it into main with a merge commit, tags main, and
# merges the tag into develop, which it leaves checked out, and deletes the branch.
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/heads/release/1.4.current
menubar menubar.gitflow.finish.open
expect dialog.title Finish Release “1.4”
expect dialog.message Merges release/1.4 into main and tags it, merges the tag into develop, and deletes the branch.
is field:tagName v1.4
type field:tagMessage The fourth
snapshot $out/65a-git-flow-finish-release
click dialog.submit
gone dialog.title
wait sidebar.refs/heads/develop.current
gone sidebar.refs/heads/release/1.4
quit
SCRIPT
session
test "$(git rev-parse main^2)" = "$release"
test "$(git cat-file -t v1.4)" = tag
test "$(git tag --list --format='%(contents:subject)' v1.4)" = "The fourth"
test "$(git rev-parse develop^2)" = "$(git rev-parse main)"
test "$(git log -1 --format=%s develop)" = "Merge tag 'v1.4' into develop"
test -z "$(git branch --list release/1.4)"
}

# ---- the branches marked fully merged or stale, and their review ----
part_review_branches() {
begin review-branches
history_repo
open_repo
# done is fully merged into main at another tip; old has a commit main lacks, made in 2020, and
# is stale; fresh has one made now. The sidebar marks the first two. Branch › Review Branches…
# lists them, done picked; picking old warns of the commits it loses and makes the button no
# default one; nothing picked dims it. Both are deleted, and a second review lists none.
git branch -q done HEAD~3
git checkout -q -b old HEAD~5
GIT_COMMITTER_DATE="2020-01-01T12:00:00" GIT_AUTHOR_DATE="2020-01-01T12:00:00" \
    git commit -q --allow-empty -m "Old"
git checkout -q -b fresh main
git commit -q --allow-empty -m "Fresh"
git checkout -q main
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/heads/main.current
sidebarwidth 320
expect sidebar.refs/heads/done.merged Fully merged
gone sidebar.refs/heads/done.stale
expect sidebar.refs/heads/old.stale Stale
gone sidebar.refs/heads/old.merged
wait sidebar.refs/heads/fresh
gone sidebar.refs/heads/fresh.merged
gone sidebar.refs/heads/fresh.stale
gone sidebar.refs/heads/main.merged
$(light_and_dark $out/32a-marks-light $out/32a-marks-dark)
menubartitle menubar.branch.review.open Review Branches…
menubar menubar.branch.review.open
expect dialog.title Review Branches
wait review.branch:done
wait review.branch:old
gone review.branch:fresh
gone review.branch:main
state review.branch:done on
state review.branch:old off
expect review.merged:done Fully merged
expect review.stale:old Stale
expect review.lastCommit:old Last commit
gone dialog.warning
is dialog.submit Delete 1 Branch
snapshot $out/32b-review
click review.branch:old
state review.branch:old on
expect dialog.warning old is not fully merged into main
is dialog.submit Delete 2 Branches
$(light_and_dark $out/32c-review-unmerged-light $out/32c-review-unmerged-dark)
click review.branch:done
click review.branch:old
state review.branch:done off
state review.branch:old off
disabled dialog.submit
click review.branch:done
click review.branch:old
is dialog.submit Delete 2 Branches
click dialog.submit
gone dialog.title
gone sidebar.refs/heads/done
gone sidebar.refs/heads/old
wait sidebar.refs/heads/fresh
menubar menubar.branch.review.open
expect dialog.title Review Branches
expect review.empty No branch is fully merged into main, and none is stale.
disabled dialog.submit
snapshot $out/32d-review-empty
click dialog.cancel
gone dialog.title
quit
SCRIPT
session
test "$(git branch --format='%(refname:short)' | tr '\n' ' ')" = "fresh main "
}

# ---- worktrees ----
part_worktrees() {
begin worktrees
numbers_repo
open_repo
# A linked worktree made with git, on a branch of its own with a file of its own: the sidebar's
# group lists the worktrees, the one open marked, a double click switches to one and its menu back,
# its menu offers neither the switch nor the removal while it is open, its Rename… moves the one
# open, and the group's button adds another on a branch the dialog offers, which its menu then
# removes.
git branch -q review
git branch -q spare
git worktree add -q "$tmp/review" review
echo reviewed > "$tmp/review/review.txt"
# The dialog's Local Path starts at the default folder of the part's own home, which it keeps.
spare="$tmp/home/Documents/GitDesk/spare-tree"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
expect sidebar.worktrees Worktrees
wait sidebar.worktrees.new
help sidebar.worktrees.new Add Worktree
wait sidebar.worktree:$tmp/repo.current
wait sidebar.worktree:$tmp/review
gone sidebar.worktree:$tmp/review.current
# The group closes and opens by its header's disclosure control; its button stays in the header.
disclose sidebar.worktrees
gone sidebar.worktree:$tmp/review
wait sidebar.worktrees.new
snapshot $out/9c-worktrees-closed
disclose sidebar.worktrees
wait sidebar.worktree:$tmp/review
help sidebar.worktree:$tmp/review $tmp/review
# A row shows what its worktree has checked out while the sidebar has room for it.
sidebarwidth 280
expect sidebar.worktree:$tmp/repo.checkedOut main
expect sidebar.worktree:$tmp/review.checkedOut review
gone sidebar.worktree:$tmp/review.locked
gone sidebar.worktree:$tmp/review.missing
sidebarwidth 200
# A click selects no worktree: the area shown stays selected.
click sidebar.worktree:$tmp/review
rowunselected sidebar.worktree:$tmp/review
rowselected sidebar.changes
gone sidebar.worktree:$tmp/review.current
# The menu of the worktree open offers neither switching to it nor removing it.
rightclick sidebar.worktree:$tmp/repo
item menu.showInFinder
menu 1
closemenu
# A double click switches to a worktree.
doubleclick sidebar.worktree:$tmp/review
wait sidebar.worktree:$tmp/review.current
gone sidebar.worktree:$tmp/repo.current
wait sidebar.refs/heads/review.current
expect changes.branchLabel Branch: review
rows changes.files 1
wait file:review.txt
snapshot $out/9a-worktree
# The worktree open is renamed from its menu, which offers Rename… on a linked worktree alone: its
# folder moves beside where it was and the window goes on there.
rightclick sidebar.worktree:$tmp/review
item menu.renameWorktree Rename
item menu.showInFinder
menu 3
pick menu.renameWorktree
expect dialog.title Rename Worktree
is field:name review
type field:name re/viewed
expect field:name.error the name of one folder
type field:name repo
expect field:name.error $tmp/repo is a worktree already
type field:name reviewed
expect field:name.hint The worktree will be moved to $tmp/reviewed
wait dialog.submit
snapshot $out/9d-rename-worktree
click dialog.submit
gone dialog.title
wait sidebar.worktree:$tmp/reviewed.current
gone sidebar.worktree:$tmp/review
run test -f $tmp/reviewed/review.txt
expect changes.branchLabel Branch: review
rows changes.files 1
wait file:review.txt
snapshot $out/9e-worktree-renamed
click sidebar.worktrees.new
expect dialog.title Add Worktree
options field:branch 1
type field:name spare-tree
expect field:path $tmp/home/Documents/GitDesk
choose field:branch spare
expect field:branch spare
wait dialog.submit
snapshot $out/9b-add-worktree
click dialog.submit
gone dialog.title
run test "\$(git -C $spare branch --show-current)" = spare
wait sidebar.worktree:$spare
rightclick sidebar.worktree:$spare
item menu.switchWorktree Switch to Worktree
item menu.renameWorktree Rename
item menu.removeWorktree Remove
item menu.showInFinder
menu 5
pick menu.removeWorktree
expect dialog.title Remove Worktree
snapshot $out/9c-remove-worktree
click dialog.submit
gone dialog.title
gone sidebar.worktree:$spare
# Switch to Worktree, first in the menu of a worktree not open, goes back; the main worktree's menu
# has no Rename….
rightclick sidebar.worktree:$tmp/repo
item menu.switchWorktree Switch to Worktree
noitem menu.renameWorktree
item menu.showInFinder
menu 3
pick menu.switchWorktree
wait sidebar.worktree:$tmp/repo.current
gone sidebar.worktree:$tmp/reviewed.current
wait sidebar.refs/heads/main.current
expect changes.branchLabel Branch: main
rows changes.files 1
wait file:new.txt
quit
SCRIPT
session
test ! -e "$spare"
test "$(git worktree list --porcelain | grep -c '^worktree ')" = 2
test ! -e "$tmp/review"
git worktree remove --force "$tmp/reviewed"
git branch -q -D review spare
}

# ---- submodules ----
part_submodules() {
begin submodules
numbers_repo
# Two submodules of one repository, added with git: libs/core cloned and moved to another commit
# than the one recorded, vendor/ui recorded and not initialized. The sidebar's group lists them
# with their commits and where each stands.
git init -q -b main "$tmp/core"
git -C "$tmp/core" commit -q --allow-empty -m "Core one"
one="$(git -C "$tmp/core" rev-parse --short=7 HEAD)"
git -C "$tmp/core" commit -q --allow-empty -m "Core two"
two="$(git -C "$tmp/core" rev-parse --short=7 HEAD)"
git -c protocol.file.allow=always submodule add -q "$tmp/core" libs/core
git -c protocol.file.allow=always submodule add -q "$tmp/core" vendor/ui
git commit -q -m "Add submodules"
git -C libs/core switch -q --detach "$one"
git submodule deinit -q -f vendor/ui
# The app's git clones from a folder, as Update does.
git config --global protocol.file.allow always
open_repo
cat > "$tmp/script" <<SCRIPT
expect sidebar.submodules Submodules
wait sidebar.submodule:libs/core
wait sidebar.submodule:vendor/ui
help sidebar.submodule:libs/core $tmp/repo/libs/core
sidebarwidth 280
expect sidebar.submodule:libs/core.commit $one
expect sidebar.submodule:libs/core.newCommits New commits
expect sidebar.submodule:vendor/ui.commit $two
expect sidebar.submodule:vendor/ui.notInitialized Not initialized
$(light_and_dark $out/9d-submodules-light $out/9d-submodules-dark)
sidebarwidth 200
# A click selects no submodule: the area shown stays selected.
click sidebar.submodule:libs/core
rowunselected sidebar.submodule:libs/core
rowselected sidebar.changes
# The group closes and opens by its header's disclosure control.
disclose sidebar.submodules
gone sidebar.submodule:libs/core
disclose sidebar.submodules
wait sidebar.submodule:libs/core
# The menu of one not initialized offers no window; Update clones it at the commit recorded.
rightclick sidebar.submodule:vendor/ui
item menu.updateSubmodule Update
item menu.removeSubmodule Remove…
gone menu.openSubmodule
menu 3
pick menu.updateSubmodule
gone sidebar.submodule:vendor/ui.notInitialized
expect sidebar.submodule:vendor/ui.commit $two
# The menu of one initialized opens it too; a double click opens it in a window of its own.
rightclick sidebar.submodule:libs/core
item menu.openSubmodule Open in New Window
item menu.updateSubmodule Update
menu 5
snapshot $out/9e-submodule-menu
closemenu
doubleclick sidebar.submodule:libs/core
expect toolbar.repository core
quit
SCRIPT
session
test -e vendor/ui/.git
}

# ---- a submodule added and removed ----
part_submodule_changes() {
begin submodule-changes
numbers_repo
# One submodule, libs/core, and a repository to add as a second.
git init -q -b main "$tmp/core"
git -C "$tmp/core" commit -q --allow-empty -m "Core one"
git -c protocol.file.allow=always submodule add -q "$tmp/core" libs/core
git commit -q -m "Add core"
git config --global protocol.file.allow always
open_repo
cat > "$tmp/script" <<SCRIPT
wait sidebar.submodule:libs/core
help sidebar.submodules.new Add Submodule…
# The group's button asks for the URL and the path, a path where no submodule is.
click sidebar.submodules.new
expect dialog.title Add Submodule
type field:url $tmp/core
type field:path libs/core
expect field:path.error A submodule is there already
type field:path vendor/core
wait dialog.submit
snapshot $out/9f-add-submodule
click dialog.submit
gone dialog.title
wait sidebar.submodule:vendor/core
run test -e $tmp/repo/vendor/core/.git
# Remove… of its menu asks first.
rightclick sidebar.submodule:vendor/core
item menu.removeSubmodule Remove…
menu 5
pick menu.removeSubmodule
expect dialog.title Remove Submodule
snapshot $out/9g-remove-submodule
click dialog.submit
gone dialog.title
gone sidebar.submodule:vendor/core
wait sidebar.submodule:libs/core
quit
SCRIPT
session
test ! -e vendor/core/.git
git diff --cached --quiet -- vendor/core
}

# ---- the issues ----
part_issues() {
begin issues
numbers_repo
# Issues written by `git issue`: two milestones; in the first a parent in progress with a
# description of a paragraph, a heading and a list, a comment and three sub-issues, one closed and
# one blocked by another; in the second an issue of its own. The newest is listed first.
git issue milestone create "1 Reading" > /dev/null
git issue milestone create "2 Writing" > /dev/null
parent="$(git issue create -l todo -l core --milestone-id "1 Reading" --workflow in-progress \
    -m "The area Issues reads what the repository keeps." -m "## Done when" \
    -m "- the list shows every issue
- the detail shows the one selected" \
    "Read the issues" | created)"
git issue comment "$parent" -m "The list comes first." > /dev/null
sidebar="$(git issue create -l todo --parent "$parent" "Draw the sidebar's milestones" | created)"
list="$(git issue create -l todo --parent "$parent" "Draw the list" | created)"
detail="$(git issue create -l todo -l core --parent "$parent" --blocked-by "$list" "Draw the detail" | created)"
git issue close "$sidebar" > /dev/null
writing="$(git issue create -l gap --milestone-id "2 Writing" "Write an issue from the app" | created)"
reading_id="$(milestone_id "1 Reading")"
writing_id="$(milestone_id "2 Writing")"
open_repo
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
# The row Issues counts the open issues; the group Milestones lists the open milestones, each with
# how many of its issues are done.
help sidebar.issues Show the issues the repository keeps
is sidebar.issues.badge 4
expect sidebar.milestones Milestones
is sidebar.milestone:$reading_id.badge 1/3
is sidebar.milestone:$writing_id.badge 0/1
select sidebar.issues
rowselected sidebar.issues
is issues.title Issues
expect issues.count 4 open issues
segment issues.state Open
is issues.label All Labels
options issues.label 4
expect issue.placeholder No issue selected
# A parent starts closed, with how many of its sub-issues are done; its triangle opens it.
rows issues.list 2
is issue:$parent.progress 1/3
gone issue:$list
disclose issue:$parent
rows issues.list 4
wait issue:$list
gone issue:$sidebar
# A sub-issue blocked by an open one is marked; its detail names the issue that blocks it as a
# link, which selects it.
expect issue:$detail.blocked Blocked
expect issue:$detail.label:core core
select issue:$detail
rowselected issue:$detail
expect issue.title Draw the detail
expect issue.state Open
expect issue.workflow backlog
expect issue.author Ada Lovelace
expect issue.parent:$parent Read the issues
expect issue.blockedBy:$list Draw the list
$(light_and_dark $out/issues-1-selected $out/issues-1-selected-dark)
click issue.blockedBy:$list
rowselected issue:$list
expect issue.title Draw the list
expect issue.blocks:$detail Draw the detail
# The parent: its fields, its description, read as it was written, the heading's marks gone and
# the list's items after their bullets, and its comment.
click issue.parent:$parent
rowselected issue:$parent
expect issue.title Read the issues
expect issue.workflow in-progress
expect issue.milestone 1 Reading
expect issue.label:todo todo
expect issue.description The area Issues reads what the repository keeps.
richstyle issue.description paragraph,plain The area Issues
richstyle issue.description heading2,boldfont Done when
richstyle issue.description item,bullet,depth1 the list shows every issue
richstyle issue.description item,bullet,depth1 the detail shows the one selected
textline issue.description 2 Done when
expect issue.comment:0.author Ada Lovelace
expect issue.comment:0.text The list comes first.
$(light_and_dark $out/issues-2-parent-open $out/issues-2-parent-open-dark)
disclose issue:$parent
rows issues.list 2
snapshot $out/issues-3-parent-closed
disclose issue:$parent
rows issues.list 4
# The label's menu: the issues with a label alone, then every label.
choose issues.label gap
rows issues.list 1
wait issue:$writing
choose issues.label All Labels
is issues.label All Labels
# The parent stays open.
rows issues.list 4
# A milestone shows its issues alone, its row selected in place of the area's.
select sidebar.milestone:$writing_id
rowselected sidebar.milestone:$writing_id
rowunselected sidebar.issues
is issues.title 2 Writing
rows issues.list 1
snapshot $out/issues-4-milestone
select sidebar.issues
is issues.title Issues
rows issues.list 4
# Closed: the issues that are done, a sub-issue whose parent is open at the top.
choose issues.state Closed
segment issues.state Closed
rows issues.list 1
wait issue:$sidebar
expect issues.count 1 closed issue
snapshot $out/issues-5-closed
choose issues.state Open
rows issues.list 4
# A search that matches nothing says so; Escape clears it.
type issues.search nothing holds this
rows issues.list 0
expect issues.empty No issue matches the filter
snapshot $out/issues-6-search-none
type issues.search detail
rows issues.list 1
wait issue:$detail
click issues.search
key escape
rows issues.list 4
# View › Issues by its key, beside Changes, History and Stashed Changes.
menubar menubar.area.select.changes
rows changes.files 1
menubarkey menubar.area.select.issues cmd+3
key cmd+3
is issues.title Issues
quit
SCRIPT
session
# The issues written from the app. New Issue in the toolbar: the sheet, empty, its title refused
# while it is empty, then filled with a label it has and a new one, a milestone, a parent and a
# blocker.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
gone toolbar.newIssue
select sidebar.issues
rows issues.list 2
# Sync Issues is withheld while the repository has no remote, and says why; no line of what is
# not pushed stands under the list.
disabled toolbar.syncIssues
help toolbar.syncIssues The repository has no remote
gone issues.notPushed
click toolbar.newIssue
expect dialog.title New Issue
is dialog.submit Create Issue
disabled dialog.submit
is field:labels None
is field:milestone None
is field:parent None
is field:blockedBy None
$(light_and_dark $out/issues-8-new-empty $out/issues-8-new-empty-dark)
type field:title x
type field:title
expect field:title.error Required
disabled dialog.submit
$(light_and_dark $out/issues-9-new-error $out/issues-9-new-error-dark)
type field:title Write the sheet
gone field:title.error
type field:description It holds a title and the fields.
options field:labels 3
choose field:labels core
is field:labels core
type field:newLabels sheet
choose field:milestone 2 Writing
is field:milestone 2 Writing
# Parent and Blocked by are found by typing: the popover's search field takes the focus, and its
# list holds None and the issues that can be the parent, then those that match what is typed, the
# closest first, or says that none does.
click field:parent
focused field:parent.search
rows field:parent.matches 5
wait field:parent.match.none.checked
type field:parent.search dra
rows field:parent.matches 2
wait field:parent.match:$detail
wait field:parent.match:$list
$(light_and_dark $out/issue-pick-1-sheet-parent $out/issue-pick-1-sheet-parent-dark)
type field:parent.search zzz
rows field:parent.matches 0
expect field:parent.empty No issue matches
$(light_and_dark $out/issue-pick-2-sheet-none $out/issue-pick-2-sheet-none-dark)
# Characters apart in their order; Return picks the closest, and closes the popover.
type field:parent.search rdiss
rows field:parent.matches 1
key return
gone field:parent.search
is field:parent Read the issues
# A blocker picked is checked, and the popover stays open for another; Escape closes it, not the
# sheet.
click field:blockedBy
focused field:blockedBy.search
type field:blockedBy.search list
rows field:blockedBy.matches 1
click field:blockedBy.match:$list
wait field:blockedBy.match:$list.checked
is field:blockedBy Draw the list
$(light_and_dark $out/issue-pick-3-sheet-blocker $out/issue-pick-3-sheet-blocker-dark)
key escape
gone field:blockedBy.search
expect dialog.title New Issue
$(light_and_dark $out/issues-10-new-filled $out/issues-10-new-filled-dark)
click dialog.submit
gone dialog.title
# The issue made is selected, as the sheet filled it.
expect issue.title Write the sheet
expect issue.label:core core
expect issue.label:sheet sheet
expect issue.milestone 2 Writing
expect issue.parent:$parent Read the issues
expect issue.blockedBy:$list Draw the list
# The title edited in place: refused while empty, cancelled, and saved.
click issue.title.edit
focused issue.title.field
is issue.title.field Write the sheet
type issue.title.field
expect issue.title.error Required
disabled issue.title.save
type issue.title.field Something else
click issue.title.cancel
gone issue.title.field
expect issue.title Write the sheet
click issue.title.edit
type issue.title.field Write the New Issue sheet
$(light_and_dark $out/issues-11-title-edited $out/issues-11-title-edited-dark)
click issue.title.save
gone issue.title.field
expect issue.title Write the New Issue sheet
holds git -C $tmp/repo issue ls -f oneline | grep -q "Write the New Issue sheet"
# The description edited in place, and saved.
click issue.description.edit
is issue.description.field It holds a title and the fields.
type issue.description.field It holds a title, a description and the fields.\nEach is picked from a menu.
$(light_and_dark $out/issues-12-description-edited $out/issues-12-description-edited-dark)
click issue.description.save
gone issue.description.field
expect issue.description Each is picked from a menu.
# The fields picked in the detail, each written as it is picked: a label, the milestone and a
# blocker; the menu of the labels open, those of the issue checked.
popupmenu issue.labels.pick
checked issue.labels.pick:core
checked issue.labels.pick:sheet
snapshot $out/issues-13-picker
closemenu
choose issue.labels.pick todo
expect issue.label:todo todo
choose issue.milestone.pick 1 Reading
expect issue.milestone 1 Reading
# The parent and the blockers are found by typing, as in the sheet: the parent's picker checks the
# one it has, and Escape closes it; a blocker picked is written, and its picker stays open.
click issue.parent.pick
focused issue.parent.search
rows issue.parent.matches 5
wait issue.parent.match:$parent.checked
key escape
gone issue.parent.search
click issue.blockedBy.pick
focused issue.blockedBy.search
type issue.blockedBy.search detail
rows issue.blockedBy.matches 1
click issue.blockedBy.match:$detail
expect issue.blockedBy:$detail Draw the detail
wait issue.blockedBy.match:$detail.checked
focused issue.blockedBy.search
$(light_and_dark $out/issue-pick-4-detail-blocker $out/issue-pick-4-detail-blocker-dark)
closepicker
gone issue.blockedBy.search
# A comment: the field, Comment, and the field empty again once it is written.
disabled issue.comment
type issue.comment.field The sheet is drawn.
$(light_and_dark $out/issues-14-comment $out/issues-14-comment-dark)
click issue.comment
expect issue.comment:0.text The sheet is drawn.
is issue.comment.field
# Close Issue, then Reopen Issue.
click issue.close
expect issue.state Closed
wait issue.reopen
holds git -C $tmp/repo issue ls -s closed -f oneline | grep -q "Write the New Issue sheet"
$(light_and_dark $out/issues-15-closed $out/issues-15-closed-dark)
click issue.reopen
expect issue.state Open
wait issue.close
holds git -C $tmp/repo issue ls -f oneline | grep -q "Write the New Issue sheet"
# A parent with an open sub-issue can't be closed: Close Issue says why.
click issue.parent:$parent
expect issue.title Read the issues
disabled issue.close
help issue.close A sub-issue is open
$(light_and_dark $out/issues-16-close-disabled $out/issues-16-close-disabled-dark)
# A description another changed while it was edited: the save fails, the detail says so over the
# field, which keeps the text typed, and a save then writes it over.
select issue:$writing
rowselected issue:$writing
click issue.description.edit
type issue.description.field Written in the app.
run git -C $tmp/repo issue edit $writing --description "Written from outside." > /dev/null
click issue.description.save
expect dialog.title Couldn't Change the Issue
click dialog.submit
gone dialog.title
expect issue.description.changed The description changed since you began editing it.
expect issue.description Written from outside.
is issue.description.field Written in the app.
$(light_and_dark $out/issues-17-description-changed $out/issues-17-description-changed-dark)
click issue.description.save
gone issue.description.field
expect issue.description Written in the app.
# New Issue… of the menu bar opens the sheet too; Cancel closes it.
menubar menubar.issue.new.open
expect dialog.title New Issue
click dialog.cancel
gone dialog.title
idle
quit
SCRIPT
session
# What the app wrote, as git-native-issuez reads it.
new="$(issue_id "Write the New Issue sheet")"
written="$(git issue show "$new" --raw --color never)"
for said in "Labels:.*core" "Labels:.*sheet" "Labels:.*todo" "Milestone: *1 Reading" "Parent: *$parent" \
    "$list" "$detail" "Each is picked from a menu." "The sheet is drawn."; do
    grep -q "$said" <<< "$written" || { echo "issue $new lacks $said:"; echo "$written"; exit 1; }
done
git issue show "$writing" --raw --color never | grep -q "Written in the app."
# A remote that has none of the issues: the line under the list says how many are not pushed, and
# Sync Issues pushes them, which a second clone reads back.
bare_origin main
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
expect issues.notPushed issues not pushed
gone issues.unmerged
wait toolbar.syncIssues
help toolbar.syncIssues Merge the issues of the remote, and push yours to it
$(light_and_dark $out/issues-18-not-pushed $out/issues-18-not-pushed-dark)
click toolbar.syncIssues
gone issues.notPushed
wait toolbar.syncIssues
idle
$(light_and_dark $out/issues-19-synced $out/issues-19-synced-dark)
quit
SCRIPT
session
git clone -q "$tmp/remote.git" "$tmp/other"
git -C "$tmp/other" issue sync origin > /dev/null
git -C "$tmp/other" issue ls -f oneline | grep -q "Write the New Issue sheet"
git -C "$tmp/other" issue show "$writing" --raw --color never | grep -q "Written in the app."
# The same title changed here and in the other clone, which pushed first: the sync can't merge it
# by itself, and the line under the list says so.
git -C "$tmp/other" issue edit "$writing" -t "Write it from the other clone" > /dev/null
git -C "$tmp/other" issue sync origin > /dev/null
git issue edit "$writing" -t "Write it from here" > /dev/null
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
expect issues.notPushed issue not pushed
menubar menubar.issues.sync
expect issues.unmerged 1 issue could not be merged by itself: resolve it with git issue
$(light_and_dark $out/issues-20-unmerged $out/issues-20-unmerged-dark)
quit
SCRIPT
session
git remote remove origin
# A repository with no issues: no count, no milestones, an empty list, and "No issues yet".
for ref in $(git for-each-ref --format='%(refname)' refs/issues refs/milestones); do git update-ref -d "$ref"; done
test -z "$(git for-each-ref refs/issues refs/milestones)"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
is issues.title Issues
expect issue.placeholder No issues yet
rows issues.list 0
gone sidebar.issues.badge
gone sidebar.milestones
is issue.new New Issue…
$(light_and_dark $out/issues-7-none $out/issues-7-none-dark)
click issue.new
expect dialog.title New Issue
click dialog.cancel
gone dialog.title
quit
SCRIPT
session
}

# ---- a milestone of the sidebar made to wait for another, and to stop ----
part_milestone_waits() {
begin milestone-waits
numbers_repo
# Three milestones `git issue` wrote, each with an issue, none waiting for another.
for name in "1 Reading" "2 Writing" "3 Shipping"; do
    git issue milestone create "$name" > /dev/null
    git issue create --milestone-id "$name" "An issue of $name" > /dev/null
done
reading_id="$(milestone_id "1 Reading")"
writing_id="$(milestone_id "2 Writing")"
shipping_id="$(milestone_id "3 Shipping")"
open_repo
# What a milestone waits for, as the last write of git-native-issuez says it.
blockers="git log -1 --format='%(trailers:key=X-Blocked-By,valueonly)' refs/milestones"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
wait sidebar.milestone:$writing_id
gone sidebar.milestone:$writing_id.waits
help sidebar.milestone:$writing_id 2 Writing
# The menu of 2 Writing: Waits For, a submenu of the others, none checked; a pick makes it wait.
rightclick sidebar.milestone:$writing_id
item menu.waitsFor Waits For
menu 1
item menu.waitsFor:$reading_id 1 Reading
unchecked menu.waitsFor:$reading_id
unchecked menu.waitsFor:$shipping_id
noitem menu.waitsFor:$writing_id
snapshot $out/milestone-waits-1-menu
pick menu.waitsFor:$reading_id
holds test "\$($blockers/$writing_id)" = $reading_id
# Its row marks it, and its help and the mark say what it waits for.
wait sidebar.milestone:$writing_id.waits
label sidebar.milestone:$writing_id.waits Waits for 1 Reading
help sidebar.milestone:$writing_id Waits for 1 Reading
gone sidebar.milestone:$reading_id.waits
$(light_and_dark $out/milestone-waits-2-waiting $out/milestone-waits-2-waiting-dark)
# 1 Reading can't wait for 2 Writing, which waits for it.
rightclick sidebar.milestone:$reading_id
item menu.waitsFor:$shipping_id 3 Shipping
noitem menu.waitsFor:$writing_id
closemenu
# 2 Writing's menu has 1 Reading checked; a pick stops the wait.
rightclick sidebar.milestone:$writing_id
checked menu.waitsFor:$reading_id
unchecked menu.waitsFor:$shipping_id
pick menu.waitsFor:$reading_id
holds test -z "\$($blockers/$writing_id)"
gone sidebar.milestone:$writing_id.waits
help sidebar.milestone:$writing_id 2 Writing
quit
SCRIPT
session
}

# ---- the branches and tags an issue is about ----
part_issue_refs() {
begin issue-refs
numbers_repo
git branch feature/rows
git tag v1.0
# An issue about a branch the repository has none of, as git-native-issuez writes one.
issue="$(git issue create -l todo "Draw the rows" | created)"
git issue edit "$issue" --ref gone-branch > /dev/null
open_repo
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
# The history loaded, whose commits name the tag.
select sidebar.history
rows history.commits 2
select sidebar.issues
rows issues.list 1
select issue:$issue
rowselected issue:$issue
# The branch it is about is drawn dimmed, as the repository has none of it, and says so.
expect issue.refs.label Branches and tags
expect issue.ref:gone-branch gone-branch
help issue.ref:gone-branch No branch or tag of this name is in the repository
help issue.refs.pick Branches and tags
# The picker lists the branches, then the tag, then the one it has none of, checked, and stays
# open as each pick is written.
click issue.refs.pick
focused issue.refs.search
rows issue.refs.matches 4
wait issue.refs.match:main
wait issue.refs.match:v1.0
# The symbol of a row says its kind in the core's words.
label issue.refs.match:main.mark Branch
label issue.refs.match:v1.0.mark Tag
wait issue.refs.match:gone-branch.checked
gone issue.refs.match:gone-branch.mark
help issue.refs.match:gone-branch No branch or tag of this name is in the repository
$(light_and_dark $out/issue-refs-1-picker $out/issue-refs-1-picker-dark)
type issue.refs.search rows
rows issue.refs.matches 1
click issue.refs.match:feature/rows
expect issue.ref:feature/rows feature/rows
wait issue.refs.match:feature/rows.checked
focused issue.refs.search
type issue.refs.search v1
rows issue.refs.matches 1
key return
expect issue.ref:v1.0 v1.0
wait issue.refs.match:v1.0.checked
# One taken away.
type issue.refs.search gone
click issue.refs.match:gone-branch
gone issue.ref:gone-branch
expect issue.ref:feature/rows feature/rows
type issue.refs.search zzz
rows issue.refs.matches 0
expect issue.refs.empty No branch or tag matches
key escape
gone issue.refs.search
$(light_and_dark $out/issue-refs-2-detail $out/issue-refs-2-detail-dark)
# New Issue: the field picks them the same way, each pick an edit of the sheet.
click toolbar.newIssue
expect dialog.title New Issue
is field:refs None
type field:title Write the tags
click field:refs
focused field:refs.search
rows field:refs.matches 3
click field:refs.match:main
wait field:refs.match:main.checked
is field:refs main
$(light_and_dark $out/issue-refs-3-sheet $out/issue-refs-3-sheet-dark)
key escape
gone field:refs.search
click dialog.submit
gone dialog.title
expect issue.title Write the tags
expect issue.ref:main main
quit
SCRIPT
session
# What the app wrote, read again as the window opens.
new="$(issue_id "Write the tags")"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
rows issues.list 2
select issue:$issue
rowselected issue:$issue
expect issue.ref:feature/rows feature/rows
expect issue.ref:v1.0 v1.0
gone issue.ref:gone-branch
select issue:$new
rowselected issue:$new
expect issue.ref:main main
quit
SCRIPT
session
}

# ---- a pick far down a picker of several ----
part_picker_place() {
begin picker-place
numbers_repo
# main, then x01 to x20, as git lists them: more rows than the list shows.
for i in $(seq -w 1 20); do git branch "x$i"; done
issue="$(git issue create -l todo "Draw the rows" | created)"
other="$(git issue create -l todo "Draw the columns" | created)"
open_repo
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
rows issues.list 2
select issue:$issue
rowselected issue:$issue
click issue.refs.pick
focused issue.refs.search
rows issue.refs.matches 21
rowselected issue.refs.match:main
# Down the list to x15, out of sight at first, and picked by Return: the popover stays open, the
# row still selected and in sight, the list scrolled as it was.
$(for _ in $(seq 1 15); do echo "key down"; done)
rowselected issue.refs.match:x15
scrolled issue.refs.matches y
key return
expect issue.ref:x15 x15
wait issue.refs.match:x15.checked
selected issue.refs.matches 1
rowselected issue.refs.match:x15
scrolled issue.refs.matches y
focused issue.refs.search
# The next one picked from there.
key down
key return
expect issue.ref:x16 x16
wait issue.refs.match:x16.checked
rowselected issue.refs.match:x16
selected issue.refs.matches 1
$(light_and_dark $out/picker-place-1-picked $out/picker-place-1-picked-dark)
key escape
gone issue.refs.search
expect issue.ref:x15 x15
expect issue.ref:x16 x16
# Opened again, it stands at its first row, at the top of the list, so Return picks the closest.
click issue.refs.pick
focused issue.refs.search
firstshown issue.refs.matches
rowselected issue.refs.match:main
# Down the list again, closed with no pick, and opened on another issue: there too it stands at
# its first row.
$(for _ in $(seq 1 15); do echo "key down"; done)
rowselected issue.refs.match:x15
key escape
gone issue.refs.search
select issue:$other
rowselected issue:$other
click issue.refs.pick
focused issue.refs.search
firstshown issue.refs.matches
rowselected issue.refs.match:main
key escape
gone issue.refs.search
quit
SCRIPT
session
}

# ---- the issues filtered by their author ----
part_issue_authors() {
begin issue-authors
numbers_repo
# Two issues of Ada's, two of Grace's, and one of another Ada Lovelace's, of another address.
ada1="$(git issue create -l todo "Read the issues" | created)"
ada2="$(git issue create -l gap "Write the issues" | created)"
grace1="$(issue_by "Grace Hopper" grace@example.com "Fix the compiler")"
grace2="$(issue_by "Grace Hopper" grace@example.com "Add a debugger")"
other="$(issue_by "Ada Lovelace" ada@example.org "Note the engine")"
open_repo
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
rows issues.list 5
# The menu: All Authors, then each address once by name, the address under the name, so that the
# two of one name are told apart.
is issues.author All Authors
options issues.author 4
help issues.author Author
popupmenu issues.author
checked issues.author.all
item issues.author:ada@example.com Ada Lovelace
item issues.author:ada@example.com ada@example.com
item issues.author:ada@example.org ada@example.org
item issues.author:grace@example.com grace@example.com
$(popup_light_and_dark issues.author "$out/issue-authors-1-menu")
# An author picked lists their issues alone, and the count is theirs.
choose issues.author Grace Hopper
is issues.author Grace Hopper
rows issues.list 2
wait issue:$grace1
wait issue:$grace2
expect issues.count 2 open issues
$(light_and_dark $out/issue-authors-2-picked $out/issue-authors-2-picked-dark)
# The second Ada Lovelace, by her item of the menu: her issue alone.
popupmenu issues.author
checked issues.author:grace@example.com
pick issues.author:ada@example.org
is issues.author Ada Lovelace
rows issues.list 1
wait issue:$other
# With a label: the author's issues that have it.
popupmenu issues.author
pick issues.author:ada@example.com
rows issues.list 2
choose issues.label gap
rows issues.list 1
wait issue:$ada2
choose issues.label All Labels
# All Authors lists everyone's again.
choose issues.author All Authors
is issues.author All Authors
rows issues.list 5
expect issues.count 5 open issues
quit
SCRIPT
session
}

# ---- the Issues and the milestones hidden by View ----
part_hidden_issues() {
begin hidden-issues
numbers_repo
git issue milestone create "1 Reading" > /dev/null
git issue create --milestone-id "1 Reading" "Read the issues" > /dev/null
reading_id="$(milestone_id "1 Reading")"
open_repo
# View's items of the sidebar's parts are checked while each is shown. Show Issues in Sidebar,
# chosen over a milestone's issues, takes the row Issues, its count and the milestones out of the
# sidebar, and the window shows the Changes; View › Issues and Show Milestones in Sidebar are
# dimmed, and the setting is kept across a launch.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
is sidebar.issues.badge 1
select sidebar.milestone:$reading_id
is issues.title 1 Reading
menubarmenu View
item menubar.sidebar.issues.toggle Show Issues in Sidebar
item menubar.sidebar.milestones.toggle Show Milestones in Sidebar
item menubar.sidebar.reflog.toggle Show Reflog in Sidebar
checked menubar.sidebar.issues.toggle
checked menubar.sidebar.milestones.toggle
checked menubar.sidebar.reflog.toggle
snapshot $out/hidden-issues-1-view-menu
closemenu
menubar menubar.sidebar.issues.toggle
gone sidebar.issues
gone sidebar.milestones
rows changes.files 1
holds grep -Eq '"showIssues": ?false' $tmp/state/state.json
menubardisabled menubar.area.select.issues
menubardisabled menubar.sidebar.milestones.toggle
menubarmenu View
unchecked menubar.sidebar.issues.toggle
checked menubar.sidebar.milestones.toggle
snapshot $out/hidden-issues-2-view-menu
closemenu
$(light_and_dark $out/hidden-issues-3-sidebar-light $out/hidden-issues-3-sidebar-dark)
quit
SCRIPT
session
# Launched again, they stay hidden; shown again, the row and its milestones are back. The
# milestones hidden alone leave the row Issues.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
gone sidebar.issues
gone sidebar.milestones
menubar menubar.sidebar.issues.toggle
wait sidebar.issues
is sidebar.issues.badge 1
wait sidebar.milestone:$reading_id
holds grep -Eq '"showIssues": ?true' $tmp/state/state.json
menubar menubar.sidebar.milestones.toggle
gone sidebar.milestones
wait sidebar.issues
holds grep -Eq '"showMilestones": ?false' $tmp/state/state.json
menubarmenu View
checked menubar.sidebar.issues.toggle
unchecked menubar.sidebar.milestones.toggle
closemenu
snapshot $out/hidden-issues-4-milestones-hidden
menubar menubar.sidebar.milestones.toggle
wait sidebar.milestone:$reading_id
quit
SCRIPT
session
}

# ---- the issues as a board ----
part_issue_board() {
begin issue-board
numbers_repo
# An issue in each of git-native-issuez's workflow states but review, one in a state only it names,
# a parent assigned to Ada with a sub-issue, one blocked, and one closed.
parent="$(git issue create -l core -a ada@example.com --workflow in-progress "Read the issues" | created)"
board="$(git issue create -l todo --parent "$parent" "Draw the board" | created)"
cards="$(git issue create --workflow ready --blocked-by "$board" "Draw the cards" | created)"
# A state git's config names no more: only the issue names it.
git config issue.workflowStates "backlog,ready,in-progress,review,waiting"
waiting="$(git issue create --workflow waiting "Wait for the forge" | created)"
git config --unset issue.workflowStates
old="$(git issue create "Read the old issues" | created)"
git issue close "$old" > /dev/null
test "$(count_in_state backlog)" = 1
test "$(count_in_state in-progress)" = 1
test "$(count_in_state review)" = 0
open_repo
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
gone issues.layout
select sidebar.issues
rows issues.list 3
segment issues.layout List
gone issues.board
# The toolbar's Board: a column per workflow state, the one only an issue names, then done work.
choose issues.layout Board
segment issues.layout Board
wait issues.board
gone issues.list
is column:backlog.count $(count_in_state backlog)
is column:ready.count $(count_in_state ready)
is column:in-progress.count $(count_in_state in-progress)
is column:review.count $(count_in_state review)
is column:waiting.count 1
is column:Done.count 0
expect column:review.empty No issues
expect column:Done.empty Done work is hidden
expect issues.count 4 open issues
# A card: its title, its marks and how many of its sub-issues are done, as a row has them.
expect card:$board.title Draw the board
expect card:$board.label:todo todo
expect card:$cards.blocked Blocked
expect card:$parent.label:core core
is card:$parent.progress 0/1
expect card:$parent.assignees @ada
label card:$board Draw the board
gone issue.title
$(light_and_dark $out/issue-board-1-few $out/issue-board-1-few-dark)
# A card clicked is selected, its detail beside the board.
click card:$board
axselected card:$board
expect issue.title Draw the board
$(light_and_dark $out/issue-board-2-selected $out/issue-board-2-selected-dark)
# The arrow keys: to the next column with cards, and back.
key right
axselected card:$cards
axunselected card:$board
expect issue.title Draw the cards
key left
axselected card:$board
expect issue.title Draw the board
# Past review, which has no card, to the column only an issue names, which the board scrolls to.
key right
key right
axselected card:$parent
key right
axselected card:$waiting
expect issue.title Wait for the forge
$(light_and_dark $out/issue-board-3-scrolled $out/issue-board-3-scrolled-dark)
key left
axselected card:$parent
key left
key left
axselected card:$board
# The search, a label and Closed pick the cards as they pick the rows.
type issues.search cards
wait card:$cards
gone card:$board
is column:backlog.count 0
expect column:backlog.empty No issues
click issues.search
key escape
wait card:$board
choose issues.label core
wait card:$parent
gone card:$board
choose issues.label All Labels
wait card:$board
choose issues.state Closed
wait card:$old
is column:Done.count 1
expect column:backlog.empty Open work is hidden
snapshot $out/issue-board-4-closed
choose issues.state Open
wait card:$board
# View's items: the layout shown checked; Show as List goes back to the list, Show as Board to the
# board.
menubarmenu View
checked menubar.issues.layout.board
unchecked menubar.issues.layout.list
snapshot $out/issue-board-5-view-menu
closemenu
menubar menubar.issues.layout.list
segment issues.layout List
wait issues.list
gone issues.board
# The issue selected on the board is selected in the list, its parent opened; the list hides no
# detail.
rows issues.list 4
rowselected issue:$board
menubardisabled menubar.issues.detail.toggle
menubar menubar.issues.layout.board
segment issues.layout Board
wait card:$board
# View › Hide Issue Details hides the detail beside the board, which takes the whole width; the
# button at the end of the filter's row, Show Issue Details then, shows it again. The button hides
# it, and a double click on a card selects it and shows it again.
expect issue.title Draw the board
menubartitle menubar.issues.detail.toggle Hide Issue Details
help issues.detail.toggle Hide Issue Details
menubar menubar.issues.detail.toggle
gone issue.title
axselected card:$board
menubartitle menubar.issues.detail.toggle Show Issue Details
help issues.detail.toggle Show Issue Details
$(light_and_dark $out/issue-board-12-detail-hidden $out/issue-board-12-detail-hidden-dark)
# The board alone, wider than its columns, keeps the width of the window.
width 2200
windowwidth 2200
width 1100
windowwidth 1100
click issues.detail.toggle
expect issue.title Draw the board
help issues.detail.toggle Hide Issue Details
click issues.detail.toggle
gone issue.title
doubleclick card:$cards
axselected card:$cards
expect issue.title Draw the cards
menubartitle menubar.issues.detail.toggle Hide Issue Details
help issues.detail.toggle Hide Issue Details
# A double click on the card selected keeps it selected and shows the detail again.
click issues.detail.toggle
gone issue.title
doubleclick card:$cards
axselected card:$cards
axunselected card:$board
expect issue.title Draw the cards
# A narrow window: the sidebar gives way, the board keeps a column beside the detail.
width 800
wait card:$board
$(light_and_dark $out/issue-board-6-narrow $out/issue-board-6-narrow-dark)
quit
SCRIPT
session
# A card moved: dragged within its column, to another, to done work, which closes it, and back,
# which opens it again, each against the order of `git issue ls --sort rank`; a drop where it can't
# land shows no line and moves nothing. Then Move to from a card's menu, and Move Up by its key.
second="$(git issue create "Sketch the columns" | created)"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
width 1400
select sidebar.issues
choose issues.layout Board
wait card:$second
is column:backlog.count 2
$(ranked backlog "$board $second")
# Its own place, a column only an issue names, and done work for a parent whose sub-issue is open
# take no drop, and show no line.
nocarddrop card:$second column:backlog 1
nocarddrop card:$second column:backlog 2
nocarddrop card:$second column:waiting 0
nocarddrop card:$parent column:Done 0
gone column:Done.drop
gone column:backlog.drop
# A drag held over the first gap of its column shows the line there.
cardover card:$second column:backlog 0
wait column:backlog.drop
$(light_and_dark $out/issue-board-9-drag $out/issue-board-9-drag-dark)
dragend
gone column:backlog.drop
carddrop card:$second column:backlog 0
$(ranked backlog "$second $board")
carddrop card:$second column:review 0
is column:review.count 1
$(ranked review "$second")
$(ranked in-progress "$parent")
# To done work: the issue closes, and the filter of the open issues hides it.
carddrop card:$second column:Done 0
gone card:$second
holds git issue ls -s closed -f oneline | grep -q '^$second '
choose issues.state Closed
wait card:$second
# Back to a workflow state: it opens again, last there.
carddrop card:$second column:backlog 0
gone card:$second
$(ranked backlog "$board $second")
choose issues.state Open
wait card:$second
# A card's menu: Move to, its column checked; Move Up and Move Down within it.
rightclick card:$cards
item issue.move.to
checked issue.move.to.ready
unchecked issue.move.to.backlog
# Alone in its column, it has no Move Up or Move Down.
menu 1
snapshot $out/issue-board-10-card-menu
pick issue.move.to.backlog
$(ranked backlog "$board $second $cards")
is column:ready.count 0
# The menu Issue, for the card selected: Move Up by its key.
click card:$cards
axselected card:$cards
menubarkey menubar.issue.move.up alt+cmd+up
menubarkey menubar.issue.move.down alt+cmd+down
menubardisabled menubar.issue.move.down
key alt+cmd+up
$(ranked backlog "$board $cards $second")
axselected card:$cards
menubarmenu Issue
item menubar.issue.move.to
item menubar.issue.move.up Move Up
snapshot $out/issue-board-11-issue-menu
closemenu
menubar menubar.issue.move.down
$(ranked backlog "$board $second $cards")
quit
SCRIPT
session
# Many cards: more than a column shows, and more columns than the window has room for.
for i in $(seq 1 14); do git issue create "Card $i of the backlog" > /dev/null; done
git config issue.workflowStates "backlog,ready,in-progress,review,testing,staging"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
choose issues.layout Board
wait card:$board
is column:backlog.count $(count_in_state backlog)
is column:testing.count 0
wait column:staging
taller column:backlog.cards
wider issues.board.columns
$(light_and_dark $out/issue-board-7-many $out/issue-board-7-many-dark)
click card:$board
axselected card:$board
expect issue.title Draw the board
$(light_and_dark $out/issue-board-8-many-selected $out/issue-board-8-many-selected-dark)
quit
SCRIPT
session
}

# ---- the graph of the issues ----
part_issue_graph() {
begin issue-graph
# Ada's login on the mirror's forge, by which a text names her.
mirrored_repo
# A blocker; a parent in progress whose description names the commit and Ada; its two sub-issues,
# the first waiting for the blocker, the second for the first; one whose text names the blocker;
# and six no relation joins.
blocker="$(git issue create "Read the relations" | created)"
parent="$(git issue create --workflow in-progress -m "Begun in $short, as @ada-l asked." "Lay out the graph" |
    created)"
place="$(git issue create --parent "$parent" --blocked-by "$blocker" "Place the cards" | created)"
route="$(git issue create --parent "$parent" --blocked-by "$place" "Route the lines" | created)"
legend="$(git issue create -m "Explains the lines of #$(printf %.7s "$blocker")" "Draw the legend" | created)"
zoom="$(git issue create "Zoom out" | created)"
for title in "Pick the colours" "Head the rest" "Keep the cells" "Scroll both ways" "Name the kinds"; do
    git issue create "$title" > /dev/null
done
open_repo
# The history is read first, which holds the commit the parent names. The toolbar's Graph: the
# cards in their cells, a blocker left of what waits for it, the sub-issues in their parent's frame
# under its card, the issues no relation joins under their heading, and the legend; the commits and
# the people hidden.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.history
rows history.commits 3
select sidebar.issues
rows issues.list 9
choose issues.layout Graph
segment issues.layout Graph
wait issues.graph
gone issues.list
gone issues.board
gone issues.columns.open
expect node:$parent.title Lay out the graph
expect node:$place.title Place the cards
is node:$parent.workflow in-progress
is node:$parent.progress 0/2
expect node:$place.blocked Blocked
leftof node:$blocker node:$place
leftof node:$place node:$route
above node:$parent node:$place
within node:$parent frame:$parent
within node:$place frame:$parent
within node:$route frame:$parent
expect issues.graph.notRelated Not related
above node:$legend issues.graph.notRelated
above issues.graph.notRelated node:$zoom
expect issues.graph.legend.blocks Blocks
expect issues.graph.legend.names Names
gone issues.graph.legend.commit
gone node:$short
gone node:ada@example.com
state issues.commits.toggle off
state issues.people.toggle off
help issues.commits.toggle Show Commits
label issues.people.toggle Show People
label issues.graph.canvas Graph
label node:$place Place the cards
axhas issues.graph.canvas Read the relations, Blocks, Place the cards
axhas issues.graph.canvas Place the cards, Blocks, Route the lines
axhas issues.graph.canvas Draw the legend, Names, Read the relations
$(light_and_dark $out/issue-graph-1-issues $out/issue-graph-1-issues-dark)
# The commit shown by the filter's button, Ada by View's item: each a card right of the parent, on
# its row; the legend names them, and VoiceOver their lines.
click issues.commits.toggle
wait node:$short
state issues.commits.toggle on
expect node:$short.title Spell a number
leftof node:$parent node:$short
axhas issues.graph.canvas Lay out the graph, Commit, Spell a number
menubarmenu View
checked menubar.issues.commits.toggle
unchecked menubar.issues.people.toggle
closemenu
menubar menubar.issues.people.toggle
wait node:ada@example.com
state issues.people.toggle on
expect node:ada@example.com.title Ada Lovelace
expect node:ada@example.com.shortId @ada-l
is node:ada@example.com.initials AL
leftof node:$parent node:ada@example.com
expect issues.graph.legend.commit Commit
expect issues.graph.legend.person Person
axhas issues.graph.canvas Lay out the graph, Person, Ada Lovelace
$(light_and_dark $out/issue-graph-2-commits-people $out/issue-graph-2-commits-people-dark)
# A click on an issue's card selects it, its detail beside the graph; the arrows move across the
# grid: down from the parent to its first sub-issue, right along the blockers, and back.
click node:$parent
axselected node:$parent
expect issue.title Lay out the graph
key down
axselected node:$place
axunselected node:$parent
expect issue.title Place the cards
$(light_and_dark $out/issue-graph-6-selected $out/issue-graph-6-selected-dark)
key right
axselected node:$route
expect issue.title Route the lines
key left
axselected node:$place
# The detail hidden, a double click on a card selects it and shows the detail again.
click issues.detail.toggle
gone issue.title
doubleclick node:$route
axselected node:$route
expect issue.title Route the lines
# A commit's card shows the commit in the History; a person's card opens their page.
reveal node:$short
click node:$short
wait history.summary
expect history.summary Spell a number
select sidebar.issues
# The graph, shown anew, scrolls to the card selected right after it is drawn.
axselected node:$route
reveal node:ada@example.com
click node:ada@example.com
wait author.name
is author.name Ada Lovelace
select sidebar.issues
wait node:$route
axselected node:$route
# Both hidden again, by View's item and the filter's button.
menubar menubar.issues.commits.toggle
gone node:$short
state issues.commits.toggle off
click issues.people.toggle
gone node:ada@example.com
state issues.people.toggle off
gone issues.graph.legend.person
click issues.commits.toggle
click issues.people.toggle
wait node:ada@example.com
# Zoomed in, the canvas scrolls both ways.
magnify issues.graph 1.5
wider issues.graph.canvas
taller issues.graph.canvas
wheel issues.graph.canvas 300 300
scrolled node:$parent x
scrolled node:$parent y
snapshot $out/issue-graph-3-zoomed-in
# Zoomed out, the cards show their short id and workflow state alone.
magnify issues.graph 0.4
wait node:$parent.compact
gone node:$parent.title
$(light_and_dark $out/issue-graph-4-zoomed-out $out/issue-graph-4-zoomed-out-dark)
magnify issues.graph 1
wait node:$parent.title
gone node:$parent.compact
# View's Zoom In, Zoom Out and Actual Size, by the menu and by their keys, Zoom In's by ⌘= too: each
# to the next of the scales past the one shown, the card selected kept in view; the detail hidden.
menubarkey menubar.issues.zoom.in cmd++
menubarkey menubar.issues.zoom.in.equals cmd+=
menubarkey menubar.issues.zoom.out cmd+-
menubarkey menubar.issues.zoom.actual cmd+0
click issues.detail.toggle
gone issue.title
reveal node:$route
menubar menubar.issues.zoom.in
magnified issues.graph 1.25
key cmd+shift+=
magnified issues.graph 1.5
key cmd++
magnified issues.graph 2
within node:$route issues.graph
axselected node:$route
snapshot $out/issue-graph-7-zoom-in
menubar menubar.issues.zoom.in
magnified issues.graph 2
menubar menubar.issues.zoom.actual
magnified issues.graph 1
within node:$route issues.graph
snapshot $out/issue-graph-8-actual-size
key cmd+-
magnified issues.graph 0.75
menubar menubar.issues.zoom.out
magnified issues.graph 0.5
wait node:$parent.compact
within node:$route issues.graph
snapshot $out/issue-graph-9-zoom-out
key cmd+-
magnified issues.graph 0.25
menubar menubar.issues.zoom.out
magnified issues.graph 0.25
key cmd+0
magnified issues.graph 1
wait node:$parent.title
# From a scale a pinch left between two steps, to the next either way.
magnify issues.graph 0.9
menubar menubar.issues.zoom.in
magnified issues.graph 1
magnify issues.graph 0.9
key cmd+-
magnified issues.graph 0.75
key cmd+0
magnified issues.graph 1
click issues.detail.toggle
wait issue.title
# The search narrows the graph as it narrows the list; Closed shows none, and says so.
type issues.search Zoom
wait node:$zoom
gone node:$parent
click issues.search
key escape
wait node:$parent
choose issues.state Closed
expect issues.graph.empty No closed issues
gone issues.graph.legend
choose issues.state Open
wait node:$parent
# View's items: Show as Graph checked; Show as List goes back to the list.
menubarmenu View
checked menubar.issues.layout.graph
unchecked menubar.issues.layout.board
unchecked menubar.issues.layout.list
snapshot $out/issue-graph-5-view-menu
closemenu
menubar menubar.issues.layout.list
segment issues.layout List
wait issues.list
gone issues.graph
menubar menubar.issues.layout.graph
wait node:$parent
quit
SCRIPT
session
}

# ---- the order of the issues' list ----
part_issue_order() {
begin issue-order
numbers_repo
# Six issues, each told apart by its priority and then its workflow state: two high, one in
# progress and one in the backlog, and two of the milestone 1 Release.
git issue milestone create "1 Release" > /dev/null
fix="$(git issue create -p high --workflow in-progress "Fix the parser" | created)"
docs="$(git issue create -p low --workflow backlog "Write the docs" | created)"
draw="$(git issue create -p high --workflow backlog "Draw the list" | created)"
plan="$(git issue create "Plan the release" | created)"
tag="$(git issue create -p medium --milestone-id "1 Release" "Tag the release" | created)"
sign="$(git issue create -p critical --milestone-id "1 Release" "Sign the build" | created)"
release_id="$(milestone_id "1 Release")"
open_repo
# The list's pull-down button and View › Sort Issues By: the newest first to begin with, no second
# criterion, and Then By without the first's.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
rows issues.list 6
help issues.sort Sort Issues By
label issues.sort Sort Issues By
popupmenu issues.sort
checked issues.sort:created
item issues.sort.natural Newest First
checked issues.sort.natural
item issues.sort.reversed Oldest First
unchecked issues.sort.reversed
checked issues.sort.then.none
noitem issues.sort.then:created
item issues.sort.then:priority Priority
noitem issues.sort.then.natural
$(popup_light_and_dark issues.sort "$out/issue-order-1-menu")
# By priority, the highest first, the issue with none last; the list's own menu.
popupmenu issues.sort
pick issues.sort:priority
order issues.list issue:$sign issue:$draw issue:$tag issue:$docs issue:$plan
order issues.list issue:$sign issue:$fix issue:$tag
# Then by state from View: open work in its workflow states' order, the backlog before work in
# progress; then the second reversed from the list's menu, which words it by the state.
menubar menubar.issues.sort.then:state
order issues.list issue:$sign issue:$draw issue:$fix issue:$tag issue:$docs issue:$plan
popupmenu issues.sort
checked issues.sort:priority
item issues.sort.natural Highest First
checked issues.sort.then:state
noitem issues.sort.then:priority
item issues.sort.then.reversed Done First
pick issues.sort.then.reversed
order issues.list issue:$sign issue:$fix issue:$draw issue:$tag issue:$docs issue:$plan
menubarmenu Sort Issues By
checked menubar.issues.sort:priority
checked menubar.issues.sort.natural
checked menubar.issues.sort.then:state
checked menubar.issues.sort.then.reversed
unchecked menubar.issues.sort.then.natural
snapshot $out/issue-order-2-view-menu
closemenu
$(light_and_dark $out/issue-order-3-list $out/issue-order-3-list-dark)
# A milestone's issues in the same order; its first criterion reversed from View, the lowest first.
select sidebar.milestone:$release_id
is issues.title 1 Release
rows issues.list 2
order issues.list issue:$sign issue:$tag
menubar menubar.issues.sort.reversed
order issues.list issue:$tag issue:$sign
# The board has an order of its own, Manual until another is chosen: View's items check it, and
# the list's order is kept for the list.
choose issues.layout Board
wait issues.board
menubarmenu Sort Issues By
checked menubar.issues.sort:rank
unchecked menubar.issues.sort:priority
checked menubar.issues.sort.then.none
closemenu
choose issues.layout List
wait issues.list
order issues.list issue:$tag issue:$sign
quit
SCRIPT
session
tr -d ' \n' < "$tmp/state/state.json" |
    grep -qF '"order":{"first":{"criterion":"priority","reversed":true},"then":{"criterion":"state","reversed":true}}'
# Opened again, the window sorts the list as it was: the lowest priority first, then done work
# first; None takes the second criterion away.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
rows issues.list 6
order issues.list issue:$docs issue:$tag issue:$fix issue:$draw issue:$sign
popupmenu issues.sort
checked issues.sort:priority
checked issues.sort.reversed
item issues.sort.reversed Lowest First
checked issues.sort.then:state
checked issues.sort.then.reversed
pick issues.sort.then.none
popupmenu issues.sort
checked issues.sort.then.none
noitem issues.sort.then.reversed
closemenu
order issues.list issue:$docs issue:$tag issue:$sign
quit
SCRIPT
session
}

# ---- the order of the board of the issues ----
part_issue_board_order() {
begin issue-board-order
numbers_repo
# Four cards in the backlog, two of them high, and one ready, each in the person's order by its
# key, as issues made in one second are in no order of their own.
plan="$(git issue create -p high --rank b "Plan the board" | created)"
sort="$(git issue create -p low --rank c "Sort the cards" | created)"
ring="$(git issue create -p high --rank d "Draw the ring" | created)"
say="$(git issue create --rank e "Say why" | created)"
read="$(git issue create -p high --rank b --workflow ready "Read the order" | created)"
open_repo
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
width 1400
select sidebar.issues
choose issues.layout Board
wait card:$say
# The button over the board: Manual first, top first, and no second.
help issues.sort Sort Issues By
popupmenu issues.sort
checked issues.sort:rank
item issues.sort.natural Top First
checked issues.sort.natural
checked issues.sort.then.none
$(popup_light_and_dark issues.sort "$out/issue-board-order-1-menu")
order column:backlog.cards card:$plan card:$sort card:$ring card:$say
# By Manual first, a card lands at a gap of its column, and of another.
cardover card:$say column:backlog 0
wait column:backlog.drop
gone column:backlog.refused
dragend
cardover card:$say column:ready 0
wait column:ready.drop
gone column:ready.dropon
dragend
# By priority, the highest first: the cards are reordered not, and their column says why; another
# column takes a card where the order puts it, ringed.
popupmenu issues.sort
pick issues.sort:priority
order column:backlog.cards card:$plan card:$ring card:$sort card:$say
cardrefused card:$sort column:backlog 0
expect column:backlog.refused Sort by Manual, first or then, to reorder cards
gone column:backlog.drop
$(light_and_dark $out/issue-board-order-2-refused $out/issue-board-order-2-refused-dark)
dragend
gone column:backlog.refused
cardover card:$sort column:ready 0
wait column:ready.dropon
gone column:ready.drop
$(light_and_dark $out/issue-board-order-3-ring $out/issue-board-order-3-ring-dark)
dragend
gone column:ready.dropon
rightclick card:$ring
item issue.move.to
noitem issue.move.up
noitem issue.move.down
closemenu
click card:$ring
axselected card:$ring
menubardisabled menubar.issue.move.up
menubardisabled menubar.issue.move.down
# Then by Manual, from View: a card is reordered among those of its priority, and refused outside
# them.
menubar menubar.issues.sort.then:rank
menubarmenu Sort Issues By
checked menubar.issues.sort:priority
checked menubar.issues.sort.then:rank
snapshot $out/issue-board-order-4-view-menu
closemenu
cardover card:$ring column:backlog 0
wait column:backlog.drop
dragend
cardrefused card:$ring column:backlog 3
expect column:backlog.refused Cards are reordered among those of the same priority
dragend
# In another column a card lands at a gap among those of its priority, the line there, and where
# the order puts it where it has none of them, ringed.
cardover card:$ring column:ready 1
wait column:ready.drop
gone column:ready.dropon
$(light_and_dark $out/issue-board-order-5-other-gap $out/issue-board-order-5-other-gap-dark)
dragend
cardover card:$say column:ready 0
wait column:ready.dropon
gone column:ready.drop
dragend
carddrop card:$ring column:backlog 0
order column:backlog.cards card:$ring card:$plan card:$sort card:$say
$(ranked backlog "$ring $plan $sort $say")
axselected card:$ring
key alt+cmd+down
order column:backlog.cards card:$plan card:$ring card:$sort card:$say
$(ranked backlog "$plan $ring $sort $say")
menubardisabled menubar.issue.move.down
rightclick card:$sort
noitem issue.move.up
noitem issue.move.down
closemenu
# Moved to another column, a card lands where the order puts it: the lowest priority last.
carddrop card:$sort column:ready 0
order column:ready.cards card:$read card:$sort
$(ranked ready "$read $sort")
# The list keeps its own order.
choose issues.layout List
wait issues.list
popupmenu issues.sort
checked issues.sort:created
checked issues.sort.then.none
closemenu
choose issues.layout Board
wait card:$sort
quit
SCRIPT
session
board_order='"boardOrder":{"first":{"criterion":"priority","reversed":false},'
board_order+='"then":{"criterion":"rank","reversed":false}}'
tr -d ' \n' < "$tmp/state/state.json" | grep -qF "$board_order"
# Opened again, the window sorts the board as it was.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
wait issues.board
order column:backlog.cards card:$plan card:$ring card:$say
popupmenu issues.sort
checked issues.sort:priority
checked issues.sort.then:rank
closemenu
quit
SCRIPT
session
}

# ---- the workflow state of the issue the list has selected ----
part_issue_workflow() {
begin issue-workflow
numbers_repo
# A parent with an open sub-issue, in backlog: done work takes it not.
parent="$(git issue create "Read the issues" | created)"
git issue create --parent "$parent" "Draw the list" > /dev/null
in_state backlog "$parent"
open_repo
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
segment issues.layout List
wait issue:$parent
select issue:$parent
rowselected issue:$parent
expect issue.title Read the issues
expect issue.workflow backlog
$(light_and_dark $out/issue-workflow-1-header $out/issue-workflow-1-header-dark)
# The header's pop-up: the state it is in checked, done work dimmed.
popupmenu issue.workflow.pick
checked issue.workflow.pick:backlog
unchecked issue.workflow.pick:in-progress
$(popup_light_and_dark issue.workflow.pick "$out/issue-workflow-2-open")
choose issue.workflow.pick in-progress
expect issue.workflow in-progress
holds git issue ls --workflow in-progress -f oneline | grep -q '^$parent '
# Issue › Move to, for the issue the list has selected: its state checked, another picked.
menubarmenu Issue
item menubar.issue.move.to
checked menubar.issue.move.to.in-progress
pick menubar.issue.move.to.review
expect issue.workflow review
holds git issue ls --workflow review -f oneline | grep -q '^$parent '
quit
SCRIPT
session
}

# ---- the board's columns edited ----
part_issue_columns() {
begin issue-columns
numbers_repo
# An issue in ready and one in review, of git-native-issuez's workflow states; no .gitissuez.
ready="$(git issue create --workflow ready "Draw the cards" | created)"
review="$(git issue create --workflow review "Review the board" | created)"
test ! -e .gitissuez
# The workflow states .gitissuez names, as git-native-issuez reads them.
states="git -C $tmp/repo config -f .gitissuez issue.workflowStates"
open_repo
# The board's button opens the sheet; + adds a row whose name is edited, and Cancel writes nothing.
# A column header's menu and View › Edit Columns… open it too. A state added, refused while its
# name is no workflow state's, one renamed, whose issue moves with it, and a row moved by a drag,
# by ⌥⌘↓ and by its menu's Move Up; Save writes .gitissuez.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
choose issues.layout Board
wait column:review
label issues.columns.open Edit Columns
help issues.columns.open Edit Columns…
snapshot $out/issue-columns-1-board
click issues.columns.open
expect dialog.title Edit Columns
is dialog.submit Save
rows columns.list 4
is columns.name:0 backlog
is columns.name:1 ready
is columns.name:2 in-progress
is columns.name:3 review
disabled dialog.submit
disabled columns.remove
gone columns.note
gone columns.error
$(light_and_dark $out/issue-columns-2-sheet $out/issue-columns-2-sheet-dark)
click columns.add
rows columns.list 5
is columns.name:4 new-state
rowselected columns.name:4
focused columns.name:4
click dialog.cancel
gone dialog.title
holds test ! -e $tmp/repo/.gitissuez
rightclick column:ready.header
item issues.columns.open Edit Columns
pick issues.columns.open
expect dialog.title Edit Columns
rows columns.list 4
click dialog.cancel
gone dialog.title
menubar menubar.issues.columns.open
expect dialog.title Edit Columns
click columns.add
rows columns.list 5
focused columns.name:4
type columns.name:4 Testing
wait columns.refused:4
expect columns.error Testing is not a workflow state
disabled dialog.submit
$(light_and_dark $out/issue-columns-3-refused $out/issue-columns-3-refused-dark)
type columns.name:4 testing
gone columns.refused:4
gone columns.error
leave columns.name:4
type columns.name:3 in-review
leave columns.name:3
is columns.name:3 in-review
drop columns.name:4 0
is columns.name:0 testing
rowselected columns.name:0
nodrop columns.name:0 1
key alt+cmd+down
is columns.name:1 testing
rowselected columns.name:1
rightclick columns.row:1
item columns.move.down
pick columns.move.up
is columns.name:0 testing
is columns.name:1 backlog
click dialog.submit
gone dialog.title
holds test "\$($states)" = testing,backlog,ready,in-progress,in-review
holds git -C $tmp/repo issue ls --workflow in-review -f oneline | grep -q '^$review '
wait column:in-review
wait column:testing
gone column:review
is column:in-review.count 1
quit
SCRIPT
session
test "$($states)" = testing,backlog,ready,in-progress,in-review
test "$(count_in_state review)" = 0
# A state removed that an issue is in: the note says so; once saved its column stays, only the
# issue naming it.
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
select sidebar.issues
choose issues.layout Board
wait column:testing
click issues.columns.open
expect dialog.title Edit Columns
rows columns.list 5
click columns.name:2
rowselected columns.name:2
is columns.name:2 ready
click columns.remove
rows columns.list 4
is columns.name:2 in-progress
rowselected columns.name:2
expect columns.note 1 issue is in ready, which Save removes
$(light_and_dark $out/issue-columns-4-note $out/issue-columns-4-note-dark)
# By the keyboard alone: Tab from the list edits the name of the row selected; Return ends the
# edit, the sheet staying open with the name taken; Return again saves.
click columns.name:0
rowselected columns.name:0
unfocused columns.name:0
key tab
focused columns.name:0
type columns.name:0 qa
key return
unfocused columns.name:0
expect dialog.title Edit Columns
is columns.name:0 qa
holds test "\$($states)" = testing,backlog,ready,in-progress,in-review
key return
gone dialog.title
holds test "\$($states)" = qa,backlog,in-progress,in-review
wait column:ready
is column:ready.count 1
wheel issues.board 1200 0
scrolled issues.board.columns x
snapshot $out/issue-columns-5-removed
quit
SCRIPT
session
test "$($states)" = qa,backlog,in-progress,in-review
# Where git's config sets the states, which override .gitissuez, the command is dimmed and says why.
git config issue.workflowStates "backlog,ready,in-progress,review"
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
select sidebar.issues
choose issues.layout Board
wait column:review
disabled issues.columns.open
help issues.columns.open git's config sets issue.workflowStates
menubarhelp menubar.issues.columns.open git's config sets issue.workflowStates
rightclick column:backlog.header
item issues.columns.open Edit Columns
snapshot $out/issue-columns-6-overridden
closemenu
quit
SCRIPT
session
test "$($states)" = qa,backlog,in-progress,in-review
}

# ---- the mirrors of the issues ----
part_issue_mirrors() {
begin issue-mirrors
numbers_repo
# Three mirrors, as `git issue mirror add` writes them: github, with the alias gh, the default;
# codeberg, by its host; and example, on a host of Gitea's. An issue has an id on github, 40, and
# one on codeberg, 7, as a mirror records an issue it exported, by an update of its Provider-ID.
git issue mirror add github:ada/engine --alias gh > /dev/null
git issue mirror add forgejo:codeberg.org/ada/engine > /dev/null
git issue mirror add gitea:git.example.org/ada/engine > /dev/null
git add .gitissuez
git commit -q -m "Mirror the issues"
cp .gitissuez "$tmp/gitissuez"
forty="$(on_forge "On GitHub" github:ada/engine 40)"
on_forge "On Codeberg" forgejo:ada/engine 7 > /dev/null
# What `git issue mirror` leaves of the edit below, in a clone: codeberg removed, a mirror added on
# git.example.net, a host of Forgejo's, with the alias ex, the default, and github's alias hub,
# which git issue mirror has no command for.
git clone -q "$tmp/repo" "$tmp/expected"
(cd "$tmp/expected" && git issue mirror remove codeberg > /dev/null &&
  git issue mirror add https://git.example.net/ada/engine --forge forgejo --alias ex --default > /dev/null &&
  git config -f .gitissuez mirror.github.alias hub)
open_repo
# Issue › Edit Mirrors… opens the sheet on the mirrors of .gitissuez, a row each, the default's
# radio button on; − is dimmed with no row selected, and Save while the list is as it opened. A
# click on another's radio button makes it the default, and Cancel writes nothing.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
wait issue:$forty
expect issue:$forty.forgeIds gh#40
menubartitle menubar.issues.mirrors.open Edit Mirrors…
menubar menubar.issues.mirrors.open
expect dialog.title Edit Mirrors
is dialog.submit Save
disabled dialog.submit
rows mirrors.list 3
is mirrors.name:0 github
is mirrors.address:0 github:ada/engine
is mirrors.alias:0 gh
state mirrors.default:0 on
is mirrors.name:1 codeberg
is mirrors.address:1 forgejo:ada/engine
state mirrors.default:1 off
is mirrors.name:2 example
gone mirrors.forge:0
gone mirrors.refused:0
gone mirrors.note
label mirrors.add Add Mirror
help mirrors.remove Remove Mirror
disabled mirrors.remove
$(light_and_dark $out/issue-mirrors-1-sheet $out/issue-mirrors-1-sheet-dark)
click mirrors.default:1
state mirrors.default:1 on
state mirrors.default:0 off
click dialog.cancel
gone dialog.title
holds cmp -s $tmp/repo/.gitissuez $tmp/gitissuez
quit
SCRIPT
session
cmp -s .gitissuez "$tmp/gitissuez"
# + adds a row, its address edited, its name following the address typed; a host no forge is known
# for asks for its forge, refused till one is picked; an alias another mirror has is refused on its
# row, Save dimmed. The row is made the default, github's alias changed, and codeberg removed, the
# note saying its issue keeps its id. An address that names no repository the executor alone
# refuses: Save leaves the sheet open, the refusal on its row; once mended, Save writes
# .gitissuez as git issue mirror does, and the issues are read again, github's id by its new alias.
cat > "$tmp/script" <<SCRIPT
select sidebar.issues
wait issue:$forty
menubar menubar.issues.mirrors.open
expect dialog.title Edit Mirrors
click mirrors.add
rows mirrors.list 4
is mirrors.name:3 forge
rowselected mirrors.name:3
focused mirrors.address:3
type mirrors.address:3 https://git.example.net/ada/engine
is mirrors.name:3 example-2
wait mirrors.forge:3
expect mirrors.refused:3 which forge runs git.example.net? GitHub, Gitea or Forgejo
disabled dialog.submit
choose mirrors.forge:3 Forgejo (Codeberg's)
gone mirrors.refused:3
type mirrors.alias:3 gh
expect mirrors.refused:3 gh names two mirrors
disabled dialog.submit
$(light_and_dark $out/issue-mirrors-2-refused $out/issue-mirrors-2-refused-dark)
type mirrors.alias:3 ex
gone mirrors.refused:3
click mirrors.default:3
state mirrors.default:3 on
state mirrors.default:0 off
type mirrors.alias:0 hub
click mirrors.name:1
rowselected mirrors.name:1
click mirrors.remove
rows mirrors.list 3
is mirrors.name:1 example
rowselected mirrors.name:1
expect mirrors.note 1 issue has an id on codeberg, which Save removes: the list shows it no more
$(light_and_dark $out/issue-mirrors-3-edited $out/issue-mirrors-3-edited-dark)
type mirrors.address:2 github:ada
click dialog.submit
expect mirrors.refused:2 github:ada is not a repository's address
expect dialog.title Edit Mirrors
snapshot $out/issue-mirrors-4-executor
holds cmp -s $tmp/repo/.gitissuez $tmp/gitissuez
type mirrors.address:2 https://git.example.net/ada/engine
gone mirrors.refused:2
is mirrors.name:2 example-2
click dialog.submit
gone dialog.title
holds cmp -s $tmp/repo/.gitissuez $tmp/expected/.gitissuez
expect issue:$forty.forgeIds hub#40
quit
SCRIPT
session
cmp -s .gitissuez "$tmp/expected/.gitissuez"
# − removes each of the three mirrors, the next selected after each, till the only one left is
# removed: the sheet stays open on an empty list, no row selected and − dimmed, and Cancel writes
# nothing.
cat > "$tmp/script" <<SCRIPT
select sidebar.issues
wait issue:$forty
menubar menubar.issues.mirrors.open
expect dialog.title Edit Mirrors
rows mirrors.list 3
click mirrors.name:0
rowselected mirrors.name:0
click mirrors.remove
rows mirrors.list 2
rowselected mirrors.name:0
click mirrors.remove
rows mirrors.list 1
rowselected mirrors.name:0
click mirrors.remove
rows mirrors.list 0
expect dialog.title Edit Mirrors
disabled mirrors.remove
snapshot $out/issue-mirrors-5-empty
click dialog.cancel
gone dialog.title
holds cmp -s $tmp/repo/.gitissuez $tmp/expected/.gitissuez
quit
SCRIPT
session
cmp -s .gitissuez "$tmp/expected/.gitissuez"
}

# ---- the sidebar's size ----
part_sidebar_size() {
begin sidebar-size
numbers_repo
open_repo
# The sidebar at the sizes people choose in the system's settings, small and large, which the app
# is told as the system tells it, by the default NSTableViewDefaultSizeMode: the rows, their text
# and their icons, GitDesk's own among them, are drawn at that size.
git branch -q review
git worktree add -q "$tmp/review" review
for size in 1:9d-sidebar-small 3:9e-sidebar-large; do
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
wait sidebar.refs/heads/review.symbol
wait sidebar.worktree:$tmp/review
wait sidebar.refs/heads/main.background
snapshot $out/${size#*:}
quit
SCRIPT
session -NSTableViewDefaultSizeMode "${size%%:*}"
done
}

# ---- comparing branches ----
part_compare() {
begin compare
numbers_repo
open_repo
# A branch with two commits main hasn't, and main with one the branch hasn't: the history compares
# them, each tab lists its commits, a commit of the comparison shows its details, the menu of the
# strategies picks one, and the merge button brings the branch in.
git checkout -q -b topic
echo topic > topic.txt
git add topic.txt
git commit -qm "Topic one"
git commit -q --allow-empty -m "Topic two"
topic="$(git rev-parse HEAD)"
git checkout -q main
git commit -q --allow-empty -m "Main only"
alone="$(git rev-parse HEAD)"
git branch -q feature
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
width 1024
gone sidebar.worktrees
# The button that compares is an item of the toolbar while the History is shown, and in no other
# area; the search field alone heads the history's list. The window is as wide as on the smallest
# screen.
gone toolbar.compare
snapshot $out/9d-compare-toolbar-changes
# Branch › Compare to Branch, given in the Changes, shows the History and opens the list over it in
# one press, its filter focused; Escape closes the list and leaves the History.
menubar menubar.branch.compare
focused compareList.filter
menu 3
wait toolbar.compare
snapshot $out/9d-compare-list-command
key escape
menu -1
is toolbar.compare Compare
select sidebar.history
wait toolbar.compare
is toolbar.compare Compare
label toolbar.compare Compare to Branch
help toolbar.compare Compare to Branch
height toolbar.compare toolbar.repository
snapshot $out/9d-compare-toolbar
# Its list has the filter at its top, with the focus, over a row per branch to compare with, whose
# badge counts the commits it has that main hasn't, and main has that it hasn't.
click toolbar.compare
focused compareList.filter
menu 3
item compareBranch:feature 0↓ 0↑
item compareBranch:topic 2↓ 1↑
unchecked compareBranch:topic
snapshot $out/9d-compare-list
# Its text keeps the branches whose name it matches, and one that matches none says so; Escape
# closes the list, and Return picks the first branch shown.
type compareList.filter zzz
menu 2
item compareList.noneFound Sorry, I can't find that branch
snapshot $out/9d-compare-list-none
type compareList.filter top
menu 2
item compareBranch:topic
snapshot $out/9d-compare-list-filtered
key escape
menu -1
gone compare.behind
gone compare.merge
click toolbar.compare
focused compareList.filter
menu 2
key return
menu -1
# The button's title names the branch compared; one that fits keeps the command as its help.
is toolbar.compare Compare: topic
help toolbar.compare Compare to Branch
expect compare.behind Behind (2)
expect compare.ahead Ahead (1)
state compare.behind on
rows history.commits 2
expect commit:$topic Topic two
expect compare.merge Create a merge commit
expect compare.mergeStatus This will merge 2 commits from topic into main
click commit:$topic
expect history.summary Topic two
expect history.author Ada Lovelace
snapshot $out/9d-compare
# At the window's least width, its sidebar collapsed, the button stays beside a short repository's
# name.
width 800
gone sidebar.history
wait toolbar.compare
is toolbar.compare Compare: topic
snapshot $out/9d-compare-toolbar-800
width 1024
click compare.ahead
state compare.ahead on
rows history.commits 1
expect commit:$alone Main only
click compare.strategy
menu 3
checked strategy:0
item strategy:1 Squash and merge
item strategy:1 The commits of topic are combined into one commit on main
pick strategy:1
expect compare.merge Squash and merge
click compare.strategy
pick strategy:0
expect compare.merge Create a merge commit
click compare.behind
state compare.behind on
rows history.commits 2
expect history.summary Topic two
click compare.merge
expect compare.behind Behind (0)
expect compare.empty Your branch is up to date with the compared branch (topic)
rows history.commits 0
# The commit selected before the merge is no longer in the tab: its details are gone.
gone history.summary
snapshot $out/9e-merged
# The list keeps its text, checks the branch compared, and ends the comparison.
click toolbar.compare
menu 4
is compareList.filter top
checked compareBranch:topic
pick compareList.end
gone compare.behind
wait history.count
is toolbar.compare Compare
# From the Changes, the command's list takes what is typed into its focused filter, and Return
# picks the first branch shown.
select sidebar.changes
gone toolbar.compare
menubar menubar.branch.compare
focused compareList.filter
type compareList.filter feat
menu 2
item compareBranch:feature
snapshot $out/9d-compare-list-command-filtered
key return
menu -1
is toolbar.compare Compare: feature
wait compare.behind
quit
SCRIPT
session
git merge-base --is-ancestor topic main
test "$(git log -1 --format=%p main | wc -w | tr -d ' ')" = 2
git branch -q -d topic
}

# ---- the button of the comparison in the toolbar's overflow menu ----
part_compare_overflow() {
begin compare-overflow
# A repository whose name fills the repository's button, a branch compared whose name fills the
# button of the comparison, cut in its middle, and a remote's button that says when it fetched and
# counts a commit to push: in a window as wide as the smallest screen, 1024 points, the button of the
# comparison stays beside them; as the window narrows it gives way to the overflow menu first,
# while the repository and the remote's button stay; it comes back as the window widens.
long="$tmp/the-repository-with-a-long-name"
mkdir "$long"
cd "$long"
numbers_repo
branch=topic/a-branch-whose-name-is-long-to-compare
git branch -q "$branch"
# A remote fetched from, which the branch is ahead of: the remote's button says when it fetched
# and counts the commit to push.
bare_origin main
git fetch -q
git commit -q --allow-empty -m "Not pushed"
cat > "$tmp/script" <<SCRIPT
$(onboarding "$long")
width 1024
select sidebar.history
wait toolbar.compare
click toolbar.compare
pick compareBranch:$branch
# The title is cut in its middle, its start and its end kept, and whole in the button's help.
expect toolbar.compare Compare: top
expect toolbar.compare …
expect toolbar.compare to-compare
help toolbar.compare Compare: $branch
wait toolbar.remote.badge
snapshot $out/9d-compare-toolbar-long-branch
width 800
gone sidebar.history
snapshot $out/9d-compare-toolbar-narrow
gone toolbar.compare
wait toolbar.repository
wait toolbar.remote
# There Compare to Branch leaves the list closed, and is offered again: the History stays as it is,
# with its comparison.
menubar menubar.branch.compare
menubar menubar.branch.compare
menu -1
wait compare.behind
snapshot $out/9d-compare-command-overflow
width 1024
wait toolbar.compare
help toolbar.compare Compare: $branch
snapshot $out/9d-compare-toolbar-long-name
quit
SCRIPT
session
}

# ---- the button of the comparison when the History is shown again ----
part_compare_again() {
begin compare-again
numbers_repo
git branch -q topic
head="$(git rev-parse HEAD)"
open_repo
# The button that compares draws its title and its chevron each time the History is shown: the
# first time, after the Changes, after a commit's menu took the window to the Changes, and from a
# file's menu in the Files, as the window server draws the window.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.history
wait toolbar.compare
is toolbar.compare Compare
drawn toolbar.compare
snapshot $out/compare-again-1-first
select sidebar.changes
gone toolbar.compare
select sidebar.history
wait toolbar.compare
is toolbar.compare Compare
drawn toolbar.compare
snapshot $out/compare-again-2-changes
rightclick commit:$head
pick menu.amend
gone toolbar.compare
select sidebar.history
wait toolbar.compare
drawn toolbar.compare
snapshot $out/compare-again-3-amend
select sidebar.files
wait files.tree
rightclick treeFile:numbers.txt
pick menu.fileHistory
expect history.fileHistory History of numbers.txt
wait toolbar.compare
is toolbar.compare Compare
drawn toolbar.compare
snapshot $out/compare-again-4-files
quit
SCRIPT
session
}

# ---- Back and Forward along the places the window showed ----
part_back_forward() {
begin back-forward
numbers_repo
issue="$(git issue create -l todo "Spell the numbers" | created)"
open_repo
# The toolbar's Back and Forward, beside the sidebar, and View's Back ⌘[ and Forward ⌘]: dimmed in
# the first place shown, each its help the place it goes to. The Changes, the History and the
# Issues, back by the toolbar and by ⌘[ to the Changes, forward by ⌘] to the Issues, where Back is
# enabled and Forward not, light and dark, in a window as wide as the smallest screen; in a narrow window
# they stay.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
width 1024
disabled toolbar.back
disabled toolbar.forward
help toolbar.back Back
help toolbar.forward Forward
label toolbar.back Back
label toolbar.forward Forward
menubarkey menubar.window.back cmd+[
menubarkey menubar.window.forward cmd+]
menubardisabled menubar.window.back
menubardisabled menubar.window.forward
select sidebar.history
wait history.commits
wait toolbar.back
help toolbar.back Back to Changes
disabled toolbar.forward
select sidebar.issues
wait issue:$issue
help toolbar.back Back to History
click toolbar.back
wait history.commits
help toolbar.back Back to Changes
wait toolbar.forward
help toolbar.forward Forward to Issues
key cmd+[
rows changes.files 1
disabled toolbar.back
help toolbar.forward Forward to History
menubardisabled menubar.window.back
key cmd+]
wait history.commits
help toolbar.forward Forward to Issues
key cmd+]
wait issue:$issue
wait toolbar.back
disabled toolbar.forward
help toolbar.back Back to History
menubardisabled menubar.window.forward
$(light_and_dark $out/back-forward-1-toolbar $out/back-forward-1-toolbar-dark)
width 800
wait toolbar.back
disabled toolbar.forward
snapshot $out/back-forward-2-narrow
quit
SCRIPT
session
}

# ---- what a merge foresees ----
part_merge_preview() {
begin merge-preview
numbers_repo
open_repo
# A branch whose changes conflict with main's in two files, one that merges cleanly, and one of
# a history of its own.
seq 1 20 > words.txt
git add words.txt
git commit -qm "Add words"
git checkout -q -b other
sed -i '' 's/^1$/one/' numbers.txt words.txt
git commit -qam "One"
git checkout -q -b clean main
echo clean > clean.txt
git add clean.txt
git commit -qm "Clean"
alone="$(printf '100644 blob %s\talone.txt\n' "$(echo alone | git hash-object -w --stdin)" | git mktree)"
git branch -q stranger "$(git commit-tree "$alone" -m Alone)"
git checkout -q main
sed -i '' 's/^1$/uno/' numbers.txt words.txt
git commit -qam "Uno"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
# The merge dialog reads what a merge would do before it is started: the files that would
# conflict, a merge that is clean, and histories it can't merge, whose merge it doesn't offer.
send branch.merge.open
expect dialog.title Merge into main
click branch:other
expect dialog.status There will be 2 conflicted files when merging other into main
wait dialog.submit
snapshot $out/9f-merge-conflicts
click branch:clean
expect dialog.status This will merge 1 commit from clean into main
snapshot $out/9f-merge-clean
click branch:stranger
expect dialog.status Unable to merge unrelated histories in this repository
disabled dialog.submit
snapshot $out/9f-merge-unrelated
click dialog.cancel
gone dialog.title
# The rebase dialog foresees the same conflicts, as likely.
send branch.rebase.open
expect dialog.title Rebase main
click branch:other
expect dialog.status There will likely be 2 conflicted files when rebasing main onto other
snapshot $out/9f-rebase-conflicts
click dialog.cancel
gone dialog.title
# The comparison says it above its merge button.
select sidebar.history
wait toolbar.compare
click toolbar.compare
pick compareBranch:other
expect compare.behind Behind (1)
expect compare.mergeStatus There will be 2 conflicted files when merging other into main
snapshot $out/9f-compare-conflicts
click toolbar.compare
pick compareBranch:clean
expect compare.mergeStatus This will merge 1 commit from clean into main
quit
SCRIPT
session
# Nothing was written: main and its files are as they were.
test "$(git log -1 --format=%s main)" = Uno
test -z "$(git status --porcelain --untracked-files=no)"
}

# ---- the settings and a confirmation's box ----
part_settings() {
begin settings
numbers_repo
open_repo
# Discarding a file's changes asks; with "Do not show this message again" ticked, it asks no more,
# and the state keeps that. The settings turn the prompt on again, and change what a branch switch
# does with the changes.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
run echo changed >> $tmp/repo/numbers.txt
activate
rows changes.files 2
rightclick file:numbers.txt
pick menu.discard
expect dialog.title Discard Changes
expect dialog.dontShowAgain Do not show this message again
state dialog.dontShowAgain off
click dialog.dontShowAgain
state dialog.dontShowAgain on
snapshot $out/14a-dont-show-again
click dialog.submit
rows changes.files 1
gone dialog.title
holds grep -Eq '"discardingChanges": ?false' $tmp/state/state.json
run echo changed >> $tmp/repo/numbers.txt
activate
rows changes.files 2
rightclick file:numbers.txt
pick menu.discard
rows changes.files 1
gone dialog.title
# The settings: a pane each for Integrations, Git, Appearance, Prompts, Templates and Repositories,
# switched by the toolbar, which marks the one shown and titles the window; a first start shows
# Integrations. Each change
# applies at once, a text field's once it is left, and nothing saves or cancels (ADR 0260).
appearance light
key cmd+,
keytitle Integrations
toolbarselected settings.pane.integrations
gone dialog.submit
gone dialog.cancel
# The editor and the terminal: the default, and the programs installed, TextEdit and Terminal among
# them on every Mac. Nothing is opened with them.
expect field:editor Default
expect field:terminal Default
option field:editor TextEdit
option field:terminal Terminal
gone field:name
snapshot $out/14b-settings-integrations
choose field:editor TextEdit
holds grep -q '"com.apple.TextEdit"' $tmp/state/state.json
toolbar settings.pane.git
keytitle Git
toolbarselected settings.pane.git
gone field:editor
expect field:name Ada Lovelace
# The branch a new repository starts on, as git's global config names it; a name git doesn't take
# is saved as one it does, once the field is left.
expect field:defaultBranch main
type field:defaultBranch my trunk
expect field:defaultBranch.hint Will be saved as my-trunk
run test "\$(git config --global init.defaultBranch)" = main
leave field:defaultBranch
expect field:defaultBranch my-trunk
holds test "\$(git config --global init.defaultBranch)" = my-trunk
# An email that is none says so once left, and is not written.
type field:email ada
leave field:email
expect field:email.error Not an email address
run test "\$(git config --global user.email)" = ada@example.com
type field:email ada@example.com
leave field:email
gone field:email.error
# The button that opens git's global config in the editor, which is not clicked.
expect settings.editGitConfig Edit Your Global Git Config File…
snapshot $out/14c-settings-git
toolbar settings.pane.prompts
keytitle Prompts
toolbarselected settings.pane.prompts
expect settings.confirmations Show a confirmation dialog before
expect field:discardingChanges Discarding changes
state field:discardingChanges off
state field:removingRepositories on
state field:branchSwitchBehavior:0 on
click field:discardingChanges
state field:discardingChanges on
holds grep -Eq '"discardingChanges": ?true' $tmp/state/state.json
click field:branchSwitchBehavior:1
state field:branchSwitchBehavior:1 on
state field:branchSwitchBehavior:0 off
holds grep -Eq '"branchSwitchBehavior": ?"bring"' $tmp/state/state.json
$(light_and_dark $out/14d-settings-prompts $out/14e-settings-prompts-dark)
# A change that fails to save, the state's folder not writable: the pane says so in its red bar,
# naming the file, light and dark, and the box shows what was saved.
run chmod 500 $tmp/state
click field:undoCommit
expect settings.notice Couldn't save the settings: $tmp/state/state.json can't be written
expect settings.notice can't be written, as GitDesk may not write in its folder
state field:undoCommit on
$(light_and_dark $out/14f-settings-not-saved $out/14g-settings-not-saved-dark)
run chmod 700 $tmp/state
click field:undoCommit
state field:undoCommit off
gone settings.notice
click field:undoCommit
state field:undoCommit on
key cmd+w
gone settings.confirmations
run echo changed >> $tmp/repo/numbers.txt
activate
rows changes.files 2
rightclick file:numbers.txt
pick menu.discard
expect dialog.title Discard Changes
state dialog.dontShowAgain off
click dialog.cancel
gone dialog.title
quit
SCRIPT
session
git checkout -q -- numbers.txt
# The next start keeps the settings and opens them at the pane shown last, and reads the branch a
# new repository starts on from git's global config; the branch switch asks again.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
key cmd+,
keytitle Prompts
toolbarselected settings.pane.prompts
state field:branchSwitchBehavior:1 on
state field:discardingChanges on
click field:branchSwitchBehavior:0
state field:branchSwitchBehavior:0 on
toolbar settings.pane.git
keytitle Git
expect field:defaultBranch my-trunk
key cmd+w
gone field:defaultBranch
quit
SCRIPT
session
grep -Eq '"branchSwitchBehavior": ?"ask"' "$tmp/state/state.json"
grep -Eq '"pane": ?"git"' "$tmp/state/state.json"
}

# ---- the settings' pane Appearance ----
part_appearance() {
begin appearance
empty_repo
# tabs.txt, of "a<tab>b", "<tab>c" and "<tab><tab>d", committed three hours ago, at $stamp, as $sha;
# and "<tab>e" added to it.
stamp="$(date -v-3H '+%Y-%m-%d %H:%M')"
printf 'a\tb\n\tc\n\t\td\n' > tabs.txt
git add tabs.txt
GIT_AUTHOR_DATE="$stamp:00" GIT_COMMITTER_DATE="$stamp:00" git commit -qm "Add tabs"
sha="$(git rev-parse HEAD)"
printf '\te\n' >> tabs.txt
open_repo
# The history says how long ago the commit was, and a tab of the diff reaches the next stop of 4
# columns. The diff's lines, from 0: the hunk's header, "a<tab>b", "<tab>c", "<tab><tab>d" and
# "+<tab>e". The pane Appearance changes both at once, with no new rows of the diff.
cat > "$tmp/script" <<SCRIPT
wait sidebar.history
select sidebar.history
expect byline:$sha Ada Lovelace · 3 hours ago
select sidebar.changes
rows changes.files 1
click file:tabs.txt
textcolumn diff.text 1:2 4
textcolumn diff.text 3:2 8
textcolumn diff.text 4:1 4
key cmd+,
toolbar settings.pane.appearance
keytitle Appearance
toolbarselected settings.pane.appearance
expect field:tabSize 4 (default)
options field:tabSize 9
expect field:absoluteDates Prefer absolute dates over relative
state field:absoluteDates off
$(light_and_dark $out/appearance-1-settings $out/appearance-2-settings-dark)
choose field:tabSize 8
holds grep -Eq '"tabSize": ?8' $tmp/state/state.json
click field:absoluteDates
state field:absoluteDates on
holds grep -Eq '"absoluteDates": ?true' $tmp/state/state.json
key cmd+w
gone field:tabSize
textcolumn diff.text 1:2 8
textcolumn diff.text 3:2 16
snapshot $out/appearance-3-diff
select sidebar.history
expect byline:$sha Ada Lovelace · $stamp
# A file's lines in Files, HEAD's: "a<tab>b", "<tab>c" and "<tab><tab>d".
select sidebar.files
wait files.tree
select treeFile:tabs.txt
textcolumn files.lines 0:2 8
textcolumn files.lines 1:1 8
textcolumn files.lines 2:2 16
snapshot $out/appearance-4-file
quit
SCRIPT
session
# The next start keeps both, and the pane sets them back at once.
cat > "$tmp/script" <<SCRIPT
wait sidebar.history
select sidebar.history
expect byline:$sha Ada Lovelace · $stamp
select sidebar.changes
rows changes.files 1
click file:tabs.txt
textcolumn diff.text 1:2 8
key cmd+,
keytitle Appearance
expect field:tabSize 8
state field:absoluteDates on
choose field:tabSize 2
click field:absoluteDates
state field:absoluteDates off
key cmd+w
gone field:tabSize
textcolumn diff.text 1:2 2
textcolumn diff.text 3:2 4
select sidebar.history
expect byline:$sha Ada Lovelace · 3 hours ago
quit
SCRIPT
session
grep -Eq '"tabSize": ?2' "$tmp/state/state.json"
grep -Eq '"absoluteDates": ?false' "$tmp/state/state.json"
}

# ---- a new repository, and removing it to the Trash ----
part_new_repository() {
begin new-repository
numbers_repo
open_repo
# A repository made with a .gitignore and a license, on a disk image of the test's own, which is
# then removed and moved to the Trash. A folder of a volume goes to that volume's Trash, which goes
# with the image: the run leaves nothing in the Trash of the user. The volume's name is random, as
# macOS names a second volume of the same name otherwise.
hdiutil create -quiet -size 32m -fs APFS \
  -volname "gitdesk-smoke-$(od -An -N4 -tx4 /dev/urandom | tr -d ' \n')" "$tmp/trash.dmg"
volume="$(diskutil image attach --mountOptions nobrowse "$tmp/trash.dmg" |
  awk -F'\t' '$NF ~ /^\/Volumes\// {print $NF}')"
test -d "$volume"
# A run that fails or is ended leaves the image detached.
trap 'hdiutil detach -quiet -force "$volume" 2> /dev/null || true' EXIT
trash=gitdesk-smoke-trash
# This year, as the shell passes the core its clock and time zone.
year="$(date +%Y)"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
# File › Clone Repository… opens its dialog. The Repository menu has the items of the repository
# open: those that copy its name and path are chosen, those that open it elsewhere are not.
menubartitle menubar.repository.clone.open Clone Repository
menubar menubar.repository.clone.open
expect dialog.title Clone a Repository
click dialog.cancel
gone dialog.title
menubartitle menubar.repository.openInTerminal Open in Terminal
menubartitle menubar.repository.showInFinder Show in Finder
menubartitle menubar.repository.openInEditor Open in Editor
menubartitle menubar.repository.copyName Copy Repository Name
menubartitle menubar.repository.copyPath Copy Repository Path
$(copies_exactly "menubar menubar.repository.copyPath" "$tmp/repo")
$(copies_exactly "menubar menubar.repository.copyName" repo)
menubartitle menubar.repository.create.open New Repository
# Where the folder holds a repository GitDesk knows, the dialog that creates one offers to open
# it, and opens it here.
key cmd+n
expect dialog.title Create a New Repository
gone dialog.openRepository
type field:name repo
type field:path $tmp
expect field:name.error already holds a repository
expect dialog.openRepository Open Repository
snapshot $out/14c-create-known
click dialog.openRepository
gone dialog.title
rows changes.files 1
# Made in a new window, of no repository, the new repository opens there.
menubar menubar.window.new
wait blank.addLocal
# Add only opens a repository GitDesk knows, and says so; New Repository… carries the path typed
# over as a name and a folder.
click blank.addLocal
type field:path $tmp/repo
expect dialog.submit Open Repository
snapshot $out/14c-add-known
type field:path $volume/$trash
expect dialog.submit Add Repository
click dialog.createRepository
expect dialog.title Create a New Repository
expect field:name $trash
expect field:path $volume
gone dialog.openRepository
type field:name $trash
type field:path $volume
options field:gitIgnore 6
choose field:gitIgnore Zig
expect field:gitIgnore Zig
# The year's field is there while the license picked names a year, opens with this year, and
# keeps what was typed over it while it is hidden.
gone field:year
choose field:license MIT License
expect field:license MIT License
wait field:year
expect field:year $year
gone field:license.error
type field:year 2019
choose field:license Apache License 2.0
gone field:year
choose field:license MIT License
expect field:year 2019
gone field:license.error
wait dialog.submit
snapshot $out/14c-create
click dialog.submit
gone dialog.title
rows changes.files 0
wait sidebar.refs/heads/main.current
expect changes.branchLabel Branch: main
run grep -qx zig-out/ $volume/$trash/.gitignore
run grep -q 'MIT License' $volume/$trash/LICENSE
run grep -q '2019 Ada Lovelace' $volume/$trash/LICENSE
run git -C $volume/$trash ls-files --error-unmatch .gitignore LICENSE > /dev/null
run test "\$(git -C $volume/$trash rev-list --count HEAD)" = 1
run test -z "\$(git -C $volume/$trash status --porcelain)"
# The first commit is undone as the others are: the branch has no commit then, its files are to be
# committed again, and the message is back in the form, which commits them again.
wait commit.undo
click commit.undo
expect dialog.title Undo Commit
click dialog.submit
gone dialog.title
rows changes.files 2
expect commit.summary Initial commit
gone commit.undo
expect changes.branchLabel Branch: main
run test "\$(git -C $volume/$trash symbolic-ref HEAD)" = refs/heads/main
run test -z "\$(git -C $volume/$trash rev-parse --verify --quiet HEAD)"
snapshot $out/14c-undo-first
click commit.submit
rows changes.files 0
run test "\$(git -C $volume/$trash rev-list --count HEAD)" = 1
menubar menubar.repository.remove.open
expect dialog.title Remove
expect dialog.box Also move this repository to the Trash
expect dialog.dontShowAgain Do not show this message again
click dialog.box
state dialog.box on
snapshot $out/14d-remove
click dialog.submit
gone dialog.title
run test ! -e $volume/$trash
# The window of the repository removed shows none.
wait blank.addLocal
quit
SCRIPT
session
test ! -e "$volume/$trash"
hdiutil detach -quiet "$volume"
trap - EXIT
rm "$tmp/trash.dmg"
test "$(git status --porcelain)" = "?? new.txt"
}

# ---- the repository settings ----
part_repository_settings() {
begin repository-settings
numbers_repo
open_repo
# Without a remote, the remote's button opens them to publish the branch; with one, they show its
# URL, write the ignored files to .gitignore and set the repository's own identity.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
click toolbar.remote
expect dialog.title Repository Settings
expect dialog.explanation This repository has no remote
expect dialog.submit Save and Publish Branch
snapshot $out/14e-publish
click dialog.cancel
gone dialog.title
run git -C $tmp/repo remote add origin $tmp/elsewhere.git
activate
menubar menubar.repository.settings.open
expect dialog.title Repository Settings
expect field:remoteUrl $tmp/elsewhere.git
expect dialog.submit Save
state field:gitConfig:0 on
# The name and the email are the global config's, read-only, until a local config is picked.
disabled field:name
disabled field:email
type field:ignored *.log
click field:gitConfig:1
state field:gitConfig:1 on
wait field:name
type field:name Local Name
type field:email local@example.com
wait dialog.submit
snapshot $out/14f-repository-settings
click dialog.submit
gone dialog.title
rows changes.files 2
quit
SCRIPT
session
test "$(cat .gitignore)" = "*.log"
test "$(git config --local user.name)" = "Local Name"
test "$(git config --local user.email)" = "local@example.com"
test "$(git remote get-url origin)" = "$tmp/elsewhere.git"
}

# ---- signing (docs/decisions.md) ----
part_signing() {
begin signing
numbers_repo
# A key of SSH in the part's home, with no passphrase, and a file of the allowed signers that names
# it; no agent of the person's is asked for keys, nor any gpg of theirs.
unset SSH_AUTH_SOCK
mkdir -p "$tmp/home/.ssh"
ssh-keygen -q -t ed25519 -N "" -C ada@example.com -f "$tmp/home/.ssh/id_ed25519"
echo "ada@example.com $(cut -d' ' -f1,2 "$tmp/home/.ssh/id_ed25519.pub")" > "$tmp/home/.ssh/allowed_signers"
open_repo
# The pane Git signs commits with the key picked, and checks SSH signatures with the file of the
# allowed signers typed: the box, the pop-up and the field left write git's global config at once.
# A commit made then is signed, and the history's details say its signature is good.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
key cmd+,
toolbar settings.pane.git
keytitle Git
state field:signCommits off
state field:signTags off
expect field:signingKey None
option field:signingKey ada@example.com
click field:signCommits
state field:signCommits on
holds test "\$(git config --global commit.gpgSign)" = true
choose field:signingKey ada@example.com
holds test "\$(git config --global gpg.format)" = ssh
holds test "\$(git config --global user.signingKey)" = $tmp/home/.ssh/id_ed25519.pub
expect field:allowedSigners.hint Lists the SSH keys git checks a signature with
expect field:allowedSigners.choose Choose…
type field:allowedSigners $tmp/home/.ssh/allowed_signers
leave field:allowedSigners
holds test "\$(git config --global gpg.ssh.allowedSignersFile)" = $tmp/home/.ssh/allowed_signers
$(light_and_dark $out/30a-signing-settings $out/30b-signing-settings-dark)
key cmd+w
gone field:signCommits
quit
SCRIPT
session
# A commit made with the config the settings wrote is signed.
git commit -q --allow-empty -m Signed
git cat-file commit HEAD | grep -q "BEGIN SSH SIGNATURE"
cat > "$tmp/script" <<SCRIPT
wait sidebar.history
select sidebar.history
expect commit:$(git rev-parse HEAD) Signed
click commit:$(git rev-parse HEAD)
expect history.signature Good signature
expect history.signer ada@example.com · SSH key SHA256:
$(light_and_dark $out/30c-signed-commit $out/30d-signed-commit-dark)
# The repository's own config signs nothing: a local config picked, the box cleared.
menubar menubar.repository.settings.open
expect dialog.title Repository Settings
state field:gitConfig:0 on
state field:signCommits on
disabled field:signCommits
disabled field:allowedSigners
expect field:allowedSigners $tmp/home/.ssh/allowed_signers
click field:gitConfig:1
state field:gitConfig:1 on
click field:signCommits
state field:signCommits off
snapshot $out/30e-signing-repository-settings
click dialog.submit
gone dialog.title
quit
SCRIPT
session
test "$(git config --local commit.gpgSign)" = false
test "$(git config --local --get user.signingKey)" = "$tmp/home/.ssh/id_ed25519.pub"
test "$(git config --local --get gpg.ssh.allowedSignersFile)" = "$tmp/home/.ssh/allowed_signers"
}

# ---- the key a repository connects with over SSH (docs/decisions.md) ----
part_ssh_key() {
begin ssh-key
numbers_repo
# Two keys of SSH in the part's home, each beside its .pub, and no agent of the person's: the
# settings read what ssh resolves for the host, which nothing connects to.
unset SSH_AUTH_SOCK
mkdir -p "$tmp/home/.ssh"
ssh-keygen -q -t ed25519 -N "" -C ada@example.com -f "$tmp/home/.ssh/id_ed25519"
ssh-keygen -q -t ed25519 -N "" -C work@example.com -f "$tmp/home/.ssh/work"
git remote add origin https://github.com/example/numbers.git
open_repo
# Over HTTPS the settings show no key; over SSH they show the host and the key ssh connects with,
# and pick a key, which Save writes as the repository's own core.sshCommand, and SSH Agent and
# Config unsets.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
menubar menubar.repository.settings.open
expect dialog.title Repository Settings
expect field:remoteUrl https://github.com/example/numbers.git
gone field:sshKey
click dialog.cancel
gone dialog.title
run git -C $tmp/repo remote set-url origin git@github.com:example/numbers.git
menubar menubar.repository.settings.open
expect dialog.title Repository Settings
expect field:sshKey.host github.com
expect field:sshKey.host.label Host
expect field:sshKey.connectsWith.label Connects with
is field:sshKey SSH Agent and Config
options field:sshKey 3
option field:sshKey ada@example.com
option field:sshKey work@example.com
$(light_and_dark $out/30f-ssh-key-settings $out/30g-ssh-key-settings-dark)
popupmenu field:sshKey
snapshot $out/30h-ssh-key-menu
closemenu
choose field:sshKey work@example.com
click dialog.submit
gone dialog.title
holds test "\$(git config --local core.sshCommand)" = "ssh -i '$tmp/home/.ssh/work' -o IdentitiesOnly=yes"
menubar menubar.repository.settings.open
expect dialog.title Repository Settings
is field:sshKey work@example.com
expect field:sshKey.connectsWith ~/.ssh/work
snapshot $out/30i-ssh-key-picked
choose field:sshKey SSH Agent and Config
click dialog.submit
gone dialog.title
holds test -z "\$(git config --local core.sshCommand)"
quit
SCRIPT
session
test -z "$(git config --local core.sshCommand)"
}

# ---- a commit with two tags ----
part_tags() {
begin tags
numbers_repo
open_repo
# The last commit has the tags v0.1 and v0.2: its menu deletes one of them; the Branch menu words the
# update from the default branch. The cherry-pick dialog offers a new branch, and amend mode is
# entered from the commit's menu and left.
git commit -q --allow-empty -m "Tag twice"
git tag v0.1
git tag v0.2
head="$(git rev-parse HEAD)"
# main is on a remote, which holds HEAD: amending it warns of the force push first.
bare_origin main
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
menubartitle menubar.branch.updateFromDefault Update from main
select sidebar.history
wait history.count
rightclick commit:$head
item menu.deleteTag Delete Tags v0.1 and v0.2
item menu.deleteTag:v0.1 Delete Tag v0.1
item menu.deleteTag:v0.2 Delete Tag v0.2
pick menu.deleteTag:v0.2
expect dialog.message v0.2
snapshot $out/14g-delete-tag
send dialog.submit
gone dialog.title
rightclick commit:$head
item menu.deleteTag Delete Tag v0.1
closemenu
# Cherry-picking offers a new branch, and is cancelled.
rightclick commit:$head
pick menu.cherryPick
wait dialog.newBranch
expect dialog.newBranch New Branch
snapshot $out/14h-cherry-pick
click dialog.cancel
gone dialog.title
# Amending the last commit, which the upstream holds: the warning of the force push first, whose
# box ticked turns Settings › Prompts › Force pushing off; then the form says what it amends, and
# amend mode is left.
rightclick commit:$head
pick menu.amend
$(force_push_warning Amend "$out/14j-amend-force-push")
expect commit.amending Amending: Tag twice
expect amend.stop Cancel Amend
expect commit.submit Amend last commit
expect commit.summary Tag twice
snapshot $out/14j-amend
click amend.stop
gone amend.stop
gone commit.amending
expect commit.submit Commit
wait changes.filesLabel
quit
SCRIPT
session
test "$(git tag -l)" = "v0.1"
}

# ---- a commit, a tag and a branch written to files the save panel picks ----
part_exports() {
begin exports
numbers_repo
open_repo
# The commit's menu exports its files and its tag's as a ZIP and saves its patch, the branch's menu
# its files, each to the file the UI script picks in the save panel in place of a person, which
# proposes a name of the repository's folder and the short SHA or the ref; a cancel writes nothing.
git tag v1.0
git branch topic HEAD~1
head="$(git rev-parse HEAD)"
short="$(git rev-parse --short=7 HEAD)"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.history
wait history.count
rightclick commit:$head
item menu.exportZip Export as ZIP…
item menu.savePatch Save as Patch…
item menu.exportZip:v1.0 Export v1.0 as ZIP…
snapshot $out/14k-export-menu
pick menu.exportZip
snapshot $out/14l-export-save-panel
save repo-$short.zip $tmp/commit.zip
holds test -s $tmp/commit.zip
rightclick commit:$head
pick menu.savePatch
save repo-$short.patch cancel
gone dialog.title
run test ! -e $tmp/commit.patch
rightclick commit:$head
pick menu.savePatch
save repo-$short.patch $tmp/commit.patch
holds test -s $tmp/commit.patch
rightclick commit:$head
pick menu.exportZip:v1.0
save repo-v1.0.zip $tmp/tag.zip
holds test -s $tmp/tag.zip
rightclick sidebar.refs/heads/topic
item menu.exportZip Export as ZIP…
pick menu.exportZip
save repo-topic.zip $tmp/branch.zip
holds test -s $tmp/branch.zip
quit
SCRIPT
session
# Each ZIP holds the files of its commit; the patch is the commit's, as git format-patch writes it.
for zip in commit:HEAD tag:v1.0 branch:topic; do
    test "$(unzip -Z1 "$tmp/${zip%%:*}.zip")" = "$(git ls-tree -r --name-only "${zip#*:}")"
    unzip -p "$tmp/${zip%%:*}.zip" numbers.txt | cmp - <(git show "${zip#*:}:numbers.txt")
done
grep -q '^Subject: \[PATCH\] Spell a number$' "$tmp/commit.patch"
}

# ---- commits moved by the keyboard ----
# The lines of a UI script that snapshot, in the appearance $1, the newest commit $2 held over each
# gap a move takes it to, by a drag and by the keys.
reorder_looks() {
    cat <<LOOKS
click commit:$2
selected history.commits 1
dragover commit:$2 0
snapshot $out/14i-drop-line-newest-end-$1
dragend
dragover commit:$2 2
snapshot $out/14i-drop-line-between-$1
dragend
dragover commit:$2 3
snapshot $out/14i-drop-line-under-last-$1
dragend
rightclick commit:$2
pick menu.reorder
wait reorder.carried
snapshot $out/14i-move-newest-end-$1
key down
key down
snapshot $out/14i-move-between-$1
key down
snapshot $out/14i-move-under-last-$1
key escape
gone reorder.hint
LOOKS
}

part_reorder() {
begin reorder
numbers_repo
git checkout -q -b topic
git commit -q --allow-empty -m "Topic one"
git checkout -q main
git commit -q --allow-empty -m "Main only"
git merge -q --no-ff -m "Merge branch 'topic'" topic
git branch -q -d topic
git commit -q --allow-empty -m "Over the merge"
open_repo
# HEAD is a commit over two over the merge of the comparison: the three can be written again. A
# drag of the newest held over the gaps the keys take it to, as the table draws its own line, and
# the move by the keys at the same places: the line copied and the rows carried, at the newest end,
# between two rows and under the last row that can be written again, light and dark; then two
# commits moved, under the last, with the badge that counts them. The snapshots 14i-drop-line-*
# and 14i-move-* are compared side by side (docs/manual-checks.md). Then the oldest one's menu starts a move, its hint
# over the list, which Escape ends; started again, the up arrow takes the place over the newer
# ones, at the newest end, and Return asks to stash the untracked new.txt first. Confirmed, the
# commit moves there, as git's log says, and new.txt is back with no stash left
# (docs/adr/index.md#0210).
git commit -q --allow-empty -m "Middle"
git commit -q --allow-empty -m "Newest"
over="$(git rev-parse HEAD~2)"
newest="$(git rev-parse HEAD)"
cat > "$tmp/script" <<SCRIPT
select sidebar.history
wait history.count
appearance light
$(reorder_looks light "$newest")
appearance dark
$(reorder_looks dark "$newest")
appearance light
click commit:$newest
key shift+down
selected history.commits 2
rightclick commit:$newest
pick menu.reorder
expect reorder.hint Moving 2 commits
key down
key down
key down
snapshot $out/14i-move-two-under-last-light
key escape
gone reorder.hint
click commit:$over
selected history.commits 1
rightclick commit:$over
item menu.reorder Reorder Commit
pick menu.reorder
expect reorder.hint Moving: Over the merge
expect reorder.drop Move Here
expect reorder.cancel Cancel
wait reorder.place
key escape
gone reorder.hint
rightclick commit:$over
pick menu.reorder
wait reorder.hint
key up
key up
snapshot $out/14i-move
key return
expect dialog.title Stash Changes and Reorder
snapshot $out/14i-stash-before-reorder
click dialog.submit
gone dialog.title
gone commit:$over
gone reorder.hint
quit
SCRIPT
session
test "$(git log -3 --format=%s)" = "$(printf 'Over the merge\nNewest\nMiddle')"
# The line follows the accent color, as the table's does: the newest but one, now under the top
# commit, between two rows, held there as a drag and moved there by the keys, in orange, which the
# argument gives the app alone.
newest="$(git rev-parse HEAD~1)"
cat > "$tmp/script" <<SCRIPT
select sidebar.history
wait history.count
click commit:$newest
selected history.commits 1
dragover commit:$newest 2
snapshot $out/14i-drop-line-between-orange
dragend
rightclick commit:$newest
pick menu.reorder
wait reorder.carried
key down
snapshot $out/14i-move-between-orange
key escape
gone reorder.hint
quit
SCRIPT
session -AppleAccentColor 1
test "$(git status --porcelain)" = "?? new.txt"
test -z "$(git stash list)"
}

# ---- a squash and its message ----
part_squash() {
begin squash
numbers_repo
git commit -q --allow-empty -m "Count to ten" -m "So that the numbers start small."
git commit -q --allow-empty -m "Count to twenty" -m "Co-authored-by: Bo <bo@example.com>"
git commit -q --allow-empty -m "Count to thirty"
open_repo
# The two newest commits, selected and dropped on "Count to ten": the dialog asks for the message
# of the three, GitHub Desktop's, which starts with the summary of the commit dropped on, then its
# description and the others' messages, the co-author last. Cancelled, nothing changes; dropped
# again, the message is edited, a line that starts with # too, and the squash asks to stash the
# untracked new.txt first. Confirmed, git's log has the one commit with the message typed, and
# new.txt is back with no stash left.
onto="$(git rev-parse HEAD~2)"
newest="$(git rev-parse HEAD)"
cat > "$tmp/script" <<SCRIPT
select sidebar.history
wait history.count
click commit:$newest
key shift+down
selected history.commits 2
drop commit:$newest commit:$onto
expect dialog.title Squash 3 Commits
expect dialog.submit Squash 3 Commits
expect field:summary Count to ten
expect field:description So that the numbers start small.
expect field:description Count to twenty
expect field:description Co-Authored-By: Bo <bo@example.com>
snapshot $out/14o-squash-message
click dialog.cancel
gone dialog.title
idle
run test "\$(git -C $tmp/repo rev-parse HEAD)" = $newest
drop commit:$newest commit:$onto
expect field:summary Count to ten
type field:summary
disabled dialog.submit
expect field:summary.error Required
type field:summary Count to thirty
type field:description #7 asked for it.\nIn tens.
snapshot $out/14o-squash-edited
click dialog.submit
expect dialog.title Stash Changes and Squash
click dialog.submit
gone dialog.title
gone commit:$newest
quit
SCRIPT
session
test "$(git log -2 --format=%s)" = "$(printf 'Count to thirty\nSpell a number')"
test "$(git log -1 --format=%b)" = "$(printf '#7 asked for it.\nIn tens.')"
test "$(git status --porcelain)" = "?? new.txt"
test -z "$(git stash list)"
}

# ---- a squash from a menu ----
part_squash_menu() {
begin squash-menu
numbers_repo
git commit -q --allow-empty -m "Count to ten"
git commit -q --allow-empty -m "Count to twenty"
git commit -q --allow-empty -m "Count to thirty"
open_repo
# One commit selected: its menu has no Squash, and the menu bar's is dimmed and says why. The two
# newest selected: the menu of the newest squashes them into it, the dialog counting them and
# starting with its message; cancelled, nothing changes. The menu bar's Commit squashes them into
# the oldest of them, its message first, over a stash of the untracked new.txt; git's log has the
# one commit, and new.txt is back with no stash left.
ten="$(git rev-parse HEAD~2)"
middle="$(git rev-parse HEAD~1)"
newest="$(git rev-parse HEAD)"
cat > "$tmp/script" <<SCRIPT
select sidebar.history
wait history.count
click commit:$ten
selected history.commits 1
rightclick commit:$ten
item menu.reorder Reorder Commit
noitem menu.squash
closemenu
menubarhelp menubar.commit.squash Select two or more commits to squash
click commit:$newest
key shift+down
selected history.commits 2
rightclick commit:$newest
item menu.squash Squash 2 Commits…
snapshot $out/14o-squash-by-menu
pick menu.squash
expect dialog.title Squash 2 Commits
expect dialog.submit Squash 2 Commits
expect field:summary Count to thirty
expect field:description Count to twenty
click dialog.cancel
gone dialog.title
idle
run test "\$(git -C $tmp/repo rev-parse HEAD)" = $newest
menubartitle menubar.commit.squash Squash 2 Commits…
menubarmenu Commit
item menubar.commit.squash Squash 2 Commits…
snapshot $out/14o-squash-menubar
closemenu
menubar menubar.commit.squash
expect dialog.title Squash 2 Commits
expect field:summary Count to twenty
expect field:description Count to thirty
click dialog.submit
expect dialog.title Stash Changes and Squash
click dialog.submit
gone dialog.title
gone commit:$middle
quit
SCRIPT
session
test "$(git log -2 --format=%s)" = "$(printf 'Count to twenty\nCount to ten')"
test "$(git log -1 --format=%b)" = "Count to thirty"
test "$(git status --porcelain)" = "?? new.txt"
test -z "$(git stash list)"
}

# ---- a commit's message edited ----
part_edit_message() {
begin edit-message
numbers_repo
git commit -q --allow-empty -m "Count ot ten" -m "So that the numbers start small."
git commit -q --allow-empty -m "Count to twenty"
open_repo
# The menu of the older commit edits its message: the dialog opens with it, can't be saved without
# a summary, and saved asks to stash the untracked new.txt first; confirmed, git's log has the
# message typed, the commit after it written again, and new.txt is back with no stash left. HEAD's
# message is amended over new.txt, with no question.
older="$(git rev-parse HEAD~1)"
cat > "$tmp/script" <<SCRIPT
select sidebar.history
wait history.count
click commit:$older
selected history.commits 1
rightclick commit:$older
item menu.editMessage Edit Commit Message…
pick menu.editMessage
expect dialog.title Edit Commit Message
expect dialog.submit Save Message
expect field:summary Count ot ten
expect field:description So that the numbers start small.
snapshot $out/14p-edit-message
type field:summary
disabled dialog.submit
type field:summary Count to ten
type field:description So that the numbers start small.\nIn tens.
click dialog.submit
expect dialog.title Stash Changes and Edit Message
click dialog.submit
gone dialog.title
gone commit:$older
quit
SCRIPT
session
test "$(git log -3 --format=%s)" = "$(printf 'Count to twenty\nCount to ten\nSpell a number')"
test "$(git log -1 --skip=1 --format=%b)" = "$(printf 'So that the numbers start small.\nIn tens.')"
test "$(git status --porcelain)" = "?? new.txt"
test -z "$(git stash list)"
head="$(git rev-parse HEAD)"
cat > "$tmp/script" <<SCRIPT
select sidebar.history
wait history.count
click commit:$head
selected history.commits 1
rightclick commit:$head
pick menu.editMessage
expect field:summary Count to twenty
type field:summary Count to twenty-five
click dialog.submit
gone dialog.title
gone commit:$head
quit
SCRIPT
session
test "$(git log -2 --format=%s)" = "$(printf 'Count to twenty-five\nCount to ten')"
test "$(git status --porcelain)" = "?? new.txt"
}

# ---- fixup and squash commits, and an autosquash ----
part_fixup() {
begin fixup
numbers_repo
git commit -q --allow-empty -m "Count to ten"
open_repo
# The menu of "Spell a number" commits the untracked new.txt as its fixup, the summary typed in the
# form kept; the menu bar's Autosquash says why it waits until then, and the commit's menu leaves
# it out. Then ten.txt, made between the
# sessions, is committed as the squash of "Count to ten" with the summary typed, which the form
# clears, and the menu bar's
# Autosquash folds both in: git's log has the three commits, the fixup's message gone, the squash's
# words after "Count to ten".
older="$(git rev-parse HEAD~1)"
newest="$(git rev-parse HEAD)"
cat > "$tmp/script" <<SCRIPT
type commit.summary Count to eleven
select sidebar.history
wait history.count
click commit:$newest
menubarhelp menubar.history.autosquash The branch has no fixup or squash commit to fold in
rightclick commit:$older
item menu.createFixup Create Fixup Commit
item menu.createSquash Create Squash Commit
noitem menu.autosquash
pick menu.createFixup
expect history.count 4
select sidebar.changes
is commit.summary Count to eleven
quit
SCRIPT
session
test "$(git log -1 --format=%B)" = "fixup! Spell a number"
test "$(git show --format= --name-only HEAD)" = "new.txt"
test -z "$(git status --porcelain)"
echo ten > ten.txt
cat > "$tmp/script" <<SCRIPT
type commit.summary Count to eleven
select sidebar.history
wait history.count
rightclick commit:$newest
item menu.autosquash Autosquash
snapshot $out/14q-fixup-menu
pick menu.createSquash
expect history.count 5
select sidebar.changes
is commit.summary
select sidebar.history
click commit:$newest
menubar menubar.history.autosquash
expect history.count 3
quit
SCRIPT
session
test "$(git log --format=%s)" = "$(printf 'Count to ten\nSpell a number\nAdd numbers')"
test "$(git log -1 --format=%B | sed '/^$/d')" = "$(printf 'Count to ten\nCount to eleven')"
test "$(git show --format= --name-only HEAD)" = "ten.txt"
test "$(git show --format= --name-only HEAD~1)" = "$(printf 'new.txt\nnumbers.txt')"
test -z "$(git status --porcelain)"
}

# ---- a word completed in the commit form ----
part_completion() {
begin completion
numbers_repo
issue="$(git issue create -l todo "Spell every number" | created)"
short="$(printf %.7s "$issue")"
older="$(git rev-parse --short=7 HEAD~1)"
open_repo
# The summary lists the issues after `#`, which ← closes, a caret moved without typing, and Escape
# too, and the changed files after `\`, the
# only one selected, which Return inserts with a space after it. The description lists the commits
# after `c:`, the newest first, ↓ selects the older and Tab inserts it; Return inserts the issue
# by `#` and its short id, as it has no number. git's log has the message with what was inserted.
# A line under the description names the prefixes that fit beside the buttons Templates and
# Co-Authors, here two of the three, and its tooltip and its label all three in a sentence.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
is commit.completionHelp.key:0 #
is commit.completionHelp.word:1 commit
gone commit.completionHelp.key:2
help commit.completionHelp Type # to complete an issue, #cl, #fi or #re a closing word, c: a commit or \\ a
label commit.completionHelp Type # to complete an issue, #cl, #fi or #re a closing word, c: a commit or \\ a
$(light_and_dark $out/14q-completion-help $out/14q-completion-help-dark)
click commit.summary
type commit.summary Count #spell
rows completion.list 1
snapshot $out/14r-completion-issues
key left
gone completion.list
type commit.summary Count #spel
rows completion.list 1
key escape
gone completion.list
type commit.summary Count in \ne
rows completion.list 1
snapshot $out/14s-completion-files
key return
gone completion.list
click commit.description
type commit.description Over c:
rows completion.list 2
snapshot $out/14t-completion-commits
key down
key tab
gone completion.list
type commit.description Over $older #spell
rows completion.list 1
key return
gone completion.list
click commit.submit
rows changes.files 0
quit
SCRIPT
session
test "$(git log -1 --format=%s)" = "Count in new.txt"
test "$(git log -1 --format=%b | sed '/^$/d')" = "Over $older #$short"
test "$(git show --format= --name-only HEAD)" = "new.txt"
# A `#` and two letters of a closing word list the word first, its symbol a closed issue's, which
# Return inserts with its `#` and no space; the issues list at once, and Return inserts the issue.
# The commit closes the issue, with it as its Fixed-By.
echo eleven > eleven.txt
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
click commit.summary
type commit.summary Count #cl
rows completion.list 1
snapshot $out/14u-completion-keyword
key return
is commit.summary Count Closes #
rows completion.list 1
snapshot $out/14v-completion-keyword-issues
key return
gone completion.list
expect commit.summary Count Closes #$short
click commit.submit
rows changes.files 0
quit
SCRIPT
session
test "$(git log -1 --format=%s | sed 's/ *$//')" = "Count Closes #$short"
git issue show "$issue" | grep -q "^Issue $short \[closed\]"
git issue show "$issue" | grep -q "^Fixed-By: $(git rev-parse HEAD)$"
}

# ---- a word completed in an issue's text ----
part_issue_completion() {
begin issue-completion
# Bob, the author of the last commit, has no login on the mirror's forge.
mirrored_repo --author "Bob Builder <bob@example.com>"
older="$(git rev-parse --short=7 HEAD~1)"
issue="$(git issue create -l todo -m "Every number in words." "Spell every number" | created)"
short="$(printf %.7s "$issue")"
open_repo
# The comment field, the description edited in the detail and New Issue's description each list
# the issues after `#`, which Return inserts by `#` and the short id, and the commits after `c:`,
# the newest first, ↓ selects the older and Tab inserts it, and the files after `\`, changed or of
# HEAD's tree, as numbers.txt, which Return inserts as a code span, in the description saved byte
# for byte. Escape closes the list,
# not the edit or the sheet, and ⌘Return writes the comment and saves the description while no list
# shows. A line by each field names the four prefixes, `@` a person's last. `@` lists the people by
# name, Return inserting `@` and the login where the mirror's forge knows one, else the name; an
# address as `a@b.c` lists none.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
rows issues.list 1
select issue:$issue
expect issue.title Spell every number
is issue.comment.completionHelp.key:1 c:
is issue.comment.completionHelp.word:1 commit
is issue.comment.completionHelp.key:2 \\
is issue.comment.completionHelp.word:2 file
is issue.comment.completionHelp.key:3 @
is issue.comment.completionHelp.word:3 person
gone issue.comment.completionHelp.key:4
label issue.comment.completionHelp Type # to complete an issue, c: a commit, \\ a file or @ a person
help issue.comment.completionHelp Type # to complete an issue, c: a commit, \\ a file or @ a person
$(light_and_dark $out/issue-completion-0-comment-help $out/issue-completion-0-comment-help-dark)
click issue.comment.field
type issue.comment.field See #spell
rows completion.list 1
snapshot $out/issue-completion-1-comment
key return
gone completion.list
expect issue.comment.field See #$short
type issue.comment.field See #$short after c:
rows completion.list 3
key down
key tab
gone completion.list
expect issue.comment.field after $older
type issue.comment.field See #spel
rows completion.list 1
type issue.comment.field See \\w
rows completion.list 1
key escape
gone completion.list
type issue.comment.field See \\umb
rows completion.list 1
key return
gone completion.list
richstyle issue.comment.field code numbers.txt
expect issue.comment.field See numbers.txt
type issue.comment.field See #$short after $older, @bob
rows completion.list 1
snapshot $out/issue-completion-1-comment-person
key return
gone completion.list
expect issue.comment.field See #$short after $older, Bob Builder
type issue.comment.field See #$short after $older, Bob Builder and @ada
rows completion.list 1
key return
gone completion.list
expect issue.comment.field See #$short after $older, Bob Builder and @ada-l
type issue.comment.field See #$short after $older, Bob Builder and @ada-l or a@b.c
gone completion.list
key cmd+return
# Written from rich text, as the description below, the address typed as text is escaped in the
# Markdown stored, and read as it was typed.
expect issue.comment:0.text See #$short after $older, Bob Builder and @ada-l or a@b.c
is issue.comment.field
click issue.description.edit
focused issue.description.field
is issue.description.completionHelp.key:1 c:
is issue.description.completionHelp.key:2 \\
is issue.description.completionHelp.key:3 @
gone issue.description.completionHelp.key:4
snapshot $out/issue-completion-2-description-help
type issue.description.field Words #spell
rows completion.list 1
snapshot $out/issue-completion-2-description
key escape
gone completion.list
focused issue.description.field
type issue.description.field Words #spel
rows completion.list 1
key return
gone completion.list
expect issue.description.field Words #$short
type issue.description.field Words #$short after c:
rows completion.list 3
key down
key tab
gone completion.list
expect issue.description.field after $older
type issue.description.field Words #spe
rows completion.list 1
type issue.description.field Words \\w
rows completion.list 1
key escape
gone completion.list
type issue.description.field Words #$short after $older by @bob
rows completion.list 1
snapshot $out/issue-completion-2-description-person
key return
gone completion.list
expect issue.description.field Words #$short after $older by Bob Builder
type issue.description.field Words #$short after $older by Bob Builder, @ada
rows completion.list 1
key return
gone completion.list
type issue.description.field Words #$short after $older by Bob Builder, @ada-l or a@b.c in \\w.t
rows completion.list 1
snapshot $out/issue-completion-2-description-file
key return
gone completion.list
richstyle issue.description.field code new.txt
expect issue.description.field Words #$short after $older by Bob Builder, @ada-l or a@b.c in new.txt
key cmd+return
gone issue.description.field
# Written from rich text, the address typed as text is escaped in the Markdown stored, so no forge
# links it, and read as it was typed; the path is a code span.
expect issue.description Words #$short after $older by Bob Builder, @ada-l or a@b.c in new.txt
click toolbar.newIssue
expect dialog.title New Issue
is field:description.completionHelp.key:1 c:
is field:description.completionHelp.key:2 \\
is field:description.completionHelp.key:3 @
gone field:description.completionHelp.key:4
snapshot $out/issue-completion-3-new-help
type field:title Say the numbers
click field:description
type field:description Like #spell
rows completion.list 1
snapshot $out/issue-completion-3-new
key escape
gone completion.list
expect dialog.title New Issue
type field:description Like #spel
rows completion.list 1
key return
gone completion.list
expect field:description Like #$short
type field:description Like #$short after c:
rows completion.list 3
key down
key tab
gone completion.list
expect field:description after $older
type field:description Like #spe
rows completion.list 1
type field:description Like \\w
rows completion.list 1
key escape
gone completion.list
type field:description Like #$short after $older by @bob
rows completion.list 1
snapshot $out/issue-completion-3-new-person
key return
gone completion.list
expect field:description Like #$short after $older by Bob Builder
type field:description Like #$short after $older by Bob Builder, @ada
rows completion.list 1
key return
gone completion.list
type field:description Like #$short after $older by Bob Builder, @ada-l or a@b.c
gone completion.list
click dialog.submit
gone dialog.title
quit
SCRIPT
session
git issue show "$issue" --raw | grep -qF "See #$short after $older, Bob Builder and @ada-l or a\\@b.c"
git issue show "$issue" --raw | grep -qF "Words #$short after $older by Bob Builder, @ada-l or a\\@b.c in \`new.txt\`"
new="$(issue_id "Say the numbers")"
git issue show "$new" --raw | grep -qF "Like #$short after $older by Bob Builder, @ada-l or a\\@b.c"
}

# ---- an issue's page drawn anew around the field typed into ----
part_issue_redraw() {
begin issue-redraw
numbers_repo
issue="$(git issue create -l todo -m "Every number in words." "Spell every number" | created)"
short="$(printf %.7s "$issue")"
open_repo
# A comment written from outside draws the page anew while a field is typed into, each by a key,
# as a person's typing begins its editing: the comment's and the description's, edited, with their
# list open, the comment's with an input method's composition, and the title's, edited and then
# with a composition. Each field keeps the focus, its text, its list, which Return then takes, its
# composition, also through the echo of the edit it sent, and the title the undo of its typing.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.issues
rows issues.list 1
select issue:$issue
expect issue.title Spell every number
click issue.comment.field
type issue.comment.field See #spel
key l
expect issue.comment.field See #spell
rows completion.list 1
run git -C $tmp/repo issue comment $issue -m "Written from outside." > /dev/null
expect issue.comment:0.text Written from outside.
rows completion.list 1
focused issue.comment.field
snapshot $out/issue-redraw-1-comment
key return
gone completion.list
expect issue.comment.field See #$short
compose issue.comment.field か
composing issue.comment.field か
run git -C $tmp/repo issue comment $issue -m "Written from outside again." > /dev/null
expect issue.comment:1.text Written from outside again.
focused issue.comment.field
composing issue.comment.field か
click issue.title.edit
focused issue.title.field
key x
expect issue.title.field x
run git -C $tmp/repo issue comment $issue -m "Written from outside a third time." > /dev/null
expect issue.comment:2.text Written from outside a third time.
focused issue.title.field
snapshot $out/issue-redraw-2-title
key cmd+z
expect issue.title.field Spell every number
compose issue.title.field か
idle
composing issue.title.field か
run git -C $tmp/repo issue comment $issue -m "Written from outside while composing." > /dev/null
expect issue.comment:3.text Written from outside while composing.
focused issue.title.field
composing issue.title.field か
click issue.title.cancel
gone issue.title.field
click issue.description.edit
focused issue.description.field
type issue.description.field Words #spel
key l
expect issue.description.field Words #spell
rows completion.list 1
run git -C $tmp/repo issue comment $issue -m "Written from outside a fourth time." > /dev/null
expect issue.comment:4.text Written from outside a fourth time.
rows completion.list 1
focused issue.description.field
snapshot $out/issue-redraw-3-description
key return
gone completion.list
expect issue.description.field Words #$short
quit
SCRIPT
session
}

# ---- an issue's description edited as rich text ----
part_issue_rich_text() {
begin issue-rich-text
numbers_repo
other="$(git issue create -l todo "Spell every number" | created)"
short="$(printf %.7s "$other")"
# A description of each block the editor knows and of one it doesn't, HTML, in spellings the
# editor doesn't write: `_a_`, `*` bullets, a fence of tildes and a table whose pipes line up.
before='# Plan

The work is _italic_ and has [a link](https://example.com/a).

Make this word strong.

* First point
  * Nested point
  * [ ] A task to do
* Second point

~~~zig
const x = 1;
~~~

<!-- an HTML note -->

| Fruit  | Count |
|:-------|------:|
| apples |    12 |'
after="${before/Make this word strong./Make this **word** strong.

[a link](https://example.com/a)}"
issue="$(git issue create -l todo -m "$before" "Write the plan" | created)"
# The other issue's thread starts with a comment of a list and a quote.
git issue comment "$other" -m 'A *first* look:

1. count
2. spell

> Then `done`.' > /dev/null
open_repo
# The editor shows each block as it looks, the marks gone: the heading large and bold, italic and
# the link in their paragraph, the list's items at their depths with a task, the code block and the
# HTML's source in the monospaced font, and the table's cells, the header's bold, a grid where the
# text is read and where it is edited. The bar's pop-up of the paragraph style names Body in an item
# of a list and in the code block, Heading 1 in the heading, and a dash over both. ⌘B makes the word
# selected bold, which Save writes as `**word**` in its paragraph alone: every other block, the
# table too, stays as it was read, byte for byte. The link copied and pasted in a paragraph of its own
# keeps its address. An edit
# cancelled after ⌘I writes nothing, a paragraph made a quote is Body in the pop-up, and `#`
# completes an issue within an item of the list.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
$(open_issue "$issue" "Write the plan")
expect issue.description Make this word strong.
textline issue.description 1 Plan
richstyle issue.description heading1,boldfont Plan
richstyle issue.description paragraph,italic,italicfont italic
richstyle issue.description paragraph,link a link
richstyle issue.description item,bullet,depth2 Nested point
richstyle issue.description item,task,depth2 A task to do
richstyle issue.description codeblock,mono const x = 1;
richstyle issue.description opaque,mono <!-- an HTML note -->
richstyle issue.description cell,intable,boldfont Fruit
richstyle issue.description cell,intable,plain apples
$(light_and_dark $out/issue-rich-text-1-read $out/issue-rich-text-1-read-dark)
# A link read opens its page in the browser, which the script answers in place of one.
link issue.description a link
browser https://example.com/a
click issue.description.edit
focused issue.description.field
textline issue.description.field 1 Plan
textline issue.description.field 2 The work is italic and has a link.
richstyle issue.description.field heading1,boldfont Plan
richstyle issue.description.field paragraph,italic,italicfont italic
richstyle issue.description.field paragraph,link a link
richstyle issue.description.field paragraph,plain Make this
richstyle issue.description.field item,bullet,depth1 First point
richstyle issue.description.field item,bullet,depth2 Nested point
richstyle issue.description.field item,task,depth2 A task to do
richstyle issue.description.field codeblock,mono const x = 1;
richstyle issue.description.field opaque,mono <!-- an HTML note -->
richstyle issue.description.field cell,boldfont Count
richstyle issue.description.field cell,plain 12
help issue.description.field.format.kind Paragraph Style
label issue.description.field.format Format
$(light_and_dark $out/issue-rich-text-2-editor $out/issue-rich-text-2-editor-dark)
textfind issue.description.field Nested point
is issue.description.field.format.kind Body
textfind issue.description.field A task
is issue.description.field.format.kind Body
textfind issue.description.field const x
is issue.description.field.format.kind Body
textfind issue.description.field Plan
is issue.description.field.format.kind Heading 1
textfind issue.description.field Plan\nThe work
is issue.description.field.format.kind —
textfind issue.description.field word
snapshot $out/issue-rich-text-3-selection
menubarkey menubar.format.bold cmd+b
key cmd+b
richstyle issue.description.field bold,boldfont word
richstyle issue.description.field plain strong.
snapshot $out/issue-rich-text-4-bold
textafter issue.description.field 12
snapshot $out/issue-rich-text-5-table
textfind issue.description.field a link
key cmd+c
pasteboard a link
textafter issue.description.field strong.
key return
textline issue.description.field 4
key cmd+v
textline issue.description.field 4 a link
click issue.description.save
gone issue.description.field
expect issue.description Make this
# Read after Save as it was written: the word bold, the HTML its source, the table a grid.
richstyle issue.description bold,boldfont word
richstyle issue.description plain strong.
richstyle issue.description opaque,mono <!-- an HTML note -->
richstyle issue.description cell,intable,plain apples
$(light_and_dark $out/issue-rich-text-5b-saved $out/issue-rich-text-5b-saved-dark)
holds git -C $tmp/repo issue show $issue --raw | grep -qF 'Make this **word** strong.'
click issue.description.edit
focused issue.description.field
textfind issue.description.field Second point
key cmd+i
richstyle issue.description.field italic,italicfont Second point
gone dialog.title
textafter issue.description.field A task to do
key return
textline issue.description.field 8
typeat issue.description.field Another task
richstyle issue.description.field item,task,depth2 Another task
key return
textline issue.description.field 9
key return
richstyle issue.description.field paragraph \nSecond point
typeat issue.description.field Out of the list
richstyle issue.description.field paragraph Out of the list
menubar menubar.format.numberedList
richstyle issue.description.field item,number,depth1 Out of the list
key tab
richstyle issue.description.field item,number,depth2 Out of the list
snapshot $out/issue-rich-text-6-lists
textfind issue.description.field Make this
menubar menubar.format.quote
richstyle issue.description.field quote Make this
is issue.description.field.format.kind Body
textfind issue.description.field Second
typeat issue.description.field #spell
rows completion.list 1
key return
gone completion.list
expect issue.description.field #$short
richstyle issue.description.field item,bullet,depth1 #$short
click issue.description.cancel
gone issue.description.field
quit
SCRIPT
session
raw="$(git issue show "$issue" --raw)"
holds_text "$raw" "$after" "the description is not as expected"
test "$(grep -oF '[a link](https://example.com/a)' <<< "$raw" | wc -l | tr -d ' ')" = 2
# A comment and New Issue's description are the same editor under the same bar. The comment field,
# empty, shows its placeholder and dims Comment; a word made bold and a list of two items, Tab
# nesting an item and ⇧Tab taking it back, are written as Markdown by ⌘Return, and the field is
# empty again. In New Issue, Tab takes the focus from the title to the description and out of its
# body text; a heading and a task are written, and ⌘Return creates the issue, which the page shows
# with the focus out of the comment field it had, so that ⌘I is New Issue…'s again.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
$(open_issue "$other" "Spell every number")
is issue.comment.field.placeholder Add a comment
label issue.comment.field Comment
disabled issue.comment
wait issue.comment.field.format
$(light_and_dark $out/issue-rich-text-7-comment-empty $out/issue-rich-text-7-comment-empty-dark)
click issue.comment.field
focused issue.comment.field
typeat issue.comment.field Some bold.
gone issue.comment.field.placeholder
textfind issue.comment.field bold
key cmd+b
richstyle issue.comment.field bold,boldfont bold
textafter issue.comment.field bold.
key return
textline issue.comment.field 2
menubar menubar.format.bulletedList
typeat issue.comment.field one
key return
textline issue.comment.field 3
typeat issue.comment.field two
richstyle issue.comment.field item,bullet,depth1 two
key tab
richstyle issue.comment.field item,bullet,depth2 two
focused issue.comment.field
key shift+tab
richstyle issue.comment.field item,bullet,depth1 two
wait issue.comment
$(light_and_dark $out/issue-rich-text-8-comment-written $out/issue-rich-text-8-comment-written-dark)
key cmd+return
# The comment is read as it was written, under the one before it: the word bold, the list's items
# after their bullets.
expect issue.comment:1.text Some bold.
richstyle issue.comment:1.text bold,boldfont bold
richstyle issue.comment:1.text item,bullet,depth1 one
richstyle issue.comment:1.text item,bullet,depth1 two
richstyle issue.comment:0.text italic,italicfont first
richstyle issue.comment:0.text item,number,depth1 spell
richstyle issue.comment:0.text quote,code,mono done
holds git -C $tmp/repo issue show $other --raw | grep -qF 'Some **bold**.'
is issue.comment.field
is issue.comment.field.placeholder Add a comment
disabled issue.comment
$(light_and_dark $out/issue-rich-text-9-comment-shown $out/issue-rich-text-9-comment-shown-dark)
click toolbar.newIssue
expect dialog.title New Issue
focused field:title
type field:title Say every number
key tab
focused field:description
is field:description
wait field:description.format
key tab
unfocused field:description
key shift+tab
focused field:description
menubar menubar.format.heading1
is field:description.format.kind Heading 1
typeat field:description Steps
richstyle field:description heading1,boldfont Steps
key return
textline field:description 2
is field:description.format.kind Body
menubar menubar.format.checklist
typeat field:description Count to ten
richstyle field:description item,task,depth1 Count to ten
menubarkey menubar.format.italic cmd+i
$(light_and_dark $out/issue-rich-text-10-new-issue $out/issue-rich-text-10-new-issue-dark)
key cmd+return
gone dialog.title
expect issue.title Say every number
unfocused issue.comment.field
menubarkey menubar.issue.new.open cmd+i
quit
SCRIPT
session
# The comment is the message `Some **bold**.\n\n- one\n- two`: its first paragraph the subject, and the
# list its text after the blank line, which `--raw` leaves out.
comment="$(git issue show "$other" --json)"
for said in '"subject": "Some **bold**."' '"text": "- one\n- two"'; do
    holds_text "$comment" "$said" "the comment lacks $said"
done
new="$(issue_id "Say every number")"
raw="$(git issue show "$new" --raw)"
holds_text "$raw" "$(printf '# Steps\n\n- [ ] Count to ten')" "the new issue's description is not as expected"
}

# ---- lines of a code block pasted into it ----
part_code_block_paste() {
begin code-block-paste
numbers_repo
issue="$(git issue create -l todo -m "$(printf 'Count:\n\n```\none\ntwo\n```')" "Count in code" | created)"
open_repo
# Two lines of the code block copied and pasted on a line of their own after them are written as
# four lines, each after a line feed.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
$(open_issue "$issue" "Count in code")
click issue.description.edit
focused issue.description.field
richstyle issue.description.field codeblock,mono two
textfind issue.description.field one\ntwo
key cmd+c
textafter issue.description.field two
key return
key cmd+v
richstyle issue.description.field codeblock,mono one
click issue.description.save
gone issue.description.field
quit
SCRIPT
session
raw="$(git issue show "$issue" --raw)"
holds_text "$raw" "$(printf 'one\ntwo\none\ntwo\n```')" "the code block is not as expected"
}

# ---- a line of a code block that takes another kind ----
part_code_block_kind() {
begin code-block-kind
numbers_repo
issue="$(git issue create -l todo -m "$(printf 'Count:\n\n```\none\ntwo\nthree\nfour\nfive\n```')" \
    "Count in code" | created)"
open_repo
# The second line made a paragraph and the change undone, a word typed on the last line: one code
# block of five lines is saved. Made a paragraph again: one code block of the three lines after it.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
$(open_issue "$issue" "Count in code")
click issue.description.edit
focused issue.description.field
textfind issue.description.field two
menubar menubar.format.codeBlock
richstyle issue.description.field paragraph two
key cmd+z
richstyle issue.description.field codeblock,mono two
textafter issue.description.field five
typeat issue.description.field  more
click issue.description.save
gone issue.description.field
quit
SCRIPT
session
raw="$(git issue show "$issue" --raw)"
holds_text "$raw" "$(printf '```\none\ntwo\nthree\nfour\nfive more\n```')" "the code block undone is not one"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
$(open_issue "$issue" "Count in code")
click issue.description.edit
focused issue.description.field
textfind issue.description.field two
menubar menubar.format.codeBlock
richstyle issue.description.field paragraph two
richstyle issue.description.field codeblock,mono four
snapshot $out/code-block-kind-1-paragraph
click issue.description.save
gone issue.description.field
quit
SCRIPT
session
raw="$(git issue show "$issue" --raw)"
holds_text "$raw" "$(printf 'two\n\n```\nthree\nfour\nfive more\n```')" "the lines after it are not one block"
test "$(printf '%s\n' "$raw" | grep -c '^```')" = 4
}

# ---- text pasted at the start of a table's line ----
part_table_line_paste() {
begin table-line-paste
numbers_repo
issue="$(git issue create -l todo -m "$(printf 'Fruit:\n\n| Fruit | Count |\n|---|---|\n| apples | 12 |')" \
    "Count the fruit" | created)"
open_repo
# The caret before the table, in its line: a text pasted there is a paragraph of its own before the
# table, saved before it and read so.
table="$(printf '\357\277\274')"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
$(open_issue "$issue" "Count the fruit")
click issue.description.edit
focused issue.description.field
wait issue.description.field.table:0.cell:1.0
textfind issue.description.field $table
key left
copytext Counted:
key cmd+v
textline issue.description.field 2 Counted:
textline issue.description.field 3 $table
click issue.description.save
gone issue.description.field
click issue.description.edit
focused issue.description.field
wait issue.description.field.table:0.cell:1.0
textline issue.description.field 2 Counted:
textline issue.description.field 3 $table
click issue.description.cancel
gone issue.description.field
quit
SCRIPT
session
raw="$(git issue show "$issue" --raw)"
holds_text "$raw" "$(printf 'Fruit:\n\nCounted:\n\n| Fruit')" "the paragraph is not before the table"
}

# ---- an undo that goes when its text is replaced ----
part_replaced_undo() {
begin replaced-undo
numbers_repo
printf 'Add: \n' > "$tmp/home/.gitmessage"
git config --global commit.template '~/.gitmessage'
plan="$(git issue create -l todo -m 'First words' "Write the plan" | created)"
sheep="$(git issue create -l todo -m 'Other words' "Count the sheep" | created)"
open_repo
# An edit of the title and of the description ended by Save or by Cancel, also of a text emptied:
# the undo of its typing has gone with it, so in the comment field, which shares the window's
# undo, Undo is dimmed and ⌘Z changes nothing, the text shown nor the one edited next. Its Undo
# takes back what is typed in it first, so dimmed it has no typing of another field to undo.
undone="click issue.comment.field
focused issue.comment.field
menubardisabled menubar.edit.undo
key cmd+z
is issue.comment.field"
# A template picked over a summary typed, the summary typed on and committed: the form starts from
# git's template again, and the pick's undo has gone with the message it was of, as the typing has.
# The editor of a description, which every issue shares, edited in one issue and opened in another:
# ⌘Z there leaves its text as it is, and so it does in the comment field a comment emptied.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
is commit.summary Add:
type commit.summary Mine
click commit.templates
pick commitTemplate:0
is commit.summary Add:
typeat commit.summary  new.txt
is commit.summary Add: new.txt
wait commit.submit
click commit.submit
expect commit.last Committed: Add: new.txt
is commit.summary Add:
menubardisabled menubar.edit.undo
$(open_issue "$plan" "Write the plan")
typeat issue.comment.field x
menubar menubar.edit.undo
is issue.comment.field
click issue.description.edit
focused issue.description.field
textafter issue.description.field words
typeat issue.description.field  and more
click issue.description.save
gone issue.description.field
expect issue.description First words and more
$undone
expect issue.description First words and more
click issue.description.edit
focused issue.description.field
textline issue.description.field 1 First words and more
typeat issue.description.field , cancelled
click issue.description.cancel
gone issue.description.field
$undone
click issue.description.edit
focused issue.description.field
key cmd+delete
is issue.description.field
click issue.description.cancel
gone issue.description.field
$undone
click issue.title.edit
focused issue.title.field
type issue.title.field Write the whole plan
click issue.title.save
gone issue.title.field
expect issue.title Write the whole plan
$undone
expect issue.title Write the whole plan
click issue.title.edit
focused issue.title.field
key cmd+delete
is issue.title.field
click issue.title.cancel
gone issue.title.field
$undone
expect issue.title Write the whole plan
click issue.description.edit
focused issue.description.field
textline issue.description.field 1 First words and more
click issue.description.cancel
gone issue.description.field
$(open_issue "$sheep" "Count the sheep")
click issue.description.edit
focused issue.description.field
textline issue.description.field 1 Other words
key cmd+z
textline issue.description.field 1 Other words
menubardisabled menubar.edit.undo
snapshot $out/replaced-undo-1-description
click issue.description.cancel
gone issue.description.field
typeat issue.comment.field A comment
wait issue.comment
key cmd+return
expect issue.comment:0.text A comment
is issue.comment.field
key cmd+z
is issue.comment.field
menubardisabled menubar.edit.undo
snapshot $out/replaced-undo-2-comment
quit
SCRIPT
session
test "$(git log -1 --format=%s)" = "Add: new.txt"
git issue show "$sheep" --raw | grep -qx 'Other words'
raw="$(git issue show "$plan" --raw)"
holds_text "$raw" "First words and more" "the description saved is not kept"
}

# ---- a table of an issue's text, read as a grid ----
part_issue_table() {
begin issue-table
numbers_repo
# A description of two tables: one whose columns are aligned, with a bold cell, a link in a cell and
# a note long enough to wrap, and one of words too long to fit the page, which scrolls sideways;
# and enough paragraphs after them that the page scrolls.
long='Incomprehensibilities'
description="The fruit counted, read as a grid:

| Fruit | Count | Notes |
|:------|------:|:-----:|
| **apples** | 12 | from [the orchard](https://example.com/orchard) |
| pears | 7 | a long note whose words wrap within their column where the page is narrow |

After the table, a paragraph.

| one | two | three | four | five | six |
|---|---|---|---|---|---|
| $long | $long | $long | $long | $long | the end |
$(for i in $(seq 1 30); do printf '\nA paragraph after the tables, %s.\n' "$i"; done)"
issue="$(git issue create -l todo -m "$description" "Count the fruit" | created)"
open_repo
# The description is read with each table a grid: its cells in a table view, the header's bold, the
# bold and the link of a cell's runs; a link of a cell opens its page. The wide table is wider than
# it shows and a scroll sideways over it scrolls it, while a scroll down over the other scrolls the
# page. A drag from the paragraph before the first table to the one after it selects the table whole,
# which Copy puts as its rows of cells separated by tabs. A narrow window narrows the columns. The
# description edited to one without a table leaves no table view.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
$(open_issue "$issue" "Count the fruit")
wait issue.description.table:0
wait issue.description.table:1
richstyle issue.description cell,intable,boldfont Fruit
richstyle issue.description cell,intable,bold,boldfont apples
richstyle issue.description cell,intable,link the orchard
richstyle issue.description cell,intable,plain pears
richstyle issue.description paragraph,plain After the table
$(light_and_dark $out/issue-table-1-read $out/issue-table-1-read-dark)
link issue.description the orchard
browser https://example.com/orchard
wider issue.description.table:1
wheel issue.description.table:1 400 0
scrolled issue.description.table:1 x
snapshot $out/issue-table-2-wide-scrolled
linedrag issue.description 1 3
snapshot $out/issue-table-3-selected
key cmd+c
pasteboard Fruit\tCount\tNotes\napples\t12\tfrom the orchard\npears\t7\t
pasteboard grid:\nFruit
wheel issue.description.table:0 0 200
scrolled issue.description.table:0 y
wheel issue.description.table:0 0 -2000
width 760
snapshot $out/issue-table-4-narrow
click issue.description.edit
focused issue.description.field
type issue.description.field Nothing to count.
click issue.description.save
gone issue.description.field
expect issue.description Nothing to count.
gone issue.description.table:0
gone issue.description.table:1
quit
SCRIPT
session
}

# ---- a table of an issue's text, edited in its grid ----
part_issue_table_edit() {
begin issue-table-edit
numbers_repo
# A description of two tables, the second's pipes lined up as no writer of the core lines them.
description='Before the tables.

| Fruit | Count |
|:------|------:|
| apples | 12 |
| pears | 7 |

Between the tables.

| Kept   | As   |
|--------|------|
| it     | was  |

After the tables.'
issue="$(git issue create -l todo -m "$description" "Edit the fruit" | created)"
open_repo
# A paragraph edited and saved leaves both tables as they were read, byte for byte.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
$(open_issue "$issue" "Edit the fruit")
wait issue.description.table:1
click issue.description.edit
focused issue.description.field
wait issue.description.field.table:1.cell:1.1
textafter issue.description.field Before the tables
typeat issue.description.field , counted
textline issue.description.field 1 Before the tables, counted.
click issue.description.save
gone issue.description.field
expect issue.description Before the tables, counted.
quit
SCRIPT
session
raw="$(git issue show "$issue" --raw)"
want="$(printf '%s' "$description" | sed 's/^Before the tables\.$/Before the tables, counted./')"
holds_text "$raw" "$want" "the tables were not kept byte for byte"
# The table is read and edited at the same widths and heights. A cell is edited, the bar's pop-up of
# the paragraph style Body and dimmed in it; Tab goes through the cells, each selected, and adds a
# row after the last; a column added from a cell's context menu, then deleted there; the first
# column centred from the Format menu; a text of two lines pasted into a cell as one. One undo goes
# back through the text and a cell, and a table's command; redo does it again. Delete at the start
# of the paragraph after a table selects it, and again deletes it, which undo takes back. Insert
# Table at the end puts a table whose first cell has the focus: Tab to the next cell, Return down a
# row, ⇧Tab back, ⇧Return a line broken within the cell, and Return out of the last row to a
# paragraph after it. Each key's effect is waited for before the next key.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
$(open_issue "$issue" "Edit the fruit")
wait issue.description.table:0.cell:2.1
gridmark issue.description.table:0 fruit
click issue.description.edit
focused issue.description.field
wait issue.description.field.table:0.cell:2.1
gridsame issue.description.field.table:0 fruit
textfind issue.description.field apples
focused issue.description.field.table:0.cell:1.0
typeat issue.description.field.table:0.cell:1.0 apples and plums
is issue.description.field.table:0.cell:1.0 apples and plums
richstyle issue.description.field cell,intable,plain apples and plums
is issue.description.field.format.kind Body
disabled issue.description.field.format.kind
$(light_and_dark $out/issue-table-edit-1-cell $out/issue-table-edit-1-cell-dark)
key tab
focused issue.description.field.table:0.cell:1.1
key tab
focused issue.description.field.table:0.cell:2.0
key tab
focused issue.description.field.table:0.cell:2.1
key tab
focused issue.description.field.table:0.cell:3.0
typeat issue.description.field.table:0.cell:3.0 figs
key tab
focused issue.description.field.table:0.cell:3.1
typeat issue.description.field.table:0.cell:3.1 3
rightclick issue.description.field.table:0.cell:3.1
item menu.table.addRowAbove Add Row Above
item menu.table.addColumnAfter Add Column After
item menu.table.deleteColumn Delete Column
snapshot $out/issue-table-edit-2-menu
pick menu.table.addColumnAfter
focused issue.description.field.table:0.cell:3.2
typeat issue.description.field.table:0.cell:3.2 ripe
textfind issue.description.field and plums
menubarkey menubar.format.bold cmd+b
key cmd+b
richstyle issue.description.field intable,bold,boldfont and plums
menubar menubar.format.table.alignCenter
richstyle issue.description.field intable,bold,boldfont and plums
$(light_and_dark $out/issue-table-edit-3-added $out/issue-table-edit-3-added-dark)
textafter issue.description.field.table:0.cell:3.2 ripe
rightclick issue.description.field.table:0.cell:3.2
pick menu.table.deleteColumn
gone issue.description.field.table:0.cell:0.2
focused issue.description.field.table:0.cell:3.1
copytext from\nthe orchard
textafter issue.description.field.table:0.cell:2.0 pears
key cmd+v
is issue.description.field.table:0.cell:2.0 pearsfrom the orchard
textafter issue.description.field Between the tables
typeat issue.description.field , still
textline issue.description.field 3 Between the tables, still.
key cmd+z
textline issue.description.field 3 Between the tables.
key cmd+z
is issue.description.field.table:0.cell:2.0 pears
key cmd+z
wait issue.description.field.table:0.cell:0.2
key cmd+shift+z
gone issue.description.field.table:0.cell:0.2
textfind issue.description.field After the tables
key left
key delete
tableselected issue.description.field.table:1
key delete
gone issue.description.field.table:1
key cmd+z
wait issue.description.field.table:1
textafter issue.description.field After the tables.
menubar menubar.format.table.insert
focused issue.description.field.table:2.cell:0.0
typeat issue.description.field.table:2.cell:0.0 Name
key tab
focused issue.description.field.table:2.cell:0.1
typeat issue.description.field.table:2.cell:0.1 Value
key return
focused issue.description.field.table:2.cell:1.1
typeat issue.description.field.table:2.cell:1.1 42
key shift+tab
focused issue.description.field.table:2.cell:1.0
typeat issue.description.field.table:2.cell:1.0 a
key shift+return
textline issue.description.field.table:2.cell:1.0 2
typeat issue.description.field.table:2.cell:1.0 b
key return
focused issue.description.field
typeat issue.description.field The end.
$(light_and_dark $out/issue-table-edit-4-inserted $out/issue-table-edit-4-inserted-dark)
key cmd+return
gone issue.description.field
expect issue.description The end.
wait issue.description.table:2
quit
SCRIPT
session
raw="$(git issue show "$issue" --raw)"
want="$(printf '%s\n' 'Before the tables, counted.' '' '| Fruit | Count |' '| :---: | ---: |' \
    '| apples **and plums** | 12 |' '| pears | 7 |' '| figs | 3 |' '' 'Between the tables.' '' \
    '| Kept   | As   |' '|--------|------|' '| it     | was  |' '' 'After the tables.' '' '| Name | Value |' \
    '| --- | --- |' '| a<br>b | 42 |' '' 'The end.')"
holds_text "$raw" "$want" "the description is not as expected"
}

# ---- the references of an issue's text, drawn as chips ----
part_issue_references() {
begin issue-references
mirrored_repo
# numbers.txt modified: a change of the status, which the core knows without the area Files.
echo 401 >> numbers.txt
other="$(git issue create -l todo "Spell the numbers" | created)"
othershort="$(printf %.7s "$other")"
# A description that refers to the other issue in its heading and at the end of a paragraph long
# enough to wrap, to the commit, to the file in a paragraph, a list and a quote, and to Ada in a
# table's cell; and to what the window knows none of.
description="# Follows #$othershort

Ada changed "'`numbers.txt`'" in $short, and the words of this sentence go on for long enough that \
the line breaks well before its end, which refers to #$othershort

- In a list: "'`numbers.txt`'"

> In a quote: $short

Unknown: #fffffff, @nobody, "'`gone.txt`'" and fffffff.

| Who | What |
|---|---|
| @ada-l | "'`numbers.txt`'" |"
issue="$(git issue create -l todo -m "$description" "Refer to what is known" | created)"
# A comment that mentions Ada too.
git issue comment "$issue" -m "Asked @ada-l" > /dev/null
open_repo
# The history is read first, which holds the commit. Each reference the core knows is a chip, what it
# knows none of text. The heading's chip selects the other issue; the file's shows it in the area
# Files; Tab from the words before the file's chip selects it, and the commit's next, which Return
# follows to the history; the cell's chip of Ada and the comment's show her page in the area Authors.
# A drag over the heading and the paragraph copies the chips as their words.
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
select sidebar.history
rows history.commits 3
$(open_issue "$issue" "Refer to what is known")
wait issue.description.table:0
richstyle issue.description heading1 Follows
richstyle issue.description paragraph,plain Ada changed
richstyle issue.description paragraph,plain Unknown: #fffffff, @nobody,
richstyle issue.description paragraph,code gone.txt
richstyle issue.description paragraph,plain and fffffff.
richstyle issue.description cell,intable,plain Who
$(light_and_dark $out/issue-references-1-read $out/issue-references-1-read-dark)
link issue.description #$othershort
expect issue.title Spell the numbers
select issue:$issue
expect issue.title Refer to what is known
link issue.description numbers.txt
wait files.name
expect files.name numbers.txt
select sidebar.issues
expect issue.title Refer to what is known
textfind issue.description Ada changed
key tab
key tab
key return
wait history.summary
expect history.summary Spell a number
rowselected commit:$spelled
select sidebar.issues
expect issue.title Refer to what is known
link issue.description @ada-l
wait author.name
is author.name Ada Lovelace
select sidebar.issues
expect issue.title Refer to what is known
link issue.comment:0.text @ada-l
wait author.name
is author.name Ada Lovelace
select sidebar.issues
expect issue.title Refer to what is known
linedrag issue.description 1 2
snapshot $out/issue-references-3-selected
key cmd+c
pasteboard Follows #$othershort\nAda changed numbers.txt in $short,
width 760
snapshot $out/issue-references-2-narrow
quit
SCRIPT
session
}

# ---- a patch that is not applied, and an edit stop ----
part_patches() {
begin patches
numbers_repo
open_repo
# Three patches made from commits of a branch, the first two of which main's changes of the same
# lines keep from applying: `git am` stops at the first with nothing applied. The banner and the
# conflicts dialog say so, the dialog offers no continue, and skipping it stops at the second,
# which they then name; skipping that applies the third, which ends the `git am`.
before="$(git rev-parse HEAD)"
git checkout -q -b patched
sed -i '' 's/^3$/three/' numbers.txt
git commit -qam "Spell three"
sed -i '' 's/^100$/one hundred/' numbers.txt
git commit -qam "Spell one hundred"
sed -i '' 's/^300$/three hundred/' numbers.txt
git commit -qam "Spell three hundred"
git format-patch -q -3 -o "$tmp/patches"
git checkout -q main
git branch -q -D patched
sed -i '' 's/^3$/tres/; s/^100$/cien/' numbers.txt
git commit -qam "Tres"
git am -q "$tmp/patches"/*.patch > /dev/null 2>&1 || true
test -f .git/rebase-apply/applying
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
expect changes.banner The patch “Spell three” is not applied: skip it, or abort applying patches
click banner.conflicts
expect dialog.title Patch Not Applied
expect dialog.message None of the changes of “Spell three” are in main
expect conflicts.abort Abort Applying Patches
expect conflicts.skip Skip Patch
gone dialog.submit
gone conflicts.elsewhere
snapshot $out/14k-patch-not-applied
click conflicts.skip
# The next patch doesn't apply either: the skip is done, with no failure, the dialog stays, and it
# and the banner name that patch (ADR 0187).
expect dialog.message None of the changes of “Spell one hundred” are in main
expect dialog.title Patch Not Applied
expect changes.banner The patch “Spell one hundred” is not applied: skip it, or abort applying patches
gone dialog.error
gone dialog.submit
snapshot $out/14k-next-patch-not-applied
run test "\$(cat $tmp/repo/.git/rebase-apply/next)" = 2
click conflicts.skip
gone changes.banner
gone dialog.title
run test ! -e $tmp/repo/.git/rebase-apply
quit
SCRIPT
session
test "$(git log -2 --format=%s)" = "$(printf 'Spell three hundred\nTres')"
test "$(git status --porcelain)" = "?? new.txt"
# A rebase stopped at an `edit` step with a change in the working tree: continuing is withheld,
# and the continue button's help says why.
GIT_SEQUENCE_EDITOR="sed -i '' 1s/^pick/edit/" git rebase -q -i HEAD~1 2> /dev/null
test -f .git/rebase-merge/amend
echo edited >> numbers.txt
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
expect changes.banner The rebase stopped so that you can change a commit
click banner.conflicts
expect dialog.title Resolve conflicts before Rebase
expect dialog.submit Continue Rebase
disabled dialog.submit
help dialog.submit Commit or discard your changes to tracked files to continue the rebase
# No file was conflicted: the dialog says nothing of resolving.
gone dialog.message
gone conflicts.elsewhere
snapshot $out/14l-edit-stop
click dialog.cancel
gone dialog.title
quit
SCRIPT
session
git checkout -q -- numbers.txt
git rebase --abort
git reset -q --hard "$before"
test "$(git status --porcelain)" = "?? new.txt"
# A restore of the stash that conflicts drops the stash and shows the changes, with no dialog, as
# GitHub Desktop does: the banner names the file left conflicted and opens the dialog, which has
# neither Abort nor Continue (ADR 0248); the file resolved, nothing is left.
sed -i '' 's/^3$/drei/' numbers.txt
git stash push -q -m '!!GitHub_Desktop<main>'
sed -i '' 's/^3$/trois/' numbers.txt
git commit -qam "Trois"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
select sidebar.stash
expect stash.title Stashed Changes
click stash.restore
is changes.banner 1 conflicted file left
gone dialog.title
gone sidebar.stash
snapshot $out/14n-stash-restored-with-conflicts
click banner.conflicts
expect dialog.title Resolve conflicts
wait conflict.incoming:numbers.txt
gone conflicts.abort
gone dialog.submit
click conflict.incoming:numbers.txt
gone conflict.incoming:numbers.txt
click dialog.cancel
gone dialog.title
gone changes.banner
quit
SCRIPT
session
test -z "$(git stash list)"
grep -q '^drei$' numbers.txt
git reset -q --hard "$before"
test "$(git status --porcelain)" = "?? new.txt"
# A rebase that applies patches, stopped at a commit it can't apply with no file conflicted: the
# commit makes numbers.txt executable, and main deleted it. The banner and the dialog name the
# commit, and the dialog offers no continue. Skipping it stops at the next commit, which makes
# the file not executable again and can't be applied either: the skip is done, with no failure,
# and the dialog names that commit (ADR 0187). Skipping that one applies the last, which ends the
# rebase as `git rebase --skip` does.
# The branch executable, whose first commit makes numbers.txt executable, followed, with `undone`
# as $1, by one that makes it not executable again and one that adds e.txt; main deletes the
# file, and the branch is rebased onto it by applying patches, which stops at the first commit.
# $began is the branch before the rebase.
executable_rebase() {
    git checkout -q -b executable
    git update-index --chmod=+x -- numbers.txt
    git commit -qm "Make numbers executable"
    git checkout -q -- numbers.txt
    if [ "${1-}" = undone ]; then
        git update-index --chmod=-x -- numbers.txt
        git commit -qm "Make numbers not executable"
        git checkout -q -- numbers.txt
        echo e > e.txt
        git add e.txt
        git commit -qm "Add e"
    fi
    began="$(git rev-parse HEAD)"
    git checkout -q main
    git rm -q numbers.txt
    git commit -qm "Delete numbers"
    git checkout -q executable
    git rebase -q --apply main > /dev/null 2>&1 || true
    test -d .git/rebase-apply
}
# The rebase over, the branch executable is still checked out with nothing changed; it is deleted,
# and main is where the part began.
leave_executable() {
    test "$(git branch --show-current)" = "executable"
    test "$(git status --porcelain)" = "?? new.txt"
    git checkout -q main
    git branch -q -D executable
    git reset -q --hard "$before"
}
executable_rebase undone
test ! -f .git/rebase-apply/applying
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
expect changes.banner The commit “Make numbers executable” is not applied: skip it, or abort the rebase
click banner.conflicts
expect dialog.title Commit Not Applied
expect dialog.message None of the changes of “Make numbers executable” are in the base
expect conflicts.abort Abort Rebase
expect conflicts.skip Skip Commit
gone dialog.submit
gone conflicts.elsewhere
snapshot $out/14m-commit-not-applied
click conflicts.skip
expect dialog.message None of the changes of “Make numbers not executable” are in the base
expect dialog.title Commit Not Applied
expect changes.banner The commit “Make numbers not executable” is not applied: skip it, or abort the rebase
gone dialog.error
gone dialog.submit
snapshot $out/14m-next-commit-not-applied
run test "\$(cat $tmp/repo/.git/rebase-apply/next)" = 2
click conflicts.skip
gone changes.banner
gone dialog.title
run test ! -e $tmp/repo/.git/rebase-apply
quit
SCRIPT
session
test "$(git log --format=%s main..HEAD)" = "Add e"
test "$(git rev-parse HEAD~1)" = "$(git rev-parse main)"
leave_executable
test "$(git status --porcelain)" = "?? new.txt"
# A `git am` given up at a patch that is not applied: the abort asks first, and leaves main where
# the `git am` began.
sed -i '' 's/^3$/tres/; s/^100$/cien/' numbers.txt
git commit -qam "Tres"
tres="$(git rev-parse HEAD)"
git am -q "$tmp/patches"/*.patch > /dev/null 2>&1 || true
test -f .git/rebase-apply/applying
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
click banner.conflicts
expect dialog.title Patch Not Applied
click conflicts.abort
expect dialog.title Abort Applying Patches
click dialog.submit
gone changes.banner
gone dialog.title
run test ! -e $tmp/repo/.git/rebase-apply
quit
SCRIPT
session
test "$(git rev-parse HEAD)" = "$tres"
test "$(git status --porcelain)" = "?? new.txt"
git reset -q --hard "$before"
# A `git am --3way` of two patches, each of a file main changed too, stops at the conflict of the
# first: the patch's side taken, which is its whole file, and the series continued, it stops at
# the conflict of the second, in the other file, which the banner and the dialog then hold
# (ADR 0187); that one resolved and continued, the series ends.
printf 'a\nb\nc\n' > words.txt
git add words.txt
git commit -qm "Add words"
git checkout -q -b series
sed -i '' 's/^3$/three/' numbers.txt
git commit -qam "Spell three"
sed -i '' 's/^b$/bee/' words.txt
git commit -qam "Spell b"
git format-patch -q -2 -o "$tmp/series"
git checkout -q main
git branch -q -D series
sed -i '' 's/^3$/tres/' numbers.txt
sed -i '' 's/^b$/be/' words.txt
git commit -qam "Tres y be"
git am -q --3way "$tmp/series"/*.patch > /dev/null 2>&1 || true
test -f .git/rebase-apply/applying
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
expect changes.banner Resolve 1 conflicted file to continue applying patches
click banner.conflicts
expect dialog.title Resolve conflicts before Applying Patches
wait conflict.incoming:numbers.txt
click conflict.incoming:numbers.txt
gone conflict.incoming:numbers.txt
expect dialog.submit Continue Applying Patches
click dialog.submit
wait conflict.incoming:words.txt
expect changes.banner Resolve 1 conflicted file to continue applying patches
gone dialog.error
run test "\$(cat $tmp/repo/.git/rebase-apply/next)" = 2
snapshot $out/14k-next-patch-conflicted
click conflict.incoming:words.txt
gone conflict.incoming:words.txt
click dialog.submit
gone changes.banner
gone dialog.title
run test ! -e $tmp/repo/.git/rebase-apply
quit
SCRIPT
session
test "$(git log -3 --format=%s)" = "$(printf 'Spell b\nSpell three\nTres y be')"
test "$(sed -n 3p numbers.txt)$(sed -n 2p words.txt)" = "threebee"
test "$(git status --porcelain)" = "?? new.txt"
git reset -q --hard "$before"
# A rebase that applies patches given up at a commit that is not applied: the abort asks first,
# and leaves the branch where the rebase began.
executable_rebase
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
click banner.conflicts
expect dialog.title Commit Not Applied
click conflicts.abort
expect dialog.title Abort Rebase
click dialog.submit
gone changes.banner
gone dialog.title
run test ! -e $tmp/repo/.git/rebase-apply
quit
SCRIPT
session
test "$(git rev-parse HEAD)" = "$began"
leave_executable
# A rebase that applies patches and takes a white space error for a failure
# (`--whitespace=error`) stops at a commit that adds a line with a trailing space, with nothing
# conflicted: skipping it ends the rebase, the branch then main's.
git checkout -q -b spaced
sed -i '' 's/^3$/three /' numbers.txt
git commit -qam "Spell three with a space"
git checkout -q main
echo z > z.txt
git add z.txt
git commit -qm "Add z"
git checkout -q spaced
git rebase -q --apply --whitespace=error main > /dev/null 2>&1 || true
test -d .git/rebase-apply
test -z "$(git diff --name-only --diff-filter=U)"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
expect changes.banner The commit “Spell three with a space” is not applied: skip it, or abort the rebase
click banner.conflicts
expect dialog.title Commit Not Applied
expect dialog.message None of the changes of “Spell three with a space” are in the base
gone dialog.submit
click conflicts.skip
gone changes.banner
gone dialog.title
run test ! -e $tmp/repo/.git/rebase-apply
quit
SCRIPT
session
test "$(git branch --show-current)" = "spaced"
test "$(git rev-parse HEAD)" = "$(git rev-parse main)"
test "$(git status --porcelain)" = "?? new.txt"
git checkout -q main
git branch -q -D spaced
git reset -q --hard "$before"
# A rebase that applies patches whose next commit adds a file that is in the way, not tracked:
# the first commit's conflict is resolved to its side and continued in a terminal, and the rebase
# stops at the commit that adds x.txt, not applied. Skipping it drops the commit and keeps the
# file.
git checkout -q -b adds
sed -i '' 's/^3$/three/' numbers.txt
git commit -qam "Spell three"
echo x > x.txt
git add x.txt
git commit -qm "Add x"
git checkout -q main
sed -i '' 's/^3$/tres/' numbers.txt
git commit -qam "Tres"
git checkout -q adds
git rebase -q --apply main > /dev/null 2>&1 || true
echo mine > x.txt
git checkout -q --theirs -- numbers.txt
git add numbers.txt
git rebase --continue > /dev/null 2>&1 || true
test -d .git/rebase-apply
test "$(cat .git/rebase-apply/next)" = 2
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
expect changes.banner The commit “Add x” is not applied: skip it, or abort the rebase
click banner.conflicts
expect dialog.title Commit Not Applied
expect dialog.message None of the changes of “Add x” are in the base
gone dialog.submit
snapshot $out/14m-file-in-the-way
click conflicts.skip
gone changes.banner
gone dialog.title
run test ! -e $tmp/repo/.git/rebase-apply
quit
SCRIPT
session
test "$(git branch --show-current)" = "adds"
test "$(git log --format=%s main..HEAD)" = "Spell three"
test "$(cat x.txt)" = "mine"
test "$(git status --porcelain)" = "$(printf '?? new.txt\n?? x.txt')"
rm x.txt
git checkout -q main
git branch -q -D adds
git reset -q --hard "$before"
test "$(git status --porcelain)" = "?? new.txt"
# A rebase stopped at a conflict whose markers are edited out in an editor: the file is resolved
# with no side taken, the banner says all are, and Continue adds it as it is and ends the rebase,
# as GitHub Desktop's continue stages it.
git checkout -q -b spelled
sed -i '' 's/^3$/three/' numbers.txt
git commit -qam "Spell three"
git checkout -q main
sed -i '' 's/^3$/tres/' numbers.txt
git commit -qam "Tres"
git checkout -q spelled
git rebase -q main > /dev/null 2>&1 || true
test -d .git/rebase-merge
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
# HEAD is detached while the rebase waits: the label names the branch it rebases.
expect changes.branchLabel Rebasing spelled
expect changes.banner Resolve 1 conflicted file to continue the rebase
click banner.conflicts
expect dialog.title Resolve conflicts before Rebase
wait conflict.head:numbers.txt
disabled dialog.submit
click dialog.cancel
gone dialog.title
run sed -i '' -e '/^<<<<<<< /,/^=======$/d' -e '/^>>>>>>> /d' $tmp/repo/numbers.txt
activate
expect changes.banner All conflicts are resolved: continue the rebase
click banner.conflicts
wait resolved:numbers.txt
expect resolved.state:numbers.txt No conflicts remaining
gone resolved.undo:numbers.txt
gone conflict.head:numbers.txt
wait dialog.submit
snapshot $out/14o-resolved-by-hand
click dialog.submit
gone dialog.title
gone changes.banner
run test ! -e $tmp/repo/.git/rebase-merge
quit
SCRIPT
session
test "$(git branch --show-current)" = "spelled"
test "$(git log -1 --format=%s)" = "Spell three"
test "$(git rev-parse HEAD~1)" = "$(git rev-parse main)"
test "$(git show HEAD:numbers.txt | sed -n 3p)" = "three"
test "$(git status --porcelain)" = "?? new.txt"
}

# ---- dialogs, menus, the toolbar and activity ----
part_dialogs() {
begin dialogs
numbers_repo
open_repo
# A branch whose changes of two lines conflict with main's, for a merge that stops.
git checkout -q -b other
sed -i '' 's/^1$/one/; s/^300$/three hundred/' numbers.txt
git commit -qam "One"
git checkout -q main
sed -i '' 's/^1$/uno/; s/^300$/trescientos/' numbers.txt
git commit -qam "Uno"
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
# The menu bar's shortcuts: the history, the changes, the settings and the about dialog.
key cmd+2
wait history.commits
key cmd+1
wait changes.files
key cmd+,
keytitle Integrations
expect field:editor Default
snapshot $out/9-settings
key cmd+w
gone field:editor
send app.about.open
expect about.name GitDesk
expect about.version Version $version
snapshot $out/9-about
key cmd+w
gone about.name
# The sidebar and the changes follow the repository: a branch git switches to is marked and
# named in them, and so is the one it switches back to.
run git -C $tmp/repo checkout -q -b aside
wait sidebar.refs/heads/aside.current
expect changes.branchLabel Branch: aside
snapshot $out/9-sidebar
run git -C $tmp/repo checkout -q main && git -C $tmp/repo branch -q -D aside
wait sidebar.refs/heads/main.current
gone sidebar.refs/heads/aside
expect changes.branchLabel Branch: main
# Without a remote, the remote's button asks for one, and has no menu.
help sidebar.history Show the history
help toolbar.remote Add the URL of a remote
gone toolbar.remoteMenu
click toolbar.remote
expect dialog.title Repository Settings
wait field:remoteUrl
click dialog.cancel
gone dialog.title
# A merge that stops on a conflict, its dialog, the banner, and giving it up, which asks first.
send branch.merge.open
expect dialog.title Merge into main
click branch:other
expect dialog.status There will be 1 conflicted file when merging other into main
snapshot $out/10-merge
click dialog.submit
expect dialog.title Resolve conflicts before Merge
wait conflict:numbers.txt
expect conflict.sides:numbers.txt Modified on main and on other
is conflict.marked:numbers.txt 2 conflicts
# The count is at the trailing end of the name's line, however the row's buttons lay it out.
trailing conflict.marked:numbers.txt conflict.heading:numbers.txt
expect conflict.head:numbers.txt Use the modified file from main
expect conflict.incoming:numbers.txt Use the modified file from other
expect conflicts.elsewhere Resolve the files with your tool of choice
# Continuing is withheld while the file is conflicted, and its button's help says why.
help dialog.submit Resolve 1 conflicted file first
wait conflict.openDefault:numbers.txt
wait conflict.reveal:numbers.txt
snapshot $out/11-conflicts
# The markers of the first conflict edited out, then all of them: the row counts what is left, as
# GitHub Desktop does. The first conflict is lines 1 to 5: its markers, main's line and other's.
run sed -i '' -e '1d;3,5d' $tmp/repo/numbers.txt
activate
is conflict.marked:numbers.txt 1 conflict
trailing conflict.marked:numbers.txt conflict.heading:numbers.txt
snapshot $out/11c-conflicts-one-left
# With none left the file is resolved, as GitHub Desktop has it: a resolved row with no undo, and
# continuing is offered.
run sed -i '' -e '/^<<<<<<< /d' -e '/^=======$/,/^>>>>>>> /d' $tmp/repo/numbers.txt
activate
wait resolved:numbers.txt
expect resolved.state:numbers.txt No conflicts remaining
gone resolved.undo:numbers.txt
gone conflict.head:numbers.txt
expect dialog.message All conflicted files have been resolved
gone conflicts.elsewhere
wait dialog.submit
snapshot $out/11d-conflicts-none-left
# The markers written back, as git checks the file out with them: it is conflicted again.
run git -C $tmp/repo checkout -q -m -- numbers.txt
activate
wait conflict.head:numbers.txt
is conflict.marked:numbers.txt 2 conflicts
gone resolved:numbers.txt
disabled dialog.submit
# A side taken: the file is a row of its own under the conflicted ones, whose undo makes it
# conflicted again.
click conflict.head:numbers.txt
wait resolved:numbers.txt
expect resolved.state:numbers.txt Resolved
expect resolved.undo:numbers.txt Undo
gone conflict.head:numbers.txt
expect dialog.message All conflicted files have been resolved
gone conflicts.elsewhere
snapshot $out/11b-resolved
click resolved.undo:numbers.txt
wait conflict.head:numbers.txt
expect conflict.sides:numbers.txt Modified on main and on other
is conflict.marked:numbers.txt 2 conflicts
trailing conflict.marked:numbers.txt conflict.heading:numbers.txt
gone resolved:numbers.txt
click dialog.cancel
expect changes.banner Resolve 1 conflicted file to continue the merge
snapshot $out/12-banner
click banner.conflicts
wait conflicts.abort
click conflicts.abort
expect dialog.title Abort Merge
click dialog.submit
gone changes.banner
gone dialog.title
# A branch that deleted the file main changed: its row says so, and words that side by it.
run git -C $tmp/repo checkout -q -b gone main~1 && git -C $tmp/repo rm -q numbers.txt
run git -C $tmp/repo -c user.name=Test -c user.email=t@example.com commit -qm "Delete numbers"
run git -C $tmp/repo checkout -q main
wait sidebar.refs/heads/main.current
send branch.merge.open
expect dialog.title Merge into main
click branch:gone
click dialog.submit
expect dialog.title Resolve conflicts before Merge
expect conflict.sides:numbers.txt Modified on main, deleted on gone
expect conflict.head:numbers.txt Use the modified file from main
expect conflict.incoming:numbers.txt Delete the file, as gone did
# A side deleted the file: it has no markers to count.
gone conflict.marked:numbers.txt
snapshot $out/11a-conflict-deleted
# The side that deleted the file taken, and undone: the conflict is made again.
click conflict.incoming:numbers.txt
wait resolved.undo:numbers.txt
click resolved.undo:numbers.txt
wait conflict.incoming:numbers.txt
expect conflict.sides:numbers.txt Modified on main, deleted on gone
click conflicts.abort
expect dialog.title Abort Merge
click dialog.submit
gone changes.banner
gone dialog.title
run git -C $tmp/repo branch -q -D gone
# A branch main has every commit of: the merge and the rebase dialogs say main is up to date with
# it, and their primary buttons are off; a branch that brings commits turns them on again.
run git -C $tmp/repo branch -q older main~1
wait sidebar.refs/heads/older
send branch.merge.open
expect dialog.title Merge into main
click branch:older
expect dialog.status main is already up to date with older
disabled dialog.submit
snapshot $out/10a-merge-up-to-date
click branch:other
wait dialog.submit
click dialog.cancel
gone dialog.title
send branch.rebase.open
expect dialog.title Rebase main
click branch:older
expect dialog.status main is already up to date with older
disabled dialog.submit
snapshot $out/10b-rebase-up-to-date
click branch:other
wait dialog.submit
click dialog.cancel
gone dialog.title
run git -C $tmp/repo branch -q -D older
# A commit and its undo, which asks first.
rows changes.files 1
type commit.summary Add new
click commit.submit
rows changes.files 0
wait commit.undo
click commit.undo
expect dialog.title Undo Commit
snapshot $out/13-undo
click dialog.cancel
gone dialog.title
click commit.undo
expect dialog.title Undo Commit
click dialog.submit
rows changes.files 1
expect commit.summary Add new
# The menu of a file: discarding asks first.
rightclick file:new.txt
pick menu.discard
expect dialog.title Discard Changes
snapshot $out/14-discard
# No button of a destructive confirmation is the default: Return discards nothing.
key return
expect dialog.title Discard Changes
click dialog.cancel
gone dialog.title
# Without a remote, the default branch has its mark, and no branch is marked as not published.
sidebarwidth 280
expect sidebar.refs/heads/main.default Default
gone sidebar.refs/heads/main.notPublished
sidebarwidth 200
# The Branch menu merges into the current branch, and makes a new branch by ⇧⌘N; the changes come
# along.
menubartitle menubar.branch.merge.open Merge into Current Branch
menubartitle menubar.branch.new.open New Branch
key cmd+shift+n
expect dialog.title Create a Branch
type field:name feature
snapshot $out/16-branch
click dialog.submit
expect dialog.title Switch Branch
label dialog.choices What would you like to do with them?
snapshot $out/17-switch
click choice:1
click dialog.submit
wait sidebar.refs/heads/feature.current
expect changes.branchLabel Branch: feature
# Deleting the branch asks first.
send branch.delete.open
expect dialog.title Delete Branch
snapshot $out/18-delete
click dialog.cancel
gone dialog.title
# A remote that takes its time: publishing the branch runs beside the user, and is cancelled. It
# takes longer than the checks and the picture before the cancel, the latter two seconds while the
# spinner turns.
run git -C $tmp/repo config protocol.ext.allow always && git -C $tmp/repo remote add origin 'ext::sleep 60'
activate
click toolbar.remote
wait activity.cancel
expect activity.doing Publishing
# The remote's button says which call runs, and its help to hang on.
expect toolbar.remote Publishing branch
help toolbar.remote Hang on
snapshot $out/19-activity
click activity.cancel
gone activity
quit
SCRIPT
session
test "$(git branch --show-current)" = "feature"
test "$(git status --porcelain --untracked-files=no)" = "A  new.txt"
}

# ---- sheets and the settings freed once closed ----
part_sheets_freed() {
begin sheets-freed
numbers_repo
open_repo
# Add Local Repository… and Clone Repository…, each with a field of a folder and its Choose…,
# opened and cancelled, and the settings opened and closed; then `heap` of the app, the parent of
# the command run, which counts no window of a sheet or of the settings: nothing holds one once
# it closed.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
key cmd+o
wait field:path.choose
click dialog.cancel
gone field:path.choose
menubar menubar.repository.clone.open
wait field:path.choose
click dialog.cancel
gone field:path.choose
key cmd+,
keytitle Integrations
key cmd+w
idle
run heap \$PPID > $tmp/heap.txt 2>&1; true
quit
SCRIPT
session
# The report is one: it counts the objects of the app's classes, and of a sheet's window and the
# settings' window none. A line ends in the class, its kind and its binary, the class unqualified
# (`SheetWindow`) or, for a private one and the subclass KVO makes of it, mangled
# (`NSKVONotifying__TtC7GitDeskP33_…11PanelWindow`).
grep -q "Swift   GitDesk" "$tmp/heap.txt" || { echo "smoke: sheets-freed: heap read no report" >&2; return 1; }
for class in SheetWindow PanelWindow; do
    if grep -E "(^|[^[:alpha:]])$class[[:space:]]+Swift[[:space:]]+GitDesk\$" "$tmp/heap.txt" >&2; then
        echo "smoke: sheets-freed: a $class is left once closed, as $tmp/heap.txt says" >&2
        return 1
    fi
done
}

# ---- the marks of conflicted and resolved files in the list of changes ----
part_conflict_marks() {
begin conflict-marks
numbers_repo
open_repo
# A merge stopped on two conflicted files, letters.txt and numbers.txt, waits as the app starts.
seq 1 20 > letters.txt
git add letters.txt
git commit -qm "Add letters"
git checkout -q -b other
sed -i '' 's/^1$/one/' numbers.txt letters.txt
git commit -qam "One"
git checkout -q main
sed -i '' 's/^1$/uno/' numbers.txt letters.txt
git commit -qam "Uno"
git merge -q other > /dev/null 2>&1 || true
test -f .git/MERGE_HEAD
cat > "$tmp/script" <<SCRIPT
rows changes.files 3
expect changes.banner Resolve 2 conflicted files to continue the merge
# A conflicted file is marked so, as GitHub Desktop marks it, in words beside its symbol.
label file.kind:letters.txt Conflicted
help file.kind:letters.txt Conflicted
label file.kind:numbers.txt Conflicted
label file.kind:new.txt New
# The side of other taken for letters.txt: it is resolved, and numbers.txt conflicted still.
click banner.conflicts
expect dialog.title Resolve conflicts before Merge
click conflict.incoming:letters.txt
wait resolved:letters.txt
click dialog.cancel
gone dialog.title
label file.kind:letters.txt Resolved
help file.kind:letters.txt Resolved
label file.kind:numbers.txt Conflicted
snapshot $out/11e-conflicted-and-resolved
# The markers of numbers.txt edited out: it is resolved by hand, and marked so too.
run sed -i '' -e '/^<<<<<<< /d' -e '/^=======$/,/^>>>>>>> /d' $tmp/repo/numbers.txt
activate
label file.kind:numbers.txt Resolved
label file.kind:letters.txt Resolved
expect changes.banner All conflicts are resolved: continue the merge
quit
SCRIPT
session
git merge --abort
test "$(git status --porcelain)" = "?? new.txt"
}

# ---- the remote, the menus Repository and Branch, a commit and the stash ----
part_remote() {
begin remote
numbers_repo
open_repo
# The branch feature, which adds new.txt, is published to a remote on the disk, and main moves
# on, for a rebase that rewrites what was pushed.
git checkout -q -b feature
git add new.txt
git commit -qm "Add new"
bare_origin main feature
git checkout -q main
echo moved > moved.txt
git add moved.txt
git commit -qm "Main moves"
git checkout -q feature
main="$(git rev-parse main)"
cat > "$tmp/script" <<SCRIPT
rows changes.files 0
# The remote's button, its menu, and the label of the last fetch: the repository has none yet.
expect toolbar.remote Fetch
expect toolbar.remote.fetched Never fetched
help toolbar.remote Fetch the latest changes from origin
help toolbar.remoteMenu More actions of the remote
snapshot $out/20-remote
click toolbar.remoteMenu
menu 1
pick menu.fetch
expect toolbar.remote.fetched Last fetched just now
# A branch's own menu, from its row; the default branch, published, has its mark and no other.
sidebarwidth 280
expect sidebar.refs/heads/main.default Default
gone sidebar.refs/heads/main.notPublished
sidebarwidth 200
# Check Out and Check Out in New Worktree…, Rename…, Copy Branch Name, Pin, Parent Branch, Push
# Branch main… and Export as ZIP…: no Delete… for the default branch.
rightclick sidebar.refs/heads/main
menu 9
item menu.checkOut Check Out
item menu.renameBranch Rename
item menu.pushBranch Push Branch main…
closemenu
# Branch › Rebase Current Branch, by its shortcut: the upstream holds "Add new", which the rebase
# writes again, so it asks first, with the box that turns Settings › Prompts › Force pushing off.
key cmd+shift+e
expect dialog.title Rebase feature
click branch:main
wait dialog.submit
snapshot $out/21-rebase
click dialog.submit
$(force_push_warning Rebase "$out/22-force-push")
# The branch and its remote diverged: the badge counts both, and the menu offers a force push.
wait toolbar.remote.badge
snapshot $out/23-diverged
click toolbar.remoteMenu
menu 2
closemenu
# The history: a commit selected, with its details, its files and the diff of one.
select sidebar.history
expect history.title feature
wait history.count
click commit:$main
expect history.summary Main moves
expect history.sha $(printf %.7s "$main")
expect history.author Ada Lovelace
expect history.email ada@example.com
expect history.initials AL
expect initials:$main AL
rows history.files 1
is history.filesLabel 1 changed file
click commitFile:moved.txt
rows diff.lines 2
expect diff.name:moved.txt moved.txt
snapshot $out/24-commit
# A committed file's menu: copying its path, opening it and showing its history.
rightclick commitFile:moved.txt
menu 7
item menu.copyRelativePath
item menu.openInEditor
item menu.fileHistory Show File History
closemenu
# The menu of the gutter of the commit's diff copies the commit's sha (onto the user's clipboard).
run printf nothing | pbcopy
rightgutter diff.lines 1
menu 1
item menu.copySha Copy SHA
pick menu.copySha
holds test "\$(pbpaste)" = $main
# A commit's menu: a tag of the commit, which its menu then deletes.
rightclick commit:$main
pick menu.createTag
expect dialog.title Create a Tag
type field:name v1
click dialog.submit
gone dialog.title
wait tag:v1
# The tag waits for the next push: the remote's badge counts it with the commits ahead, beside
# the one behind (docs/adr/0253-a-tag-made-in-gitdesk-waits-for-the-next-push.md).
is toolbar.remote.badge 3↑ 1↓
snapshot $out/24a-tag-waits
rightclick commit:$main
item menu.deleteTag
closemenu
# The menu of the gutter of the commit's diff copies its tag too.
click commitFile:moved.txt
rows diff.lines 2
run printf nothing | pbcopy
rightgutter diff.lines 1
menu 2
item menu.copyTag Copy Tag
pick menu.copyTag
holds test "\$(pbpaste)" = v1
# Branch › Stash All Changes, View › Stashed Changes by its shortcut and the sidebar's row, which
# shows while there is a stash, and restoring them; the badge of Changes counts the changed files,
# and that of Stashed Changes the stashes.
run echo more >> $tmp/repo/moved.txt
activate
menubar menubar.area.select.changes
rows changes.files 1
is sidebar.changes.badge 1
gone sidebar.stash
menubar menubar.changes.stashAll
rows changes.files 0
gone sidebar.changes.badge
wait sidebar.stash
is sidebar.stash.badge 1
help sidebar.stash Show the stashes of the repository
key cmd+4
expect stash.title Stashed Changes
select sidebar.changes
rows changes.files 0
select sidebar.stash
expect stash.title Stashed Changes
rows stash.entries 1
expect stash.message Stashed Changes
expect stash.branch feature
expect stash.ofBranch This branch
rows stash.files 1
click stashFile:moved.txt
rows diff.lines 3
snapshot $out/25-stash
# Stashing again, where the branch has a stash, asks to overwrite it; the new stash takes its place
# (docs/adr/0247-a-stash-is-of-the-branch-it-was-made-on-as-github-desktop-marks-it.md).
select sidebar.changes
run echo again >> $tmp/repo/moved.txt
activate
rows changes.files 1
menubar menubar.changes.stashAll
expect dialog.title Overwrite Stash?
expect dialog.submit Overwrite
snapshot $out/25b-overwrite-stash
click dialog.submit
gone dialog.title
rows changes.files 0
# A switch over a change says under "Leave my changes…" that the branch's stash is overwritten, and
# not under the other choice; cancelled, nothing changes.
run echo note > $tmp/repo/note.txt
activate
rows changes.files 1
doubleclick sidebar.refs/heads/main
expect dialog.title Switch Branch
expect dialog.warning Your current stash will be overwritten by creating a new stash
snapshot $out/25c-switch-over-stash
click choice:1
gone dialog.warning
click choice:0
wait dialog.warning
click dialog.cancel
gone dialog.title
run rm $tmp/repo/note.txt
activate
select sidebar.changes
rows changes.files 0
select sidebar.stash
rows stash.files 1
click stash.restore
rows changes.files 1
gone sidebar.stash
# A file in a folder: the folder and the name apart.
run mkdir $tmp/repo/docs && echo notes > $tmp/repo/docs/notes.txt
activate
rows changes.files 2
expect file.folder:docs/notes.txt docs/
expect file:docs/notes.txt notes.txt
click file:docs/notes.txt
expect diff.name.folder:docs/notes.txt docs/
snapshot $out/26-folder
quit
SCRIPT
session
git merge-base --is-ancestor main feature
test "$(git tag -l)" = "v1"
test -z "$(git stash list)"
test "$(git status --porcelain)" = "$(printf ' M moved.txt\n?? docs/')"
}

# ---- a file stashed alone, and a file of the stash restored ----
part_stash_files() {
begin stash-files
numbers_repo
echo more >> numbers.txt
open_repo
# A changed file's menu stashes the untracked new.txt alone, numbers.txt left; Branch › Stash File
# then stashes numbers.txt, selected, in place of the branch's stash once asked. The stash's file's
# menu and Branch › Restore File bring numbers.txt back and keep the stash, and again git refuses
# it, the file changed there, in an error dialog with git's words (docs/decisions.md).
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
rightclick file:new.txt
item menu.stashFile Stash File
snapshot $out/25d-stash-file-menu
pick menu.stashFile
rows changes.files 1
wait sidebar.stash
holds test "\$(git -C $tmp/repo stash show --include-untracked --name-only)" = new.txt
click file:numbers.txt
menubar menubar.changes.file.stash
expect dialog.title Overwrite Stash?
click dialog.submit
gone dialog.title
rows changes.files 0
select sidebar.stash
expect stash.title Stashed Changes
rows stash.files 1
rightclick stashFile:numbers.txt
item menu.restoreFile Restore File
snapshot $out/25e-restore-file-menu
pick menu.restoreFile
wait sidebar.changes.badge
is sidebar.changes.badge 1
expect stash.title Stashed Changes
snapshot $out/25f-file-restored
click stashFile:numbers.txt
menubar menubar.stashFile.restore
expect dialog.title Couldn't Restore the File
expect error.cause patch does not apply
snapshot $out/25g-restore-refused
click dialog.submit
gone dialog.title
expect stash.title Stashed Changes
quit
SCRIPT
session
test "$(git stash list | wc -l | tr -d ' ')" = 1
test "$(git stash show --include-untracked --name-only)" = numbers.txt
test "$(git status --porcelain)" = " M numbers.txt"
# Branch › Stash Checked Files is dimmed while every box is checked. With numbers.txt unchecked, a
# changed file's menu has it beside Stash File, and it stashes a.txt and b.txt, which git doesn't
# track, in place of the branch's stash once asked, numbers.txt left.
echo a > a.txt
echo b > b.txt
cat > "$tmp/script" <<SCRIPT
rows changes.files 3
menubardisabled menubar.changes.stashChecked
click include:numbers.txt
state include:numbers.txt off
rightclick file:a.txt
item menu.stashChecked Stash Checked Files
snapshot $out/25h-stash-checked-menu
pick menu.stashChecked
expect dialog.title Overwrite Stash?
click dialog.submit
gone dialog.title
rows changes.files 1
holds test "\$(git -C $tmp/repo stash show --include-untracked --name-only | tr '\n' ' ')" = "a.txt b.txt "
snapshot $out/25i-checked-stashed
quit
SCRIPT
session
test "$(git stash list | wc -l | tr -d ' ')" = 1
test "$(git status --porcelain)" = " M numbers.txt"
# A stash made in a terminal, with a message, is listed above the branch's own, which is marked
# "This branch" and selected as the area opens; the sidebar counts both. Selected, the terminal's
# shows its message, branch and date over its files and the diff of one, and Restore brings its
# change back and drops it, whichever stash GitDesk made; Discard then drops the branch's, asked
# first (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
own=$(git rev-parse refs/stash)
git stash push -q -m "Draft the menu for the summer party"
typed=$(git rev-parse refs/stash)
test -z "$(git status --porcelain)"
cat > "$tmp/script" <<SCRIPT
rows changes.files 0
wait sidebar.stash
is sidebar.stash.badge 2
select sidebar.stash
expect stash.title Stashed Changes
rows stash.entries 2
expect stash:$typed Draft the menu for the summer party
expect stashBranch:$typed main
gone stashMark:$typed
expect stash:$own Stashed Changes
expect stashMark:$own This branch
rowselected stash:$own
expect stash.message Stashed Changes
expect stash.ofBranch This branch
rows stash.files 2
$(light_and_dark $out/25j-stashes-light $out/25k-stashes-dark)
click stash:$typed
rowselected stash:$typed
expect stash.message Draft the menu for the summer party
expect stash.branch main
gone stash.ofBranch
rows stash.files 1
expect stash.filesLabel 1 changed file
click stashFile:numbers.txt
wait diff.lines
$(light_and_dark $out/25l-stash-detail-light $out/25m-stash-detail-dark)
click stash.restore
rows changes.files 1
is sidebar.changes.badge 1
is sidebar.stash.badge 1
select sidebar.stash
rows stash.entries 1
rowselected stash:$own
click stash.discard
expect dialog.title Discard Stash
click dialog.submit
gone dialog.title
gone sidebar.stash
quit
SCRIPT
session
test -z "$(git stash list)"
test "$(git status --porcelain)" = " M numbers.txt"
}

# ---- Git LFS ----
part_lfs() {
begin lfs
numbers_repo
printf 'one\0two\n' > cover.psd
open_repo
# A changed file's menu tracks every *.psd with Git LFS, in a home whose git's config has none of
# its filters; Branch names the item for the file selected as its menu does, Untrack once
# .gitattributes tracks it, and the menu untracks it again (docs/decisions.md).
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
rightclick file:cover.psd
item menu.lfs Track with Git LFS
item menu.lfsExtension Track All *.psd Files with Git LFS
snapshot $out/44a-lfs-menu
pick menu.lfsExtension
rows changes.files 3
holds test "\$(cat $tmp/repo/.gitattributes)" = "*.psd filter=lfs diff=lfs merge=lfs -text"
click file:cover.psd
menubartitle menubar.changes.file.lfsExtension Untrack All *.psd Files from Git LFS
menubarmenu Branch
item menubar.changes.file.lfs Track with Git LFS
snapshot $out/44b-lfs-menubar
closemenu
rightclick file:cover.psd
item menu.lfsExtension Untrack All *.psd Files from Git LFS
pick menu.lfsExtension
holds test -z "\$(cat $tmp/repo/.gitattributes)"
quit
SCRIPT
session
# The repository got Git LFS's hooks; its filters are handed to git, and written into no config.
test -f .git/hooks/pre-push
test -z "$(git config --get filter.lfs.process)"
# Opened with the system's search path alone, as from the Finder, GitDesk runs the Git LFS it
# carries (docs/adr/0301-git-lfs-is-shipped-with-the-app.md): the menu tracks the file, and its
# commit stores it with Git LFS.
cat > "$tmp/script" <<SCRIPT
rightclick file:cover.psd
pick menu.lfs
rows changes.files 3
holds test "\$(cat $tmp/repo/.gitattributes)" = "cover.psd filter=lfs diff=lfs merge=lfs -text"
type commit.summary Add the cover
click commit.submit
expect commit.last Committed: Add the cover
snapshot $out/44c-lfs-committed
quit
SCRIPT
PATH=/usr/bin:/bin:/usr/sbin:/sbin session
test "$(git cat-file -p HEAD:cover.psd | head -n 1)" = "version https://git-lfs.github.com/spec/v1"
# Changed, its diff says it is stored with Git LFS, with the old size and the new one, in place of
# the lines of its pointer.
printf 'one\0two\0three\n' > cover.psd
cat > "$tmp/script" <<SCRIPT
click file:cover.psd
expect diff.placeholder This file is stored with Git LFS
expect diff.placeholder Size: 8 B → 14 B
snapshot $out/44d-lfs-diff
quit
SCRIPT
PATH=/usr/bin:/bin:/usr/sbin:/sbin session
}

# ---- files too large for a commit ----
part_large_files() {
begin large-files
numbers_repo
# Two files over 100 MiB, 101 MiB of nothing each, written sparse, which Git LFS doesn't store.
mkdir media
dd if=/dev/zero of=footage.mov bs=1 count=0 seek=$((101 * 1024 * 1024)) 2> /dev/null
dd if=/dev/zero of=media/raw.mov bs=1 count=0 seek=$((101 * 1024 * 1024)) 2> /dev/null
open_repo
# A commit that takes both asks first, and lists them under its message; Cancel leaves the form as
# it was. With one of them left out, it asks of the other alone, and Commit Anyway commits it, as
# GitHub Desktop's question on oversized files does (docs/decisions.md).
cat > "$tmp/script" <<SCRIPT
rows changes.files 3
type commit.summary Add the footage
click commit.submit
expect dialog.title Files Too Large
expect dialog.message These 2 files are over 100 MiB, and Git LFS doesn't store them.
expect dialog.file:footage.mov footage.mov
expect dialog.file:media/raw.mov media/raw.mov
is dialog.submit Commit Anyway
$(light_and_dark $out/large-files-1-light $out/large-files-1-dark)
click dialog.cancel
gone dialog.title
is commit.summary Add the footage
state include:footage.mov on
click include:media/raw.mov
state include:media/raw.mov off
click commit.submit
expect dialog.message This file is over 100 MiB, and Git LFS doesn't store it.
expect dialog.file:footage.mov footage.mov
gone dialog.file:media/raw.mov
snapshot $out/large-files-2-one
click dialog.submit
gone dialog.title
expect commit.last Committed: Add the footage
quit
SCRIPT
session
test "$(git log -1 --format=%s)" = "Add the footage"
test "$(git cat-file -s HEAD:footage.mov)" = $((101 * 1024 * 1024))
test "$(git status --porcelain)" = "?? media/"
}

# ---- a folder that holds a changed file ignored ----
part_ignore_folder() {
begin ignore-folder
numbers_repo
mkdir -p docs/api
echo notes > docs/api/notes.txt
echo more > docs/api/more.txt
echo guide > docs/guide.txt
open_repo
# A changed file's menu has the submenu Ignore Folder, the folders that hold the file, the deepest
# first, each named by the line it adds to .gitignore, as GitHub Desktop's has it
# (docs/decisions.md); a file at the top of the working tree has none. Branch has it for the file
# selected.
cat > "$tmp/script" <<SCRIPT
rows changes.files 4
rightclick file:docs/api/notes.txt
item menu.ignoreFolder Ignore Folder (Add to .gitignore)
item menu.ignoreFolder:docs/api /docs/api
item menu.ignoreFolder:docs /docs
snapshot $out/45a-ignore-folder-menu
pick menu.ignoreFolder:docs/api
rows changes.files 3
gone file:docs/api/notes.txt
gone file:docs/api/more.txt
holds test "\$(cat $tmp/repo/.gitignore)" = /docs/api
rightclick file:new.txt
item menu.ignore Ignore File
noitem menu.ignoreFolder
closemenu
click file:docs/guide.txt
menubarmenu Branch
item menubar.changes.file.ignoreFolder Ignore Folder (Add to .gitignore)
snapshot $out/45b-ignore-folder-menubar
closemenu
menubartitle menubar.changes.file.ignoreFolder.docs /docs
menubar menubar.changes.file.ignoreFolder.docs
rows changes.files 2
gone file:docs/guide.txt
holds grep -qx /docs $tmp/repo/.gitignore
quit
SCRIPT
session
grep -qx /docs/api .gitignore
}

# ---- the diff and merge tools ----
part_diff_tools() {
begin diff-tools
numbers_repo
echo more >> numbers.txt
# c.txt conflicted by a merge of other, which changed it as main did.
echo base > c.txt
git add c.txt
git commit -qm "Add c"
git checkout -qb other
echo other > c.txt
git commit -qam "Other c"
git checkout -q main
echo main > c.txt
git commit -qam "Main c"
git merge -q other > /dev/null 2>&1 || true
test "$(git diff --name-only --diff-filter=U)" = c.txt
# A Visual Studio Code of the part's own, first on the search path, which notes what git hands it.
# As a merge tool it waits for the script to close it, and saves the file merged.
mkdir "$tmp/bin"
cat > "$tmp/bin/code" <<CODE
#!/bin/sh
echo "\$*" >> "$tmp/code.log"
if [ "\$2" = --merge ]; then
    touch "$tmp/merging"
    while [ ! -f "$tmp/close" ]; do sleep 0.1; done
    echo merged > "\$6"
fi
CODE
chmod +x "$tmp/bin/code"
export PATH="$tmp/bin:$PATH"
open_repo
# The settings' Integrations list the tools installed after None, and name the tool chosen. A
# changed file's menu and File › Open File in Diff Tool hand git the change, which starts the tool
# beside the app; the conflicts dialog's Open in Merge Tool… waits while the tool is open, and git
# adds the file it saved (docs/decisions.md).
cat > "$tmp/script" <<SCRIPT
rows changes.files 3
appearance light
key cmd+,
keytitle Integrations
expect field:diffTool None
expect field:mergeTool None
option field:diffTool Visual Studio Code
option field:mergeTool Visual Studio Code
choose field:diffTool Visual Studio Code
choose field:mergeTool Visual Studio Code
holds grep -q '"vscode"' $tmp/state/state.json
snapshot $out/26a-settings-tools
key cmd+w
wait changes.filesLabel
rightclick file:numbers.txt
item menu.openInDiffTool Open in Diff Tool
snapshot $out/26b-diff-tool-menu
pick menu.openInDiffTool
holds grep -qs -- '--wait --diff .*numbers.txt' $tmp/code.log
click file:new.txt
menubartitle menubar.file.openInDiffTool Open File in Diff Tool
menubar menubar.file.openInDiffTool
holds grep -qs -- '--wait --diff /dev/null new.txt' $tmp/code.log
click banner.conflicts
expect dialog.title Resolve conflicts before Merge
expect conflict.mergeTool:c.txt Open in Merge Tool…
snapshot $out/26c-conflicts-merge-tool
click conflict.mergeTool:c.txt
holds test -f $tmp/merging
snapshot $out/26d-waiting-for-merge-tool
run touch $tmp/close
wait resolved:c.txt
expect resolved.state:c.txt Resolved
snapshot $out/26e-merged
quit
SCRIPT
session
test "$(cat c.txt)" = merged
test -z "$(git diff --name-only --diff-filter=U)"
}

# ---- the changes written to a patch, and a patch applied ----
part_patch_files() {
begin patch-files
numbers_repo
# A commit of one line, saved as git format-patch writes it and taken back, for Apply Patch… to make
# again.
echo one >> numbers.txt
git commit -qam "Add one"
git format-patch -q --stdout -1 > "$tmp/commit.patch"
git reset -q --hard HEAD~1
echo more >> numbers.txt
open_repo
# Branch › Create Patch… writes the changes included, new.txt left out, to the file the UI script
# picks in the save panel, named by the repository's folder. Once git takes them back, Branch ›
# Apply Patch… applies the patch of the file the UI script picks in the open panel to the working
# tree; applied again, git refuses it in an error dialog with its words, and a cancel does nothing.
# The commit's patch is applied as the commit (docs/decisions.md).
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
click include:new.txt
state include:new.txt off
menubarmenu Branch
item menubar.changes.createPatch Create Patch…
item menubar.changes.applyPatch Apply Patch…
snapshot $out/25h-patch-branch-menu
closemenu
menubar menubar.changes.createPatch
snapshot $out/25i-create-patch-save-panel
save repo-changes.patch $tmp/changes.patch
holds test -s $tmp/changes.patch
run git -C $tmp/repo checkout -- numbers.txt
rows changes.files 1
menubar menubar.changes.applyPatch
snapshot $out/25j-apply-patch-open-panel
openfile Apply-Patch $tmp/changes.patch
rows changes.files 2
menubar menubar.changes.applyPatch
openfile Apply-Patch $tmp/changes.patch
expect dialog.title Couldn't Apply the Patch
expect error.cause patch does not apply
snapshot $out/25k-apply-patch-refused
click dialog.submit
gone dialog.title
menubar menubar.changes.applyPatch
openfile Apply-Patch cancel
run git -C $tmp/repo checkout -- numbers.txt
rows changes.files 1
menubar menubar.changes.applyPatch
openfile Apply-Patch $tmp/commit.patch
holds test "\$(git -C $tmp/repo log -1 --format=%s)" = "Add one"
quit
SCRIPT
session
if grep -q new.txt "$tmp/changes.patch"; then echo "smoke: $part: the patch holds new.txt" >&2; false; fi
grep -q '^+more$' "$tmp/changes.patch"
test "$(git log -1 --format=%s)" = "Add one"
test "$(git status --porcelain)" = "?? new.txt"
}

# ---- the tools the person adds ----
part_custom_tools() {
begin custom-tools
numbers_repo
echo more >> numbers.txt
# A program of the person's own, in a folder whose name has a space, which notes what its
# command hands it.
mkdir "$tmp/my tools"
cat > "$tmp/my tools/compare" <<COMPARE
#!/bin/sh
echo "\$*" >> "$tmp/compare.log"
COMPARE
chmod +x "$tmp/my tools/compare"
open_repo
# Integrations' Custom Tools… opens the sheet of the tools the person adds: + adds one, whose
# name and commands are typed in its fields; Done closes it, and the pop-ups list the tool after
# those found. The command goes to git as written, which starts it beside the app on a changed
# file (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
appearance light
key cmd+,
keytitle Integrations
expect settings.customTools.open Custom Tools…
snapshot $out/27a-custom-tools-button
click settings.customTools.open
expect dialog.title Custom Tools
expect dialog.submit Done
rows settings.customTools 0
disabled settings.customTool.remove
disabled field:name
click settings.customTool.add
rows settings.customTools 1
expect field:name New Tool
type field:name My Compare
leave field:name
holds grep -Eq '"name": ?"My Compare"' $tmp/state/state.json
type field:diff "$tmp/my tools/compare" --title "mine & yours" "\$LOCAL" "\$REMOTE"
leave field:diff
type field:merge "$tmp/my tools/compare" "\$MERGED"
leave field:merge
click field:trustsExitCode
holds grep -Eq '"trustsExitCode": ?true' $tmp/state/state.json
$(light_and_dark $out/27b-custom-tools-sheet $out/27c-custom-tools-sheet-dark)
click dialog.submit
gone dialog.title
option field:diffTool My Compare
option field:mergeTool My Compare
choose field:diffTool My Compare
expect field:diffTool My Compare
holds grep -Eq '"id": ?"custom-1"' $tmp/state/state.json
popupmenu field:diffTool
snapshot $out/27d-custom-tool-in-popup
closemenu
key cmd+w
wait changes.filesLabel
rightclick file:numbers.txt
pick menu.openInDiffTool
holds grep -qs -- '--title mine & yours .*numbers.txt' $tmp/compare.log
quit
SCRIPT
session
}

# ---- the remote's branches of the sidebar ----
part_remote_branches() {
begin remote-branches
published_repo
open_repo
# The remote's branches under its row: their marks, a branch pushed from another clone and
# fetched, its history, its menu, and its commit dropped on a local branch, which picks it there;
# then checkouts by a double click, of a branch a local one tracks and of one none does, which
# makes one, and by the menu; and a local branch of the remote's name that tracks nothing, which
# git refuses to make again; last, a commit dragged onto the sidebar of a second window, of another
# repository, which refuses it. The changes wait in a stash, as the part starts from no changes. Each
# row of a remote's branch is scrolled to by its name (`reveal`) before it is checked or clicked,
# as the rows above it may put it under the sidebar's edge, where the list makes no view of it.
git stash push -q -u -m smoke-remote-branches
git branch -q pick main
git branch -q lonely main
git clone -q "$tmp/remote.git" "$tmp/other"
echo remote > "$tmp/other/remote-topic.txt"
git -C "$tmp/other" add remote-topic.txt
git -C "$tmp/other" commit -qm "Add topic"
git -C "$tmp/other" push -q origin HEAD:refs/heads/topic/x HEAD~1:refs/heads/lonely
topic="$(git -C "$tmp/other" rev-parse HEAD)"
git init -q "$tmp/second"
echo first > "$tmp/second/first.txt"
git -C "$tmp/second" add first.txt
git -C "$tmp/second" commit -qm "Add first"
git -C "$tmp/second" branch -q side
echo second > "$tmp/second/second.txt"
git -C "$tmp/second" add second.txt
git -C "$tmp/second" commit -qm "Add second"
second="$(git -C "$tmp/second" rev-parse HEAD)"
cat > "$tmp/script" <<SCRIPT
rows changes.files 0
reveal sidebar.remoteBranches
expect sidebar.remoteBranches Remote Branches
reveal sidebar.refs/remotes/origin/
gone sidebar.refs/remotes/origin/main
click sidebar.refs/remotes/origin/
reveal sidebar.refs/remotes/origin/main
rowunselected sidebar.refs/remotes/origin/
sidebarwidth 280
expect sidebar.refs/remotes/origin/main.default Default
expect sidebar.refs/remotes/origin/main.trackedBy Tracked by main
reveal sidebar.refs/remotes/origin/feature
expect sidebar.refs/remotes/origin/feature.trackedBy Tracked by feature
help sidebar.refs/remotes/origin/feature feature
gone sidebar.refs/remotes/origin/topic/
# A fetch brings the branches pushed from the other clone, in a folder of their own.
click toolbar.remoteMenu
pick menu.fetch
reveal sidebar.refs/remotes/origin/topic/
reveal sidebar.refs/remotes/origin/lonely
gone sidebar.refs/remotes/origin/lonely.trackedBy
reveal sidebar.refs/remotes/origin/topic/
click sidebar.refs/remotes/origin/topic/
reveal sidebar.refs/remotes/origin/topic/x
gone sidebar.refs/remotes/origin/topic/x.trackedBy
# Selecting a remote's branch shows its history, and leaves the checkout as it is.
click sidebar.refs/remotes/origin/topic/x
rowselected sidebar.refs/remotes/origin/topic/x
expect history.title origin/topic/x
expect commit:$topic Add topic
reveal sidebar.refs/heads/feature.current
menubartitle menubar.branch.checkoutSelected Check Out origin/topic/x
reveal sidebar.refs/remotes/origin/topic/x
snapshot $out/26a-remote-branches
# Its menu checks it out and copies its name, the remote's before it.
rightclick sidebar.refs/remotes/origin/topic/x
item menu.checkOut Check Out
item menu.copyBranchName Copy Branch Name
menu 3
snapshot $out/26b-remote-branch-menu
$(copies_exactly "pick menu.copyBranchName" origin/topic/x)
# Its commit dropped on a local branch's row is picked onto that branch, which git checks out
# for it; a remote's branch takes no drop.
click commit:$topic
reveal sidebar.refs/remotes/origin/main
nodrop commit:$topic sidebar.refs/remotes/origin/main
reveal sidebar.refs/heads/pick
drop commit:$topic sidebar.refs/heads/pick
reveal sidebar.refs/heads/pick.current
holds test "\$(git -C $tmp/repo log -1 --format=%s pick)" = "Add topic"
click sidebar.refs/heads/pick
expect history.title pick
wait history.count
snapshot $out/26c-dropped-on-branch
# A double click on a branch a local one tracks checks that one out.
reveal sidebar.refs/remotes/origin/feature
doubleclick sidebar.refs/remotes/origin/feature
reveal sidebar.refs/heads/feature.current
# On one no local branch tracks, it makes one of its name that tracks it.
reveal sidebar.refs/remotes/origin/topic/x
doubleclick sidebar.refs/remotes/origin/topic/x
reveal sidebar.refs/heads/topic/x.current
reveal sidebar.refs/remotes/origin/topic/x.trackedBy
expect sidebar.refs/remotes/origin/topic/x.trackedBy Tracked by topic/x
# The menu's Check Out of the default branch checks main out.
reveal sidebar.refs/remotes/origin/main
rightclick sidebar.refs/remotes/origin/main
pick menu.checkOut
reveal sidebar.refs/heads/main.current
# A local branch of the name that tracks nothing: git refuses, in its words, and nothing changes.
reveal sidebar.refs/remotes/origin/lonely
doubleclick sidebar.refs/remotes/origin/lonely
expect dialog.title Couldn't Switch Branch
expect error.cause already exists
expect dialog.submit Close
snapshot $out/26d-remote-branch-refused
click dialog.submit
gone dialog.title
reveal sidebar.refs/heads/main.current
# A commit dragged from this window's history onto a branch of another window's sidebar, of
# another repository, is refused there; that window's own commit is picked onto it.
reveal sidebar.refs/remotes/origin/topic/x
click sidebar.refs/remotes/origin/topic/x
expect commit:$topic Add topic
$(add_in_new_window "$tmp/second")
expect toolbar.repository second
key cmd+2
wait history.commits
expect commit:$second Add second
reveal sidebar.refs/heads/side
nodrop commit:$topic sidebar.refs/heads/side
drop commit:$second sidebar.refs/heads/side
holds test "\$(git -C $tmp/second log -1 --format=%s side)" = "Add second"
quit
SCRIPT
session
test "$(git branch --show-current)" = "main"
test "$(git rev-parse --abbrev-ref topic/x@{upstream})" = "origin/topic/x"
test "$(git log -1 --format=%s pick)" = "Add topic"
test -z "$(git rev-parse --abbrev-ref lonely@{upstream} 2>/dev/null)"
}

# ---- the remotes: added, renamed, their URLs edited and removed ----
part_remotes() {
begin remotes
published_repo
open_repo
# A remote added by the button of the group's header shows with no branch known, as nothing is
# fetched; its menu fetches it, which shows its branch, renames it and edits its URL; Repository ›
# Fetch All Remotes fetches it again, with a branch made there since; origin, which main and
# feature track, is removed after a confirmation that names them, and they are left with no
# upstream.
git init -q --bare "$tmp/fork.git"
git -C "$tmp/repo" push -q "$tmp/fork.git" main:side
cat > "$tmp/script" <<SCRIPT
expect sidebar.remoteBranches Remote Branches
wait sidebar.refs/remotes/origin/
help sidebar.remoteBranches.new Add Remote
click sidebar.remoteBranches.new
expect dialog.title Add Remote
type field:name origin
expect field:name.error A remote named origin already exists
type field:name up stream
expect field:name.hint Will be added as up-stream
type field:url $tmp/fork.git
snapshot $out/27a-add-remote
click dialog.submit
gone dialog.title
wait sidebar.refs/remotes/up-stream/
run test "\$(git -C $tmp/repo remote get-url up-stream)" = "$tmp/fork.git"
rightclick sidebar.refs/remotes/up-stream/
item menu.fetchRemote Fetch up-stream
item menu.renameRemote Rename
item menu.editRemoteUrl Edit URL
item menu.removeRemote Remove
menu 6
snapshot $out/27b-remote-menu
pick menu.fetchRemote
wait toolbar.remote
click sidebar.refs/remotes/up-stream/
wait sidebar.refs/remotes/up-stream/side
snapshot $out/27e-remote-fetched
rightclick sidebar.refs/remotes/up-stream/
pick menu.renameRemote
expect dialog.title Rename Remote
is field:name up-stream
type field:name fork
click dialog.submit
gone dialog.title
wait sidebar.refs/remotes/fork/
gone sidebar.refs/remotes/up-stream/
menubartitle menubar.remote.fetchAll Fetch All Remotes
menubarkey menubar.remote.fetchAll none
run git -C $tmp/fork.git branch late side
menubar menubar.remote.fetchAll
wait toolbar.remote
click sidebar.refs/remotes/fork/
wait sidebar.refs/remotes/fork/late
wait sidebar.refs/remotes/fork/side
rightclick sidebar.refs/remotes/fork/
pick menu.editRemoteUrl
expect dialog.title Edit Remote URL
is field:url $tmp/fork.git
type field:url $tmp/remote.git
snapshot $out/27c-edit-remote-url
click dialog.submit
gone dialog.title
holds test "\$(git -C $tmp/repo remote get-url fork)" = "$tmp/remote.git"
rightclick sidebar.refs/remotes/origin/
pick menu.removeRemote
expect dialog.title Remove Remote
expect dialog.message The branches feature and main, which track it, are left with no upstream.
snapshot $out/27d-remove-remote
click dialog.submit
gone dialog.title
gone sidebar.refs/remotes/origin/
wait sidebar.refs/remotes/fork/
quit
SCRIPT
session
test "$(git remote)" = "fork"
test -z "$(git rev-parse --abbrev-ref main@{upstream} 2>/dev/null)"
test -z "$(git rev-parse --abbrev-ref feature@{upstream} 2>/dev/null)"
}

# ---- Repository › Remotes: a remote renamed, its URL edited and removed from the menu bar ----
part_remotes_menu() {
begin remotes-menu
published_repo
git init -q --bare "$tmp/fork.git"
git remote add up-stream "$tmp/fork.git"
open_repo
# Remotes, after Add Remote…, has an item for each remote, whose submenu renames it, edits its URL
# and removes it; with no remote left, it is dimmed.
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/remotes/up-stream/
menubarmenu Repository
item menubar.remote.add.open Add Remote
item menubar.repository.remotes Remotes
closemenu
menubarmenu Remotes
item menubar.remotes.origin origin
item menubar.remotes.up-stream up-stream
menu 2
snapshot $out/remotes-menu-1-remotes
closemenu
menubarmenu up-stream
item menubar.remote.rename.open.up-stream Rename
item menubar.remote.editUrl.open.up-stream Edit URL
item menubar.remote.remove.open.up-stream Remove
menu 4
snapshot $out/remotes-menu-2-remote
closemenu
menubar menubar.remote.rename.open.up-stream
expect dialog.title Rename Remote
is field:name up-stream
type field:name fork
click dialog.submit
gone dialog.title
wait sidebar.refs/remotes/fork/
gone sidebar.refs/remotes/up-stream/
menubar menubar.remote.editUrl.open.fork
expect dialog.title Edit Remote URL
is field:url $tmp/fork.git
type field:url $tmp/remote.git
click dialog.submit
gone dialog.title
holds test "\$(git -C $tmp/repo remote get-url fork)" = "$tmp/remote.git"
menubar menubar.remote.remove.open.fork
expect dialog.title Remove Remote
click dialog.submit
gone dialog.title
gone sidebar.refs/remotes/fork/
menubar menubar.remote.remove.open.origin
expect dialog.title Remove Remote
click dialog.submit
gone dialog.title
gone sidebar.refs/remotes/origin/
menubardisabled menubar.repository.remotes
quit
SCRIPT
session
test -z "$(git remote)"
}

# ---- Push Branch: a branch pushed to a remote and a branch on it picked in its sheet ----
part_push_to() {
begin push-to
published_repo
git init -q --bare "$tmp/fork.git"
git remote add fork "$tmp/fork.git"
git branch topic main
open_repo
# Branch › Push Branch names feature, checked out, and proposes origin, its upstream's remote, and
# feature. topic's menu opens the sheet for topic, which has no upstream: origin and its own name
# are proposed, and the explanation says it tracks the branch it is pushed to. It is pushed to the
# second remote, fork, under another name, whose hint says the name git takes; the sheet opens
# again with its upstream there. Moved back, a push is rejected, the dialog naming topic, and
# Force push pushes it.
cat > "$tmp/script" <<SCRIPT
wait sidebar.refs/remotes/fork/
menubartitle menubar.branch.push.open Push Branch feature…
menubar menubar.branch.push.open
expect dialog.title Push Branch feature
is field:remote origin
is field:branch feature
gone dialog.explanation
click dialog.cancel
gone dialog.title
rightclick sidebar.refs/heads/topic
item menu.pushBranch Push Branch topic…
pick menu.pushBranch
expect dialog.title Push Branch topic
options field:remote 2
option field:remote fork
option field:remote origin
is field:remote origin
is field:branch topic
expect dialog.explanation topic has no upstream: it tracks the branch it is pushed to.
is dialog.submit Push
choose field:remote fork
is field:remote fork
is field:branch topic
type field:branch shared/new topic
expect field:branch.hint Will be pushed as shared/new-topic
$(light_and_dark $out/push-to-1-sheet $out/push-to-2-sheet-dark)
type field:branch shared/topic
gone field:branch.hint
click dialog.submit
gone dialog.title
holds test "\$(git -C $tmp/fork.git rev-parse shared/topic)" = "\$(git -C $tmp/repo rev-parse topic)"
holds test "\$(git -C $tmp/repo rev-parse --abbrev-ref topic@{upstream})" = fork/shared/topic
rightclick sidebar.refs/heads/topic
pick menu.pushBranch
expect dialog.title Push Branch topic
is field:remote fork
is field:branch shared/topic
gone dialog.explanation
click dialog.cancel
gone dialog.title
run git -C $tmp/repo branch -f topic main~1
rightclick sidebar.refs/heads/topic
pick menu.pushBranch
expect dialog.title Push Branch topic
is field:branch shared/topic
click dialog.submit
expect dialog.message The remote has commits that topic doesn't have.
click dialog.cancel
gone dialog.title
rightclick sidebar.refs/heads/topic
pick menu.pushBranch
expect dialog.title Push Branch topic
click field:force
state field:force on
snapshot $out/push-to-3-force
click dialog.submit
gone dialog.title
holds test "\$(git -C $tmp/fork.git rev-parse shared/topic)" = "\$(git -C $tmp/repo rev-parse main~1)"
quit
SCRIPT
session
test "$(git rev-parse --abbrev-ref topic@{upstream})" = fork/shared/topic
test "$(git -C "$tmp/fork.git" rev-parse shared/topic)" = "$(git rev-parse main~1)"
test -z "$(git -C "$tmp/fork.git" branch --list topic)"
}

# ---- copying, Update from main, the shortcuts and the help ----
part_copying() {
begin copying
published_repo
open_repo
# Main moves on twice: the second commit is held back, and set as main during the session. Two
# files of the branch that a branch `clash` changes otherwise, for a merge that stops on two
# conflicts. The menus copy onto the user's clipboard, which pbpaste reads.
git worktree add -q "$tmp/upstream" main
echo one > "$tmp/upstream/upstream.txt"
git -C "$tmp/upstream" add upstream.txt
git -C "$tmp/upstream" commit -qm "Upstream one"
up1="$(git -C "$tmp/upstream" rev-parse HEAD)"
echo two >> "$tmp/upstream/upstream.txt"
git -C "$tmp/upstream" commit -qam "Upstream two"
up2="$(git -C "$tmp/upstream" rev-parse HEAD)"
git -C "$tmp/upstream" reset -q --hard "$up1"
git worktree remove "$tmp/upstream"
echo a > clash-a.txt
echo b > clash-b.txt
git add clash-a.txt clash-b.txt
git commit -qm "Add clash files"
git checkout -q -b clash
echo theirs > clash-a.txt
echo theirs > clash-b.txt
git commit -qm "Theirs" clash-a.txt clash-b.txt
git checkout -q feature
echo ours > clash-a.txt
echo ours > clash-b.txt
git commit -qm "Ours" clash-a.txt clash-b.txt
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
help sidebar.changes Show the changes of the working tree
help sidebar.refs/heads/main main
help changes.filterOptions Show only some kinds of changed files
# The items of the menu bar that act on a file selected are disabled while none is; that which
# ignores its extension names none (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md).
menubardisabled menubar.file.copyPath
menubardisabled menubar.changes.file.discard
menubartitle menubar.changes.file.ignoreExtension Ignore All Files of Its Extension
menubarmenu File
item menubar.file.openInEditor Open File in Editor
snapshot $out/31a-menubar-file-none
closemenu
menubarmenu Branch
item menubar.changes.file.discard Discard Changes
snapshot $out/31b-menubar-branch-none
closemenu
# A changed file's menu copies its path and its path in the working tree.
run printf nothing | pbcopy
rightclick file:docs/notes.txt
item menu.copyPath Copy File Path
item menu.copyRelativePath Copy Relative File Path
pick menu.copyPath
holds test "\$(pbpaste)" = $tmp/repo/docs/notes.txt
$(copies_exactly "rightclick file:docs/notes.txt" "pick menu.copyRelativePath" docs/notes.txt)
click file:docs/notes.txt
help diff.settings Change how diffs are shown
# File and Branch act on the file selected: File › Copy Relative File Path copies its path.
menubartitle menubar.changes.file.ignoreExtension Ignore All *.txt Files
$(copies_exactly "menubar menubar.file.copyRelativePath" docs/notes.txt)
menubarmenu File
item menubar.file.reveal Reveal File in Finder
snapshot $out/31c-menubar-file
closemenu
menubarmenu Branch
item menubar.changes.file.ignore Ignore File
snapshot $out/31d-menubar-branch
closemenu
# A branch's menu, from its row, copies its name.
run printf nothing | pbcopy
rightclick sidebar.refs/heads/main
item menu.copyBranchName Copy Branch Name
pick menu.copyBranchName
holds test "\$(pbpaste)" = main
# Branch › Copy Branch Name, the item of the row's menu in the menu bar, copies the current
# branch's.
menubartitle menubar.branch.copyName Copy Branch Name
$(copies_exactly "menubar menubar.branch.copyName" feature)
# The shortcuts of the list of repositories and of the clone dialog.
key cmd+t
checked repository:$tmp/repo
closemenu
key cmd+shift+o
expect dialog.title Clone a Repository
click dialog.cancel
gone dialog.title
# Remove… by its shortcut, from the list of files. While the summary is being typed the key is the
# text field's, as the system has it, and opens no dialog.
click file:docs/notes.txt
key cmd+delete
expect dialog.title Remove
click dialog.cancel
gone dialog.title
click commit.summary
focused commit.summary
key cmd+delete
gone dialog.title
# Branch › Update from main, from the menu bar and then by its shortcut.
menubartitle menubar.branch.updateFromDefault Update from main
menubar menubar.branch.updateFromDefault
# The sidebar is disabled while the merge runs.
wait sidebar.history
select sidebar.history
expect commit:$up1 Upstream one
run git -C $tmp/repo update-ref refs/heads/main $up2
activate
key cmd+shift+u
expect commit:$up2 Upstream two
# The menu Commit, its items disabled while no commit is selected, each saying why as its help.
menubardisabled menubar.commit.copySha
menubarhelp menubar.commit.copySha Select one commit
menubarhelp menubar.commit.reorder Select the commits to reorder
menubarmenu Commit
item menubar.commit.copySha Copy SHA
snapshot $out/31e-menubar-commit-none
closemenu
# A commit's menu in its three groups: what writes a branch with the commit, what makes a branch
# or a tag of it, and copying; from a row near the top, so the whole menu shows.
rightclick commit:$up2
item menu.copySha Copy SHA
snapshot $out/30a-commit-menu
closemenu
# A commit's menu copies its sha and its tag; a committed file's menu copies its paths. Its item
# that opens the dialog of a new branch ends with an ellipsis.
run printf nothing | pbcopy
rightclick commit:$main
item menu.createBranch Create Branch from Commit…
item menu.copySha Copy SHA
pick menu.copySha
holds test "\$(pbpaste)" = $main
run printf nothing | pbcopy
rightclick commit:$main
item menu.copyTag Copy Tag
pick menu.copyTag
holds test "\$(pbpaste)" = v1
click commit:$main
rows history.files 1
# The menu Commit acts on the commit selected, and names its tag; File on its file selected.
menubartitle menubar.tag.delete Delete Tag v1
menubarhelp menubar.commit.amend Only the latest commit of the branch can be amended
$(copies_exactly "menubar menubar.commit.copySha" "$main")
menubarmenu Commit
item menubar.commit.copyTag Copy Tag
snapshot $out/31f-menubar-commit
closemenu
click commitFile:moved.txt
$(copies_exactly "menubar menubar.file.copyRelativePath" moved.txt)
$(copies_exactly "rightclick commitFile:moved.txt" "pick menu.copyPath" "$tmp/repo/moved.txt")
$(copies_exactly "rightclick commitFile:moved.txt" "pick menu.copyRelativePath" moved.txt)
# A merge that stops on two conflicts: continuing is withheld, and its help counts the files.
select sidebar.changes
run git -C $tmp/repo merge -q clash > /dev/null 2>&1 || true
activate
expect changes.banner Resolve 2 conflicted files to continue the merge
# The commit is withheld too, and its button says why.
help commit.submit Resolve 2 conflicted files first
# The banner's button and View › View Conflicts… open a dialog, and end with an ellipsis.
expect banner.conflicts View Conflicts…
menubartitle menubar.conflicts.view View Conflicts…
snapshot $out/30b-conflicts-banner
click banner.conflicts
expect dialog.title Resolve conflicts before Merge
help dialog.submit Resolve 2 conflicted files first
click conflict.head:clash-a.txt
wait resolved:clash-a.txt
help dialog.submit Resolve 1 conflicted file first
snapshot $out/30-withheld
click conflicts.abort
expect dialog.title Abort Merge
send dialog.submit
gone changes.banner
gone dialog.title
quit
SCRIPT
session
git merge-base --is-ancestor "$up2" feature
test "$(git rev-list --merges --count "$main"..feature)" = 2
test "$(git status --porcelain)" = "$(printf ' M moved.txt\n?? docs/')"
}

# ---- the repository's folder opened with a program the person picks ----
part_open_with() {
begin open-with
numbers_repo
open_repo
# The application the chooser is answered with: one of the part's folder, whose program says it
# ran by a file beside it; LaunchServices hands it the folder by an event, not in its arguments.
opener="$tmp/Opener.app"
mkdir -p "$opener/Contents/MacOS"
cat > "$opener/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>opener</string>
<key>CFBundleIdentifier</key><string>local.gitdesk.smoke.opener.$(od -An -N4 -tx4 /dev/urandom | tr -d ' \n')</string>
<key>CFBundleName</key><string>Opener</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
printf '#!/bin/sh\ntouch "%s"\n' "$tmp/opened" > "$opener/Contents/MacOS/opener"
chmod +x "$opener/Contents/MacOS/opener"
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
trap '"$lsregister" -u "$opener" 2> /dev/null || true' EXIT
# Repository › Open With… opens the chooser, whose Cancel opens nothing and shows no error; its
# answer opens the folder with the application chosen. Asked in a second window, of another
# repository, while the first window's is open, a second chooser opens beside the first, a sheet
# of its window, and each is answered: the first cancelled, the second with the application.
# ⌥⇧⌘A opens it too.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
menubartitle menubar.repository.openWith Open With…
menubarmenu Repository
item menubar.repository.openWith Open With…
snapshot $out/38-open-with-menu
closemenu
menubar menubar.repository.openWith
snapshot $out/38a-open-with-chooser
chooser cancel
gone dialog.title
rows changes.files 1
run test ! -e $tmp/opened
key cmd+alt+shift+a
snapshot $out/38a1-open-with-by-key
run git init -q $tmp/other
$(add_in_new_window "$tmp/other")
expect toolbar.repository other
menubar menubar.repository.openWith
snapshot $out/38a2-open-with-two-choosers
chooser cancel
run test ! -e $tmp/opened
chooser $opener
gone dialog.title
expect toolbar.repository other
# The program runs once LaunchServices has started it.
holds test -e $tmp/opened
quit
SCRIPT
session
}

# ---- the command line tool ----
part_command_line() {
begin command-line
history_repo
open_repo
mkdir "$tmp/elsewhere"
git branch -q review
git worktree add -q "$tmp/review" review
# GitDesk › Install Command Line Tool… links the tool of the bundle where the settings say, a
# folder of the part's in place of /usr/local/bin, and an alert says where it is. What the system
# hands the app, as `open -a` and the tool hand it, the UI script hands it: the history with a
# commit selected, in the repository's window; the history in a linked worktree, which the window
# switches to; and a folder in no repository, which opens Add Local Repository with the folder in a
# window of its own.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
menubarmenu GitDesk
item menubar.commandLineTool.install Install Command Line Tool…
snapshot $out/38g-command-line-menu
closemenu
menubar menubar.commandLineTool.install
expect dialog.title Command Line Tool Installed
expect dialog.message The command line tool “gitdesk” is installed in $tmp/bin.
snapshot $out/38h-command-line-installed
key return
gone dialog.title
holds test "\$(readlink $tmp/bin/gitdesk)" = "${app%/MacOS/GitDesk}/Helpers/gitdesk"
run $tmp/bin/gitdesk --version | grep -q "^gitdesk $version\$"
handed x-gitdesk://open?path=$tmp/repo&show=commit&ref=HEAD~1
wait sidebar.history
selected history.commits 1
snapshot $out/38i-command-line-commit
handed x-gitdesk://open?path=$tmp/review&show=history
wait sidebar.worktree:$tmp/review.current
wait sidebar.refs/heads/review.current
handed $tmp/elsewhere
expect field:path $tmp/elsewhere
snapshot $out/38j-command-line-add
quit
SCRIPT
GITDESK_COMMAND_LINE_LINK="$tmp/bin/gitdesk" session
}

# ---- the Help menu, whose pages of the web the UI script answers ----
part_help() {
begin help
numbers_repo
open_repo
# GitDesk Help first, then Report Issue… after a separator. Each asks to open the page of the web
# the core names, which no browser opens under the script: the script answers it as opened, and as
# refused by the system, which the core words in an alert of the app, a sheet of the window in
# front, else a window of its own, titled by what failed with the cause under it. The help is the
# app's: offered with the settings in front and with no window open. ⌘W and the close button don't
# reach a window with a sheet, so the script asks the core to close the settings under the alert,
# as a close the core makes otherwise would: the alert is shown again over the window in front,
# and its OK still dismisses the error.
failed="Couldn't open https://github.com/EuroZig/GitDesk/issues: the system didn't do it. No browser is set."
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
menubartitle menubar.help.open.userGuides GitDesk Help
menubartitle menubar.help.open.reportIssue Report Issue…
menubarmenu Help
item menubar.help.open.userGuides GitDesk Help
item menubar.app.keyboardShortcuts.open Show Keyboard Shortcuts
item menubar.help.open.reportIssue Report Issue…
snapshot $out/38b-help-menu
closemenu
menubar menubar.help.open.userGuides
browser https://github.com/EuroZig/GitDesk
rows changes.files 1
menubar menubar.help.open.reportIssue
browserrefuses https://github.com/EuroZig/GitDesk/issues No browser is set.
expect apperror.title Couldn't Open the Page
expect apperror.message $failed
snapshot $out/38c-help-failed
key return
gone apperror.message
gone dialog.title
rows changes.files 1
key cmd+,
keytitle Integrations
menubarmenu Help
item menubar.help.open.userGuides GitDesk Help
snapshot $out/38d-help-menu-settings
closemenu
menubar menubar.help.open.reportIssue
browser https://github.com/EuroZig/GitDesk/issues
keytitle Integrations
menubar menubar.help.open.reportIssue
browserrefuses https://github.com/EuroZig/GitDesk/issues No browser is set.
expect apperror.title Couldn't Open the Page
send window.close
expect apperror.title Couldn't Open the Page
expect apperror.message $failed
snapshot $out/38k-help-failed-window-closed
key return
gone apperror.message
keytitle repo
key cmd+w
gone changes.files
menubarmenu Help
item menubar.help.open.reportIssue Report Issue…
snapshot $out/38e-help-menu-no-window
closemenu
menubar menubar.help.open.reportIssue
browserrefuses https://github.com/EuroZig/GitDesk/issues No browser is set.
expect apperror.title Couldn't Open the Page
expect apperror.message $failed
snapshot $out/38f-help-failed-no-window
key return
gone apperror.message
menubar menubar.help.open.userGuides
browser https://github.com/EuroZig/GitDesk
quit
SCRIPT
session
}

# ---- the keyboard shortcuts ----
part_shortcuts() {
begin shortcuts
numbers_repo
open_repo
# Help › Show Keyboard Shortcuts, after GitDesk Help and before Report Issue…: a window of its own
# that lists the menus with a key, each with its items that have one and their keys as the menus
# write them, light and dark; Escape and ⌘W close it, and it opens with no window open too. It lists
# every item of GitDesk's actions that has a key, and no item the menu bar has not (`menubarlist`),
# and each row checked is scrolled to by its name, so an item added to a menu moves none. First the
# keys of the issues: ⌥⌘F takes the focus to their search field, ⌘I opens New Issue, ⌘R syncs.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
menubarkey menubar.issue.new.open cmd+i
menubarkey menubar.issues.sync cmd+r
menubarkey menubar.issues.search alt+cmd+f
key cmd+3
is issues.title Issues
key alt+cmd+f
focused issues.search
key cmd+i
expect dialog.title New Issue
click dialog.cancel
gone dialog.title
key cmd+1
rows changes.files 1
appearance light
menubarmenu Help
item menubar.app.keyboardShortcuts.open Show Keyboard Shortcuts
closemenu
menubarkey menubar.app.keyboardShortcuts.open none
menubar menubar.app.keyboardShortcuts.open
menubarlist shortcuts.list
keytitle Keyboard Shortcuts
expect shortcuts.menu:GitDesk GitDesk
expect shortcuts.title:menubar.app.settings.open Settings…
expect shortcuts.keys:menubar.app.settings.open ⌘,
expect shortcuts.keys:menubar.app.hideOthers ⌥⌘H
expect shortcuts.keys:menubar.window.new ⌥⌘N
expect shortcuts.keys:menubar.repository.clone.open ⇧⌘O
$(light_and_dark $out/40-shortcuts $out/40a-shortcuts-dark)
reveal shortcuts.title:menubar.issues.search
expect shortcuts.title:menubar.issues.search Search Issues
expect shortcuts.keys:menubar.issues.search ⌥⌘F
reveal shortcuts.menu:Format
expect shortcuts.menu:Format Format
reveal shortcuts.keys:menubar.format.bold
expect shortcuts.keys:menubar.format.bold ⌘B
reveal shortcuts.keys:menubar.format.italic
expect shortcuts.keys:menubar.format.italic ⌘I
reveal shortcuts.keys:menubar.format.link
expect shortcuts.keys:menubar.format.link ⌘K
reveal shortcuts.title:menubar.area.select.authors
expect shortcuts.title:menubar.area.select.authors Authors
expect shortcuts.keys:menubar.area.select.authors ⌘7
reveal shortcuts.title:menubar.window.back
expect shortcuts.title:menubar.window.back Back
expect shortcuts.keys:menubar.window.back ⌘[
reveal shortcuts.keys:menubar.window.forward
expect shortcuts.keys:menubar.window.forward ⌘]
reveal shortcuts.title:menubar.issue.new.open
expect shortcuts.title:menubar.issue.new.open New Issue…
expect shortcuts.keys:menubar.issue.new.open ⌘I
reveal shortcuts.keys:menubar.issues.sync
expect shortcuts.keys:menubar.issues.sync ⌘R
reveal shortcuts.menu:Issue
expect shortcuts.menu:Issue Issue
reveal shortcuts.title:menubar.branch.updateFromDefault
expect shortcuts.title:menubar.branch.updateFromDefault Update from Default Branch
expect shortcuts.keys:menubar.branch.updateFromDefault ⇧⌘U
reveal shortcuts.keys:menubar.branch.rebase.open
expect shortcuts.keys:menubar.branch.rebase.open ⇧⌘E
reveal shortcuts.keys:menubar.changes.discardAll
expect shortcuts.keys:menubar.changes.discardAll ⇧⌘⌫
# The list's end: the menu Window is its last, and Help, whose item has no key, is not listed.
scroll shortcuts.list end
expect shortcuts.menu:Window Window
gone shortcuts.menu:Commit
gone shortcuts.menu:Help
snapshot $out/40b-shortcuts-end
key escape
gone shortcuts.list
rows changes.files 1
key cmd+w
gone changes.files
menubar menubar.app.keyboardShortcuts.open
menubarlist shortcuts.list
key cmd+w
gone shortcuts.list
quit
SCRIPT
session
}

# ---- the log ----
part_log() {
begin log
identity
# Help › Show Log, after Show Keyboard Shortcuts and before Report Issue…, with no key: a window of
# its own titled Log, a table of the time, the kind and the text of each entry, the oldest first,
# and Export Log… under it. With no repository open, it lists the start's calls alone, the fewest it
# ever lists; Escape closes it.
cat > "$tmp/script" <<SCRIPT
expect welcome.name Ada Lovelace
appearance light
menubarmenu Help
item menubar.app.keyboardShortcuts.open Show Keyboard Shortcuts
item menubar.app.log.open Show Log
item menubar.help.open.reportIssue Report Issue…
closemenu
menubarkey menubar.app.log.open none
menubar menubar.app.log.open
keytitle Log
rowtext log.list Op.LoadAppState started
expect log.export Export Log…
lastshown log.list
snapshot $out/40c-log-start
key escape
gone log.list
expect welcome.name Ada Lovelace
quit
SCRIPT
session
numbers_repo
open_repo
# A commit, then the log: the action sent, the call it started, git's command and the call's end are
# listed, and the newest entry is in view. Export Log… writes them to the file the UI script picks in
# the save panel in place of a person. ⌘W closes the window.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
type commit.summary Add new
click commit.submit
expect commit.last Committed: Add new
menubar menubar.app.log.open
keytitle Log
lastshown log.list
rowtext log.list Sent commit.submit
rowtext log.list Op.Commit started
rowtext log.list Git.Commit
rowtext log.list Op.Commit done
scroll log.list end
lastshown log.list
$(light_and_dark $out/40d-log $out/40e-log-dark)
click log.export
save GitDesk-Log-$(date +%F).txt $tmp/exported.txt
holds test -s $tmp/exported.txt
rowtext log.list Op.ExportLog done
key cmd+w
gone log.list
rows changes.files 0
quit
SCRIPT
session
test "$(git log -1 --format=%s)" = "Add new"
# Export Log… wrote the entries the window showed to the file the save panel picked, which proposed
# GitDesk Log and the day: a line each, the time, the kind and the text, a tab between each.
for text in 'Sent commit.submit' 'Op.Commit started' 'Op.Commit done'; do
    grep -q "^[0-9-]* [0-9:]*	[^	]*	$text\$" "$tmp/exported.txt"
done
grep -q '	Git.Commit' "$tmp/exported.txt"
test "$(grep -cv '^[^	]*	[^	]*	' "$tmp/exported.txt")" = 0
}

# ---- GitDesk behind another app ----
part_behind() {
begin behind
published_repo
open_repo
echo note > "$tmp/note.txt"
# The TextEdit the session opens ends with the part, however it ends.
trap 'pkill -x TextEdit || true' EXIT
# TextEdit is made active over the window of a repository that has a remote, with the list of a
# completion open under the summary, which each event draws again. Changes of the working tree
# from outside are read, and the keyboard shortcuts' window opens for an action that
# comes while TextEdit is active, as a call the person started may end after they went to another
# app: GitDesk stays behind TextEdit's window, and comes in front of it no more than it is made
# active (docs/ux/macos-conventions.md, "Windows").
cat > "$tmp/script" <<SCRIPT
wait changes.filesLabel
click commit.summary
type commit.summary Count in \\mo
rows completion.list 1
run open -a TextEdit $tmp/note.txt
behind TextEdit
run echo outside >> $tmp/repo/moved.txt
run sleep 2
idle
behind TextEdit
run echo again >> $tmp/repo/moved.txt
run sleep 2
idle
behind TextEdit
send app.keyboardShortcuts.open
wait shortcuts.list
behind TextEdit
quit
SCRIPT
session
}

# ---- About, and the texts the app ships ----
part_about() {
begin about
identity
# About from the welcome: the app's name and version, and the release notes and the third-party
# notices, each a sheet over it that Close and Return close, light and dark; Escape closes the
# window.
cat > "$tmp/script" <<SCRIPT
expect welcome.name Ada Lovelace
appearance light
send app.about.open
expect about.name GitDesk
expect about.version Version $version
expect about.releaseNotes Release Notes…
expect about.notices Third-Party Notices…
$(light_and_dark $out/39-about $out/39a-about-dark)
click about.releaseNotes
expect dialog.title Release Notes
expect shipped.text ## $version
$(light_and_dark $out/39b-release-notes $out/39c-release-notes-dark)
click dialog.cancel
gone dialog.title
click about.notices
expect dialog.title Third-Party Notices
expect shipped.text nightwatch
expect shipped.text The Zig standard library
$(light_and_dark $out/39d-notices $out/39e-notices-dark)
key return
gone dialog.title
# Return and Escape close the sheet with the focus in its text too.
click about.releaseNotes
click shipped.text
key return
gone dialog.title
click about.releaseNotes
click shipped.text
key escape
gone dialog.title
wait about.name
key escape
gone about.name
expect welcome.name Ada Lovelace
quit
SCRIPT
session
}

# ---- the notice ----
part_notices() {
begin notices
numbers_repo
open_repo
# The notice of a call that failed with no dialog to say so: a status that can't be read, as the
# index is broken, while the app becomes active again. It shows between the file's path and the
# diff, which it pushes down, and under the popover and the menu that are open as it comes, which
# stay; it goes once a status is read. An error dialog whose cause is the notice's leaves it out.
# The lines of a UI script that break the index and make the app active again, which shows the
# notice; and those that put back the index kept as $tmp/index, which takes it away.
broken_index() {
    cat <<SCRIPT
run sh -c 'echo broken > $tmp/repo/.git/index'
activate
expect changes.notice Couldn't read the changes
SCRIPT
}
mended_index() {
    cat <<SCRIPT
run cp $tmp/index $tmp/repo/.git/index
activate
gone changes.notice
SCRIPT
}
cat > "$tmp/script" <<SCRIPT
appearance light
rows changes.files 1
click file:new.txt
rows diff.lines 401
run cp $tmp/repo/.git/index $tmp/index
$(broken_index)
rows diff.lines 401
$(light_and_dark $out/notice-changes $out/notice-changes-dark)
# The find bar opens under the notice, over the text.
text diff.lines 1
key cmd+f
findbar diff.lines old
snapshot $out/notice-find
key escape
findbar diff.lines none
$(mended_index)
# Side by side, the notice is over both sides, and the find bar of the new side under it.
click diff.settings
click layout:1
wait diff.right
closepopover
$(broken_index)
snapshot $out/notice-split
text diff.lines 1r
key cmd+f
findbar diff.lines new
snapshot $out/notice-split-find
key escape
findbar diff.lines none
$(mended_index)
click changes.filterOptions
wait filter:2
$(broken_index)
wait filter:2
snapshot $out/notice-popover
$(mended_index)
closepopover
rightclick file:new.txt
item menu.discard
$(broken_index)
item menu.discard
snapshot $out/notice-menu
closemenu
expect changes.notice Couldn't read the changes
menubar menubar.changes.stashAll
expect dialog.title Couldn't Stash
# git says of the stash what the notice says of the changes: the dialog says it once.
expect error.cause index file smaller than expected
gone dialog.notice
snapshot $out/notice-error-dialog
click dialog.submit
gone dialog.title
$(mended_index)
quit
SCRIPT
session
}

# ---- a clone cancelled, and a folder the Trash refuses ----
part_clone_cancel() {
begin clone-cancel
published_repo
open_repo
# A hook that waits after the checkout holds the clone, which Cancel of the overlay ends: the
# folder it made is gone. The hook is git's global config only for the clone, which the session
# sets and unsets. Then a repository whose folder is in a folder that can't be written: removing
# it to the Trash fails, and the repository stays in the list.
mkdir "$tmp/hooks" "$tmp/locked"
printf '#!/bin/sh\nexec sleep 30 < /dev/null > /dev/null 2>&1\n' > "$tmp/hooks/post-checkout"
chmod +x "$tmp/hooks/post-checkout"
kept="$tmp/locked/gitdesk-smoke-untrashable"
git init -q -b main "$kept"
git -C "$kept" commit -q --allow-empty -m "Kept"
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
run git config --global core.hooksPath $tmp/hooks
menubar menubar.repository.clone.open
expect dialog.title Clone a Repository
type field:source $tmp/remote.git
type field:path $tmp/cloned
wait dialog.submit
click dialog.submit
wait busy.cancel
expect busy.doing Cloning
snapshot $out/31-clone
click busy.cancel
gone busy
run git config --global --unset core.hooksPath
# The clone was to go into a folder of the source's name in the one the dialog names.
run test ! -e $tmp/cloned/remote.git
expect dialog.title Clone a Repository
expect field:source $tmp/remote.git
# A cancel shows no error: the dialog comes back without its error box.
gone dialog.error
snapshot $out/31-clone-cancelled
click dialog.cancel
gone dialog.title
# Added in a new window, of no repository, it opens there.
$(add_in_new_window "$kept")
gone blank.addLocal
expect toolbar.repository gitdesk-smoke-untrashable
run chmod 555 $tmp/locked
menubar menubar.repository.remove.open
expect dialog.title Remove
click dialog.box
state dialog.box on
press dialog.submit
# The error dialog's other button opens Terminal, and is not clicked.
expect dialog.title Couldn't Remove the Repository
expect error.cause Couldn't remove the folder $kept: the system didn't do it.
snapshot $out/32-trash-refused
# The error goes back to the dialog that led to it.
click dialog.submit
expect dialog.title Remove
click dialog.cancel
gone dialog.title
run test -d $kept
run chmod 755 $tmp/locked
expect toolbar.repository gitdesk-smoke-untrashable
click toolbar.repository
checked repository:$kept
item repository:$tmp/repo repo
closemenu
# Writable again, it is removed from the list and left where it is.
menubar menubar.repository.remove.open
expect dialog.title Remove
state dialog.box off
press dialog.submit
gone dialog.title
# Its window shows none; closed by File › Close's ⌘W, the window of the other is in front.
wait blank.addLocal
key cmd+w
expect toolbar.repository repo
rows changes.files 2
quit
SCRIPT
session
test ! -e "$tmp/cloned/remote.git"
test -z "$(git config --global core.hooksPath)"
test -d "$kept/.git"
test "$(grep -c untrashable "$tmp/state/state.json")" = 0
}

# ---- what VoiceOver is told ----
part_accessibility() {
begin accessibility
published_repo
open_repo
# A commit on feature that origin lacks, which deletes new.txt; and the changes of each kind:
# docs/notes.txt new, moved.txt modified, numbers.txt deleted. The branch doomed, a commit over
# main that feature lacks, is deleted from outside while the merge dialog has it picked.
git rm -q new.txt
git commit -qm "Remove new"
head="$(git rev-parse HEAD)"
rm numbers.txt
git branch doomed "$(git commit-tree -p main -m Doomed 'main^{tree}')"
cat > "$tmp/script" <<SCRIPT
is changes.filesLabel 3 changed files
# The kind of each file says itself beside its colour and symbol, as its help too.
label file.kind:docs/notes.txt New
label file.kind:moved.txt Modified
label file.kind:numbers.txt Deleted
help file.kind:numbers.txt Deleted
# A file's box is named by the file, and says what it includes; the box over them all by the count.
label include:moved.txt moved.txt
help include:moved.txt Included in the next commit
label changes.includeAll 3 changed files
label changes.filter Filter
label commit.summary Summary
label diff.settings Diff Settings
wait toolbar.remoteMenu
label toolbar.remoteMenu Push, pull, fetch options
label sidebar.refs/heads/feature.current Current branch
# Space leaves out the file selected while the list has the focus, and includes it again.
click file:moved.txt
rowselected file:moved.txt
key space
state include:moved.txt off
help include:moved.txt Left out of the next commit
state changes.includeAll mixed
snapshot $out/accessible-changes
key space
state include:moved.txt on
state changes.includeAll on
# The commit origin lacks has its arrow, which says so; its file deleted says so too.
select sidebar.history
wait unpushed:$head
label unpushed:$head This commit has not been pushed to the remote repository
help unpushed:$head This commit has not been pushed to the remote repository
click commit:$head
label commitFile.kind:new.txt Deleted
snapshot $out/accessible-history
select sidebar.changes
wait changes.filesLabel
# The merge dialog names its list and its strategy by their labels; the branch picked, deleted
# from outside, has its error in red under the list, and the dialog can't be submitted.
send branch.merge.open
expect dialog.title Merge into feature
label dialog.branches Branch to merge
label dialog.strategy Merge strategy
click branch:doomed
wait dialog.submit
gone field:branch.error
run git -C $tmp/repo branch -q -D doomed
expect field:branch.error Branch doomed no longer exists
disabled dialog.submit
snapshot $out/accessible-merge-branch-gone
click dialog.cancel
gone dialog.title
# A form's field is named by its label.
key cmd+shift+n
expect dialog.title Create a Branch
label field:name Name
click dialog.cancel
gone dialog.title
quit
SCRIPT
session
}

# ---- the filter, and two repositories ----
part_repositories() {
begin repositories
published_repo
open_repo
# Two repositories more, each added in a new window, which takes it for its own, with a branch and
# changes of its own.
# In one, the filter of the changed files hides the selected file, the box that includes all acts
# on the files that show, a commit that takes a file the filter hides asks first, and an option
# ticks with the popover open; and the list of repositories, opened by the toolbar's repository
# button and once by the View menu, brings the window of the other forward and back, right after
# the commit and while a diff shows, each showing what it has and nothing of the other, each with
# its own filter; the button names the one of the window in front.
mkdir "$tmp/one" "$tmp/two"
git -C "$tmp/one" init -q -b main
printf 'a\n' > "$tmp/one/alpha.txt"
printf 'b\n' > "$tmp/one/beta.txt"
git -C "$tmp/one" add .
git -C "$tmp/one" commit -qm "One's first"
first_one="$(git -C "$tmp/one" rev-parse HEAD)"
echo more >> "$tmp/one/alpha.txt"
echo more >> "$tmp/one/beta.txt"
git -C "$tmp/two" init -q -b trunk
printf 'g\n' > "$tmp/two/gamma.txt"
git -C "$tmp/two" add .
git -C "$tmp/two" commit -qm "Two's first"
first_two="$(git -C "$tmp/two" rev-parse HEAD)"
echo more >> "$tmp/two/gamma.txt"
echo d > "$tmp/two/delta.txt"
cat > "$tmp/script" <<SCRIPT
rows changes.files 2
# The toolbar's button names the repository open, on one line in the height of the remote's.
expect toolbar.repository repo
help toolbar.repository Switch to another repository, or add one
height toolbar.repository toolbar.remote
snapshot $out/27a-repository-button
# Its list has the repositories, then the items that add one, which open their dialogs, and Edit
# Groups….
click toolbar.repository
checked repository:$tmp/repo
item menu.cloneRepository Clone Repository…
item menu.newRepository New Repository…
item menu.addLocalRepository Add Local Repository…
item repositoryList.editGroups Edit Groups…
menu 9
snapshot $out/27b-repository-list
closemenu
appearance dark
snapshot $out/27c-repository-button-dark
click toolbar.repository
checked repository:$tmp/repo
snapshot $out/27d-repository-list-dark
closemenu
appearance light
click toolbar.repository
pick menu.cloneRepository
expect dialog.title Clone a Repository
click dialog.cancel
gone dialog.title
click toolbar.repository
pick menu.newRepository
wait dialog.title
click dialog.cancel
gone dialog.title
$(add_in_new_window "$tmp/two")
# The toolbar names the one added, and its button opens the list of repositories, which checks it.
expect toolbar.repository two
click toolbar.repository
item repository:$tmp/repo repo
checked repository:$tmp/two
closemenu
wait sidebar.refs/heads/trunk.current
expect changes.branchLabel Branch: trunk
rows changes.files 2
expect file:delta.txt delta.txt
click file:gamma.txt
expect diff.name:gamma.txt gamma.txt
# Another repository added, in a new window, while a diff shows: its own files, and no diff.
$(add_in_new_window "$tmp/one")
# The View menu's item opens the list too.
expect toolbar.repository one
menubar menubar.repositoryList.open
checked repository:$tmp/one
closemenu
wait sidebar.refs/heads/main.current
expect changes.branchLabel Branch: main
rows changes.files 2
gone file:gamma.txt
gone diff.name:gamma.txt
expect diff.placeholder Select a file to see its changes
# The filter hides the selected file: its selection and its diff go.
click file:alpha.txt
expect diff.name:alpha.txt alpha.txt
type changes.filter beta
rows changes.files 1
gone diff.name:alpha.txt
expect diff.placeholder Select a file to see its changes
# With a filter, the box that includes all acts on the files that show.
state changes.includeAll on
click changes.includeAll
state changes.includeAll off
state include:beta.txt off
type changes.filter
rows changes.files 2
state include:alpha.txt on
state include:beta.txt off
state changes.includeAll mixed
# A commit that takes a file the filter hides asks first.
type changes.filter beta
rows changes.files 1
type commit.summary Alpha more
expect commit.submit Commit 1 file to main
click commit.submit
expect dialog.title Commit Hidden Changes
expect dialog.message Some of the 1 file this commit includes are hidden by the filter
snapshot $out/27-commit-hidden
click dialog.submit
gone dialog.title
expect commit.last Committed: Alpha more
rows changes.files 1
# Right after the commit, the other repository from the list of repositories.
click toolbar.repository
checked repository:$tmp/one
item repository:$tmp/two two
pick repository:$tmp/two
expect toolbar.repository two
wait sidebar.refs/heads/trunk.current
expect changes.branchLabel Branch: trunk
rows changes.files 2
gone file:beta.txt
select sidebar.history
rows history.commits 1
expect commit:$first_two Two's first
select sidebar.changes
rows changes.files 2
click file:gamma.txt
expect diff.name:gamma.txt gamma.txt
snapshot $out/28-two
# Back, while a diff shows.
click toolbar.repository
checked repository:$tmp/two
pick repository:$tmp/one
expect toolbar.repository one
wait sidebar.refs/heads/main.current
expect changes.branchLabel Branch: main
rows changes.files 1
gone diff.name:gamma.txt
expect diff.placeholder Select a file to see its changes
select sidebar.history
rows history.commits 2
expect commit:$first_one One's first
select sidebar.changes
rows changes.files 1
# The filter at the top of the list of repositories has the focus as the list opens. Its text
# keeps the repositories whose name it matches, as typed, and one that matches none says so;
# Return picks the first shown. Each window keeps its own text while the list is closed.
click toolbar.repository
focused repositoryList.filter
menu 13
type repositoryList.filter zzz
menu 8
item repositoryList.noneFound Sorry, I can't find that repository
snapshot $out/27e-repository-filter-none
type repositoryList.filter
menu 13
key t
key w
menu 9
item repository:$tmp/two two
snapshot $out/27f-repository-filter
key return
expect toolbar.repository two
wait sidebar.refs/heads/trunk.current
click toolbar.repository
menu 13
pick repository:$tmp/one
expect toolbar.repository one
wait sidebar.refs/heads/main.current
click toolbar.repository
menu 9
type repositoryList.filter
menu 13
closemenu
# An option ticked with the popover open: the list under it follows it while it is open.
click changes.filterOptions
wait filter:2
click filter:2
state filter:2 on
rows changes.files 0
wait changes.filterHidesAll
snapshot $out/29-option-open
closepopover
rows changes.files 0
wait changes.filterHidesAll
# Each repository is open in a window of its own, which keeps its filter: the other's has none,
# and back, the filter is as it was until it is cleared.
click toolbar.repository
pick repository:$tmp/two
expect toolbar.repository two
wait sidebar.refs/heads/trunk.current
expect changes.branchLabel Branch: trunk
rows changes.files 2
gone changes.filterHidesAll
click toolbar.repository
checked repository:$tmp/two
pick repository:$tmp/one
expect toolbar.repository one
wait sidebar.refs/heads/main.current
expect changes.branchLabel Branch: main
wait changes.filterHidesAll
click changes.filter.clear
rows changes.files 1
gone changes.filterHidesAll
is changes.filesLabel 1 changed file
# The Repository menu gives the repository open an alias, which the toolbar names it by, starts
# its dialog with it, then worded to edit it, and removes it: the toolbar names the folder again.
menubartitle menubar.repository.alias.edit Edit Alias
menubartitle menubar.repository.alias.remove Remove Alias
menubar menubar.repository.alias.edit
expect dialog.title Create Alias
expect dialog.submit Create Alias
type field:alias First app
wait dialog.submit
click dialog.submit
gone dialog.title
expect toolbar.repository First app
holds grep -q '"First app"' $tmp/state/state.json
menubar menubar.repository.alias.edit
expect dialog.title Edit Alias
expect dialog.submit Save
expect field:alias First app
click dialog.cancel
gone dialog.title
menubar menubar.repository.alias.remove
expect toolbar.repository one
holds ! grep -q '"First app"' $tmp/state/state.json
click toolbar.repository
checked repository:$tmp/one
closemenu
quit
SCRIPT
session
test "$(git -C "$tmp/one" log -1 --format=%s)" = "Alpha more"
test "$(git -C "$tmp/one" show --name-only --format= HEAD)" = "alpha.txt"
test "$(git -C "$tmp/one" status --porcelain)" = " M beta.txt"
test "$(git -C "$tmp/two" status --porcelain)" = "$(printf ' M gamma.txt\n?? delta.txt')"
}

# ---- the groups of the repositories ----
part_repository_groups() {
begin repository-groups
numbers_repo
open_repo
# Two repositories more, added from the list, which has no header while no group holds one; then
# the settings' pane Repositories makes two groups, names them, refuses a name taken, and moves a
# repository into one by its pop-up and into the other by a drag onto it, each change saved at
# once; the list shows the groups as its sections, under their names and Other, and the filter over
# them (ADR 0296).
mkdir "$tmp/one" "$tmp/two"
git -C "$tmp/one" init -q -b main
git -C "$tmp/one" commit -q --allow-empty -m "One's first"
git -C "$tmp/two" init -q -b main
git -C "$tmp/two" commit -q --allow-empty -m "Two's first"
cat > "$tmp/script" <<SCRIPT
wait changes.filesLabel
click toolbar.repository
pick menu.addLocalRepository
$(submit_path "$tmp/one")
expect toolbar.repository one
click toolbar.repository
pick menu.addLocalRepository
$(submit_path "$tmp/two")
expect toolbar.repository two
click toolbar.repository
menu 13
item repositoryList.editGroups Edit Groups…
pick repositoryList.editGroups
keytitle Repositories
toolbarselected settings.pane.repositories
rows settings.groups 0
rows settings.groupedRepositories 3
disabled settings.group.remove
is settings.repositoryGroup:$tmp/one None
click settings.group.add
rows settings.groups 1
expect field:groupName New Group
holds grep -Eq '"name": ?"New Group"' $tmp/state/state.json
type field:groupName Work
leave field:groupName
holds grep -Eq '"name": ?"Work"' $tmp/state/state.json
choose settings.repositoryGroup:$tmp/one Work
is settings.repositoryGroup:$tmp/one Work
click settings.group.add
rows settings.groups 2
type field:groupName work
leave field:groupName
expect field:groupName.error A group named Work already exists
type field:groupName Mine
leave field:groupName
gone field:groupName.error
holds grep -Eq '"name": ?"Mine"' $tmp/state/state.json
# A repository's row dragged onto a group moves it there, as its pop-up does: the group under the
# drag is highlighted, held over one not selected.
select settings.group:0
expect field:groupName Work
dragover settings.groupedRepository:$tmp/two settings.group:1
$(light_and_dark $out/31f-settings-repository-dragged $out/31g-settings-repository-dragged-dark)
dragend
drop settings.groupedRepository:$tmp/two settings.group:1
is settings.repositoryGroup:$tmp/two Mine
$(light_and_dark $out/31a-settings-repositories $out/31b-settings-repositories-dark)
key cmd+w
gone field:groupName
click toolbar.repository
menu 18
item repositoryList.header:0 Work
item repositoryList.header:1 Mine
item repositoryList.header:2 Other
item repository:$tmp/one one
snapshot $out/31c-repository-groups-list
appearance dark
snapshot $out/31d-repository-groups-list-dark
appearance light
# The filter over the sections: a section it leaves empty goes, with its header.
type repositoryList.filter tw
menu 10
item repositoryList.header:0 Mine
item repository:$tmp/two two
snapshot $out/31e-repository-groups-filter
type repositoryList.filter
menu 18
closemenu
quit
SCRIPT
session
# The next start reads the groups again: a repository moved out of its group with None, and the
# group removed, which leaves the other.
cat > "$tmp/script" <<SCRIPT
wait changes.filesLabel
key cmd+,
keytitle Repositories
rows settings.groups 2
select settings.group:0
expect field:groupName Work
is settings.repositoryGroup:$tmp/one Work
choose settings.repositoryGroup:$tmp/one None
is settings.repositoryGroup:$tmp/one None
click settings.group.remove
rows settings.groups 1
expect field:groupName Mine
holds ! grep -Eq '"name": ?"Work"' $tmp/state/state.json
key cmd+w
gone field:groupName
click toolbar.repository
item repositoryList.header:0 Mine
item repositoryList.header:1 Other
menu 16
closemenu
quit
SCRIPT
session
grep -Eq '"name": ?"Mine"' "$tmp/state/state.json"
}

# ---- a repository of another owner ----
part_trust() {
begin trust
numbers_repo
open_repo
mkdir "$tmp/other"
git -C "$tmp/other" init -q -b main
git -C "$tmp/other" commit -q --allow-empty -m "Other's first"
# git takes every repository for another user's, as on an external drive, and trusts what the
# global config of the part's home names (safe.directory): the app runs, as the first git of its
# PATH, one that runs this script's with GIT_TEST_ASSUME_DIFFERENT_OWNER, which git's environment,
# a list of variables the shell names, can't take. The window whose repository git refuses says it
# is potentially unsafe, why and what trusting it does, and Trust Repository opens it.
mkdir "$tmp/bin"
printf '#!/bin/sh\nGIT_TEST_ASSUME_DIFFERENT_OWNER=1 exec %s "$@"\n' "$(command -v git)" > "$tmp/bin/git"
chmod +x "$tmp/bin/git"
cat > "$tmp/script" <<SCRIPT
wait missing.title
expect missing.title repo is potentially unsafe
expect missing.details The Git repository at $tmp/repo appears to be owned by another user
expect missing.trustText If you trust the owner of the folder
wait missing.checkAgain
wait missing.remove
expect missing.trust Trust Repository
$(light_and_dark $out/31t-trust-missing $out/31u-trust-missing-dark)
click missing.trust
gone missing.title
wait changes.filesLabel
quit
SCRIPT
PATH="$tmp/bin:$PATH" session
test "$(git config --global --get-all safe.directory)" = "$tmp/repo"
# The dialog that adds a repository says why git refused the folder typed under its field, and
# offers Trust Repository while its path is the one refused, which adds it.
cat > "$tmp/script" <<SCRIPT
wait changes.filesLabel
click toolbar.repository
pick menu.addLocalRepository
type field:path $tmp/other
wait dialog.submit
click dialog.submit
expect dialog.explanation The Git repository at $tmp/other appears to be owned by another user
expect dialog.trustRepository Trust Repository
$(light_and_dark $out/31v-trust-add $out/31w-trust-add-dark)
type field:path $tmp/othe
gone dialog.trustRepository
gone dialog.explanation
type field:path $tmp/other
wait dialog.trustRepository
click dialog.trustRepository
gone dialog.title
expect toolbar.repository other
wait changes.filesLabel
quit
SCRIPT
PATH="$tmp/bin:$PATH" session
test "$(git config --global --get-all safe.directory)" = "$tmp/repo
$tmp/other"
}

# ---- a repository whose folder is gone ----
part_missing() {
begin missing
published_repo
open_repo
# The saved state keeps the URL of origin, as the status of the session read it.
grep -q "$tmp/remote.git" "$tmp/state/state.json"
# The sessions run in the part's folder, as the repository's goes.
cd "$tmp"
mv "$tmp/repo" "$tmp/moved"
mkdir "$tmp/empty"
# The window whose repository moved offers Locate… and Clone Again. A cancel of the panel changes
# nothing; a folder of no repository is refused; the folder it moved to opens it there.
cat > "$tmp/script" <<SCRIPT
wait missing.title
expect missing.title Can't find “repo”
expect missing.details It was last seen at $tmp/repo.
wait missing.remove
wait missing.checkAgain
expect missing.cloneAgain Clone Again
expect missing.locate Locate…
gone missing.trust
$(light_and_dark $out/31x-missing $out/31y-missing-dark)
click missing.locate
openfile Locate-“repo” cancel
idle
gone dialog.title
wait missing.locate
click missing.locate
openfile Locate-“repo” $tmp/empty
expect dialog.title Couldn't Locate the Repository
snapshot $out/31z-missing-refused
click dialog.submit
gone dialog.title
click missing.locate
openfile Locate-“repo” $tmp/moved
gone missing.title
wait changes.filesLabel
expect toolbar.repository moved
quit
SCRIPT
session
grep -q "$tmp/moved" "$tmp/state/state.json"
# Deleted, it is cloned again from the URL kept into the folder it was in, with the clone's
# progress over the window, which a hook holds until the snapshot is taken, and opened.
rm -rf "$tmp/moved"
holding_hook post-checkout
cat > "$tmp/script" <<SCRIPT
wait missing.title
expect missing.title Can't find “moved”
wait missing.cloneAgain
run git config --global core.hooksPath $tmp/hooks
click missing.cloneAgain
wait busy.cancel
expect busy.doing Cloning
snapshot $out/31z-missing-clone-again
run touch $tmp/go
gone busy
run git config --global --unset core.hooksPath
gone missing.title
wait changes.filesLabel
expect toolbar.repository moved
quit
SCRIPT
session
test "$(git -C "$tmp/moved" rev-parse HEAD)" = "$main"
}

# ---- git asks ----
part_git_asks() {
begin git-asks
identity
# git's questions in their dialogs, through the askpass helper of the bundle
# (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md), in a session recorded with a state of
# its own. A remote over HTTP, the program `zig build smoke` hands this script, wants the password
# of ada: a clone from it asks for a username and a password, answered by Return, and a fetch
# from a URL that names ada asks for the password alone, cancelled by Escape. An ssh of the
# script's, which git runs for the remote's URLs over ssh, asks what OpenSSH asks, through the
# helper, and runs git's command on this machine: a host seen for the first time, trusted once
# for the fetch and the sync of the issues after it; the passphrase of a key outside the home,
# whose path is longer than ssh names, typed once for the two; and a
# question of its own, cancelled. The recorded log holds none of what was typed into a secure field.
mkdir "$tmp/http" "$tmp/asking-state" "$tmp/asked" "$tmp/fakessh"
git init -q -b main "$tmp/asked-source"
echo asked > "$tmp/asked-source/asked.txt"
git -C "$tmp/asked-source" add asked.txt
git -C "$tmp/asked-source" -c user.name=Test -c user.email=t@example.com commit -qm "Add asked"
git clone -q --bare "$tmp/asked-source" "$tmp/http/r.git"
git -C "$tmp/http/r.git" update-server-info
password=smoke-password-4711
passphrase="smoke passphrase 0815"
answer=smoke-answer-1234
# The remote runs until the part ends, however it ends: a shell holds it, and kills it once the
# pipe the part holds open closes. It says its port first.
mkfifo "$tmp/http-hold" "$tmp/http-port"
sh -c '"$@" > "$0" & read -r _; kill $!' "$tmp/http-port" "$remote" "$tmp/http" ada "$password" < "$tmp/http-hold" &
exec 3> "$tmp/http-hold"
read -r port < "$tmp/http-port"
cat > "$tmp/fakessh/ssh" <<'SSH'
#!/bin/sh
# ssh as git starts it, `[<option>…] <host> <command>`: it asks what OpenSSH asks, through
# SSH_ASKPASS, and runs the command here. A host trusted once is kept in known_hosts, and asked
# for no more; a passphrase is asked at each connection.
for word; do host="$command"; command="$word"; done
refuse() {
    echo "$1" >&2
    exit 255
}
known="$HOME/.ssh/known_hosts"
case "$host" in
*@trust.example)
    if ! grep -q '^trust.example ' "$known" 2> /dev/null; then
        question="$(printf "The authenticity of host 'trust.example (127.0.0.1)' can't be established.\n\
ED25519 key fingerprint is: SHA256:uNiVztksCsDhcc0u9e8BujQXVUpKZIDTMczCvj3tD2s\n\
This key is not known by any other names.\n\
Are you sure you want to continue connecting (yes/no/[fingerprint])? ")"
        said="$("$SSH_ASKPASS" "$question")" && test "$said" = yes || refuse "Host key verification failed."
        mkdir -p "$(dirname "$known")"
        echo "trust.example ssh-ed25519 AAAA" >> "$known"
    fi
    ;;
*@key.example)
    key="$(dirname "$HOME")/keys/a-folder-with-a-name-long-enough-that-the-path-of-the-key-is-longer/id_ed25519"
    said="$("$SSH_ASKPASS" "Enter passphrase for key '$(printf %.100s "$key")': ")" &&
        test "$said" = "smoke passphrase 0815" || refuse "git@key.example: Permission denied (publickey)."
    ;;
*@other.example)
    "$SSH_ASKPASS" "git@other.example's password: " > /dev/null || refuse "git@other.example: Permission denied."
    ;;
esac
exec sh -c "git ${command#git-}"
SSH
chmod +x "$tmp/fakessh/ssh"
# The key's path as ssh names it, cut at 100 bytes, which the dialog ends with an ellipsis. The
# script names it in braces: in a locale of UTF-8, the bash of macOS reads the first byte of the
# ellipsis after it as a letter of the variable's name.
cut_key="$(printf %.100s "$tmp/keys/a-folder-with-a-name-long-enough-that-the-path-of-the-key-is-longer/id_ed25519")"
cat > "$tmp/script" <<SCRIPT
# A state of its own starts with the onboarding, filled from git's global config.
expect welcome.name Ada Lovelace
click welcome.finish
wait blank.clone
click blank.clone
expect dialog.title Clone a Repository
type field:source http://127.0.0.1:$port/r.git
type field:path $tmp/asked
wait dialog.submit
click dialog.submit
# The clone asks over its dialog, and no overlay of the clone hides the question.
expect dialog.title Sign in to 127.0.0.1:$port
expect dialog.message Personal Access Token (PAT)
gone dialog.explanation
gone busy
wait field:username
wait field:password
focused field:username
disabled dialog.submit
snapshot $out/33-sign-in
type field:username ada
type field:password $password
wait dialog.submit
snapshot $out/33-sign-in-typed
key return
expect toolbar.repository r
gone dialog.title
run test -f $tmp/asked/r/asked.txt
# A URL that names the username: the dialog asks for the password alone, and Escape cancels.
run git -C $tmp/asked/r remote set-url origin http://ada@127.0.0.1:$port/r.git
menubar menubar.remote.fetch
expect dialog.title Sign in to 127.0.0.1:$port
wait field:password
gone field:username
focused field:password
snapshot $out/34-sign-in-password
key escape
gone dialog.title
idle
gone dialog.title
# The questions of ssh.
run git -C $tmp/asked/r config core.sshCommand $tmp/fakessh/ssh
run git -C $tmp/asked/r remote set-url origin ssh://git@trust.example$tmp/http/r.git
menubar menubar.remote.fetch
expect dialog.title Trust trust.example?
expect dialog.message SHA256:uNiVztksCsDhcc0u9e8BujQXVUpKZIDTMczCvj3tD2s
expect dialog.submit Trust
snapshot $out/35-trust-host
click dialog.submit
gone dialog.title
run git -C $tmp/asked/r remote set-url origin ssh://git@key.example$tmp/http/r.git
menubar menubar.remote.fetch
expect dialog.title SSH Key Passphrase
expect dialog.message Enter the passphrase for the key ${cut_key}…
expect dialog.submit Unlock
focused field:passphrase
disabled dialog.submit
type field:passphrase $passphrase
wait dialog.submit
snapshot $out/36-passphrase
click dialog.submit
gone dialog.title
idle
gone dialog.title
run git -C $tmp/asked/r remote set-url origin ssh://git@other.example$tmp/http/r.git
menubar menubar.remote.fetch
expect dialog.title Git Asks
expect dialog.message git@other.example's password:
gone dialog.explanation
focused field:answer
type field:answer $answer
wait dialog.submit
snapshot $out/37-git-asks
click dialog.cancel
gone dialog.title
idle
gone dialog.title
quit
SCRIPT
GITDESK_STATE_DIR="$tmp/asking-state" GITDESK_RECORD="$out/asking.log" session
exec 3>&-
test "$(git -C "$tmp/asked/r" rev-parse origin/main)" = "$(git -C "$tmp/asked-source" rev-parse main)"
# The secure fields' text reached the core, which answered git with it, and is in no line of the log.
grep -q '"SignInDialog"' "$out/asking.log"
grep -q '"PassphraseDialog"' "$out/asking.log"
test "$(grep -c -F -e "$password" -e "$passphrase" -e "$answer" "$out/asking.log")" = 0
}

# ---- the login shell's environment ----
part_login_shell() {
begin login-shell
numbers_repo
open_repo
# The app started as from the Dock, without PWD, asks the login shell SHELL names for its
# environment (docs/adr/0310-git-runs-with-the-environment-a-terminal-has.md). The shell is a
# script of the part's, which reads no profile of the person at this Mac: it says how it was run,
# prints a greeting first, as a profile may, and sets GIT_SSH_COMMAND to an ssh of the part's,
# which says it ran and runs git's command on this machine. A fetch from origin over ssh runs it.
git init -q --bare "$tmp/remote.git"
git push -q "$tmp/remote.git" main
git remote add origin "ssh://git@login.example$tmp/remote.git"
cat > "$tmp/login-shell" <<SH
#!/bin/sh
echo "\$1" > "$tmp/login-shell.ran"
echo "Welcome to the login shell"
export GIT_SSH_COMMAND="$tmp/ssh"
exec /bin/sh -c "\$2"
SH
cat > "$tmp/ssh" <<SSH
#!/bin/sh
for word; do host="\$command"; command="\$word"; done
echo "\$host" >> "$tmp/ssh.ran"
exec sh -c "git \${command#git-}"
SSH
chmod +x "$tmp/login-shell" "$tmp/ssh"
# The app as from the Dock, $tmp/from-the-dock, with the login shell $1.
from_the_dock() {
    cat > "$tmp/from-the-dock" <<SH
#!/bin/sh
unset PWD
export SHELL="$1"
exec "$app" "\$@"
SH
    chmod +x "$tmp/from-the-dock"
}
from_the_dock "$tmp/login-shell"
cat > "$tmp/script" <<SCRIPT
wait changes.filesLabel
menubar menubar.remote.fetch
idle
gone dialog.title
quit
SCRIPT
app="$tmp/from-the-dock" session
test "$(cat "$tmp/login-shell.ran")" = -ilc
grep -qx git@login.example "$tmp/ssh.ran"
test "$(git rev-parse origin/main)" = "$(git -C "$tmp/remote.git" rev-parse main)"
# A login shell whose profile hangs: zsh, interactive as -i makes it, which ignores SIGTERM, with a
# profile of the part's that says its pid and waits to open a FIFO no one writes. The app opens its
# window after five seconds, and leaves no shell behind.
mkdir "$tmp/zdot"
mkfifo "$tmp/hang.fifo"
cat > "$tmp/zdot/.zprofile" <<ZSH
echo \$\$ > "$tmp/hung-shell.pid"
read line < "$tmp/hang.fifo"
ZSH
cat > "$tmp/hung-shell" <<SH
#!/bin/sh
ZDOTDIR="$tmp/zdot" exec /bin/zsh "\$@"
SH
chmod +x "$tmp/hung-shell"
from_the_dock "$tmp/hung-shell"
cat > "$tmp/script" <<SCRIPT
wait changes.filesLabel
quit
SCRIPT
app="$tmp/from-the-dock" session
shell="$(cat "$tmp/hung-shell.pid")"
left=0
if ps -p "$shell" -o comm= | grep -q zsh; then
    left=1
    # The shell this part started is let go: it opens the FIFO, which this write opens too, and ends.
    echo > "$tmp/hang.fifo"
fi
test "$left" = 0
}

# ---- a reopen, by the Dock ----
part_reopen() {
begin reopen
numbers_repo
open_repo
# A click on the icon in the Dock while the app runs: with the window minimized, AppKit brings it
# back and the shell sends nothing; with the last window closed, the shell sends the app's New
# Window, which opens the window of no repository, and that window alone.
cat > "$tmp/script" <<SCRIPT
rows changes.files 1
minimize
minimized 1
reopen
minimized 0
rows changes.files 1
key cmd+w
gone changes.files
reopen
wait blank.addLocal
title No Repository
snapshot $out/reopen-no-window
quit
SCRIPT
GITDESK_RECORD="$out/reopen.log" session
test "$(grep -c '"action":"window.new"' "$out/reopen.log")" = 1
}

# ---- a quit at the start ----
part_quit_at_start() {
begin quit-at-start
numbers_repo
open_repo
cp "$tmp/state/state.json" "$tmp/saved.json"
# A git whose version takes three seconds holds the start, which reads it first: ⌘Q comes while
# it runs, twice, and the app ends once the core has ended the session
# (docs/adr/0265-a-quit-runs-the-machines-quit-operation-whatever-blocks.md).
mkdir "$tmp/bin"
cat > "$tmp/bin/git" <<GIT
#!/bin/sh
for word; do [ "\$word" = --version ] && sleep 3; done
exec $(command -v git) "\$@"
GIT
chmod +x "$tmp/bin/git"
cat > "$tmp/script" <<SCRIPT
quit
quit
wait the.app.did.not.end.at.the.quit
SCRIPT
PATH="$tmp/bin:$PATH" GITDESK_RECORD="$out/quit-at-start.log" session
# The core took the first quit while the start ran, before a window opened; the second was the
# same quit, on its way, so the shell sent no other. The save saved nothing over the windows
# saved, as the start had read no state.
test "$(grep -c '"action":"app.quit"' "$out/quit-at-start.log")" = 1
test "$(grep -c -e '"State.Windows"' -e '"Op.OpenWindow"' "$out/quit-at-start.log")" = 0
cmp "$tmp/state/state.json" "$tmp/saved.json"
}

# ---- a quit that waits for the work that runs ----
part_quit_waits() {
begin quit-waits
numbers_repo
open_repo
git clone -q "$tmp/repo" "$tmp/other"
echo other > "$tmp/other/other.txt"
# A hook that holds each commit until $tmp/go is there, at most 30 seconds: a commit in each of two
# windows, and ⌘Q waits for both, as a quit stops a fetch but runs a write to its end
# (docs/adr/0319-the-header-words-why-an-app-cant-start-and-a-quit-lists-its-work.md). The hook
# is git's global config, which nothing but the commits runs.
holding_hook pre-commit
git config --global core.hooksPath "$tmp/hooks"
cat > "$tmp/script" <<SCRIPT
wait changes.filesLabel
type commit.summary Add new
wait commit.submit
click commit.submit
wait busy.doing
$(add_in_new_window "$tmp/other")
gone blank.addLocal
expect toolbar.repository other
type commit.summary Add other
wait commit.submit
click commit.submit
wait busy.doing
quit
wait busy.heading
expect busy.heading GitDesk quits once this work is done:
expect busy.call.0 Committing
expect busy.call.1 Committing
gone busy.call.2
gone busy.cancel
$(light_and_dark $out/37z-quit-waits-light $out/37z-quit-waits-dark)
run touch $tmp/go
wait the.app.did.not.end.at.the.quit
SCRIPT
session
# The app ended after the go, once both commits were made, not before the overlay was looked at.
test -e "$tmp/go"
test "$(git log -1 --format=%s)" = "Add new"
test "$(git -C "$tmp/other" log -1 --format=%s)" = "Add other"
}

part_drive() {
begin drive
published_repo
# A commit of feature with a line wider than the diff, which the drive drags and scrolls sideways,
# and a file of more lines than the area Files shows, whose lines the drive scrolls down, each
# wide enough to reach past the middle of its lines.
printf 'word%03d ' $(seq 1 120) > long.txt
seq 1 300 | sed 's/.*/& & & & & & & & & & & & & & & & & & & & & & & &/' > many.txt
git add long.txt many.txt
git commit -qm "Add a long line"
long="$(git rev-parse HEAD)"
# A patch of a commit no branch has, which the drive applies.
git checkout -q -b patched
echo patched > patched.txt
git add patched.txt
git commit -qm "Add a patched file"
git format-patch -q -1 --stdout > "$tmp/patched.patch"
git checkout -q -
git branch -q -D patched
open_repo
driven_session drive.log
trap 'pkill -P "$driven" 2> /dev/null || true; pkill -x TextEdit || true' EXIT
give shot
# TextEdit comes in front of GitDesk, as an editor does at Open in Editor: a click on GitDesk's
# window makes it active again, as a person's does, and selects the row History of the sidebar.
echo note > "$tmp/note.txt"
open -a TextEdit "$tmp/note.txt"
in_front() { lsappinfo info -only name "$(lsappinfo front)" | grep -q "\"$1\""; }
await "TextEdit did not come in front" in_front TextEdit
# The points of the pictures, which a person finds by their looks, the part finds by their names
# (`place`, which scrolls a row of the sidebar into view): the row History of the sidebar; the
# titles Branch and View of the menu bar; the branch main in the sidebar, under feature. An item of
# a menu is found from where its menu opens, which an item added after it does not move: Changes,
# the first area of View, which opens under its title, at the menu bar's foot, twice the height of
# a title's middle; and Rename… of a branch's menu, which opens where the branch was clicked.
point() { give place "$1"; }
give click $(point sidebar.history)
grep -q '"action":"area.select","payload":{"AreaChoice":{"area":"history"' "$out/drive.log"
# A click on a title of the menu bar while another menu is open opens that menu, whose item
# Changes then selects the Changes again.
give click $(point Branch)
set -- $(point View)
give click "$1" "$2"
give click $(($1 + 33)) $(($2 * 2 + 71))
grep -q '"action":"area.select","payload":{"AreaChoice":{"area":"changes"' "$out/drive.log"
set -- $(point sidebar.refs/heads/main)
give right-click "$1" "$2"
give click $(($1 + 45)) $(($2 + 71))
give type trunk-2
give key return
# A double click on the renamed branch checks it out, as a person's does: Switch Branch of the
# dialog that asks what becomes of the changes leaves them on feature. Return presses it: a
# dialog's buttons lie where the window's size puts them, which the screen's bounds.
give double-click $(point sidebar.refs/heads/trunk-2)
give key return
checked_out() { test "$(git symbolic-ref --short HEAD)" = "$1"; }
await "the double click checked out no trunk-2" checked_out trunk-2
# A drag of feature's commit from its history onto the branch trunk-2 of the sidebar drops it
# there, as a hand's does: the commit is picked onto trunk-2.
give click $(point sidebar.refs/heads/feature)
set -- $(point "commit:$long") $(point sidebar.refs/heads/trunk-2)
give drag "$1" "$2" "$3" "$4"
# The branch $1's last commit has the summary $2.
last_commit() { test "$(git log -1 --format=%s "$1")" = "$2"; }
await "the drag picked no commit onto trunk-2" last_commit trunk-2 "Add a long line"
# The part of a picture around a point, <width> by <height> points, as $tmp/<name>.png: crop <x> <y>
# <width> <height> <picture> <name>.
crop() { sips -c "$4" "$3" --cropOffset $(($2 - $4 / 2)) $(($1 - $3 / 2)) "$5" --out "$tmp/$6.png" > /dev/null; }
# The wheel scrolls the commit's diff sideways, to the long line's end and back: the picture after
# each, once the scrollers faded, is another, and then the first again. The pictures are compared
# in the diff alone, 400 points wide and 600 high around its middle, which the window of a driven
# session holds within the diff: the history beside it shows the commits' ages, which a minute
# passing between the pictures changes.
give click $(point "commit:$long")
give click $(point commitFile:long.txt)
set -- $(point diff.lines)
give scroll "$1" "$2" 0 0
sleep 2
crop "$1" "$2" 400 600 "$(give shot)" before
give scroll "$1" "$2" 0 400
sleep 2
crop "$1" "$2" 400 600 "$(give shot)" right
give scroll "$1" "$2" 0 -400
sleep 2
crop "$1" "$2" 400 600 "$(give shot)" back
if cmp -s "$tmp/before.png" "$tmp/right.png"; then
    echo "smoke: drive: the scroll to the right moved nothing" >&2
    return 1
fi
cmp -s "$tmp/before.png" "$tmp/back.png" || {
    echo "smoke: drive: the scroll to the left did not come back" >&2
    return 1
}
# The wheel scrolls the lines of a file in the area Files down and back up: HEAD, trunk-2, has the
# picked commit's many.txt. The pictures are compared in their lines' text, 90 points wide around
# the middle of the lines in sight, as the gutter's numbers drawn again may differ in a pixel's
# shade.
give click $(point sidebar.files)
give click $(point treeFile:many.txt)
set -- $(point files.lines)
give scroll "$1" "$2" 0
sleep 2
before="$(give shot)"
give scroll "$1" "$2" 400
sleep 2
down="$(give shot)"
give scroll "$1" "$2" -400
sleep 2
back="$(give shot)"
crop "$1" "$2" 90 600 "$before" before
crop "$1" "$2" 90 600 "$down" down
crop "$1" "$2" 90 600 "$back" back
if cmp -s "$tmp/before.png" "$tmp/down.png"; then
    echo "smoke: drive: the scroll over a file's lines moved nothing" >&2
    return 1
fi
cmp -s "$tmp/before.png" "$tmp/back.png" || {
    echo "smoke: drive: the scroll up over a file's lines did not come back" >&2
    return 1
}
# Apply Patch… of the menu Branch, picked as a hand picks it from the keyboard, its name typed in
# the open menu and Return, opens the app's own sheet in place of the system's panel, which a
# driven session's picture holds as white and which takes no key of it. Its field starts with the
# folder the session started in, the repository's: the patch's path in it typed after that, Return
# applies the patch, after which git has its commit on trunk-2.
mkdir incoming
mv "$tmp/patched.patch" incoming/0001-Add-a-patched-file.patch
give click $(point Branch)
give type "Apply Patch"
give key return
give type incoming/0001-Add-a-patched-file.patch
give key return
await "Apply Patch… applied no patch" last_commit trunk-2 "Add a patched file"
give end
wait "$driven"
test "$(cat "$tmp/pictures/ended")" = 0
trap - EXIT
pkill -x TextEdit || true
# A picture of each command but `place`, a line of the log of each, and the rename in git.
test "$(ls "$tmp/pictures"/*.png | wc -l)" -eq 35
test "$(grep -c . "$tmp/pictures/commands.log")" -eq 50
git rev-parse --verify -q refs/heads/trunk-2 > /dev/null
test -z "$(git rev-parse --verify -q refs/heads/main || true)"
}

# ---- choose-panel (docs/architecture-macos-shell.md) ----
part_choose_panel() {
begin choose-panel
numbers_repo
git init -q -b main "$tmp/other"
open_repo
# A driven session, as in the part drive: Add Local Repository… by its key, and the Choose… of its
# field, which opens the app's sheet over the dialog, its field starting with the folder the
# session started in, the repository's. The folder typed after that is picked by Return, which
# the dialog's field takes; a second Return adds it, which the state the session leaves names.
driven_session choose-panel.log
trap 'pkill -P "$driven" 2> /dev/null || true' EXIT
give shot > /dev/null
give key cmd+o > /dev/null
give click $(give place field:path.choose) > /dev/null
give place drivenPanel.path > /dev/null
cp "$(give type ../other)" "$out/31a-choose-panel.png"
give key return > /dev/null
await "the folder picked reached no field" grep -qF "$tmp/other" "$out/choose-panel.log"
cp "$(give shot)" "$out/31b-choose-panel-picked.png"
give key return > /dev/null
give end > /dev/null
wait "$driven"
test "$(cat "$tmp/pictures/ended")" = 0
trap - EXIT
grep -rqF "$tmp/other" "$tmp/state"
# The dialog's field took the path from the sheet, not the keys typed.
if grep -qF '"../other"' "$out/choose-panel.log"; then
    echo "smoke: choose-panel: the dialog's field took the keys typed into the sheet" >&2
    return 1
fi
}

# Another GitDesk of this user, such as the app of another worktree, takes the activation and the
# clipboard from the one a part drives: no part starts beside one. One of another user's session
# takes neither.
alone() {
    others="$(pgrep -x -U "$(id -u)" GitDesk || true)"
    [ -z "$others" ] && return
    echo "smoke: $part: another GitDesk runs, which a part does not start beside:" >&2
    ps -o pid=,command= -p $others >&2
    return 1
}

# A driven session on the sample $drive (at the top): the sample built in the folder of the part
# `session`, the onboarding finished and the repository added in a first session, and the app on
# it, which takes the commands of gitdesk-drive from $out/drive until `end`, or until none came
# for 10 minutes; then the check of the sample's tasks, as $out/drive/check.txt. The app starts in
# the sample's folder, which a file panel of the session starts in (Drive.swift). On this display
# with a <dir>, the folder of the session is named in <dir>, as the host names it for a run in
# the second user's session, and <dir> gets the check and `ended` at the end.
if [ -n "$drive" ]; then
    part=drive attempt=1
    # <dir> says the session ended however it ends, before the app started as well.
    [ -z "$drive_dir" ] ||
        trap 'status=$?; rm -f "$drive_dir/session"; cp "$out/drive/check.txt" "$drive_dir/" 2> /dev/null || true
            echo "$status" > "$drive_dir/ended"' EXIT
    alone
    begin session
    identity
    "$sample_repos" build "$tmp/samples" "$drive"
    open_repo "$tmp/samples/$drive"
    mkdir "$out/drive"
    if [ -n "$drive_dir" ]; then
        echo "$out/drive" > "$drive_dir/session"
        echo "drive: give the session commands with $drive_client $drive_dir <command>"
    fi
    (cd "$tmp/samples/$drive" && GITDESK_UI_DRIVE="$out/drive" "$app")
    "$sample_repos" check "$tmp/samples" "$drive" > "$out/drive/check.txt"
    cat "$out/drive/check.txt"
    echo "ok: $out"
    exit 0
fi

# Each part chosen, in a subshell of its own, which a failure ends, and in a process group of its
# own, which is ended after it: what the part started and left, a session among them, ends before
# the next part starts, so that a part that failed leaves no GitDesk that `alone` refuses the next
# for. The ERR trap reaches the part's functions (-E) and says the command that failed. A part that
# failed keeps its folder, and the run goes on with the next; its end names each part that failed
# and the command that runs those alone, and ends with 1. A part whose session failed after
# another app was made active (the UI script's exit code $disturbed) runs again from nothing,
# three times at most: the app that took the activation closed a popover or a menu, and the part
# failed by that and not by the app. What no part can pass with ends the run at once, with the
# parts that failed before it: another GitDesk that runs (`alone`), and an interrupt, which ends
# the part's group first.
disturbed=86
failures= group=
set -E

# The process group of the part that ran, ended: asked to end, and killed where something of it
# still runs after 5 seconds, then waited for, 5 seconds at most.
end_group() {
    [ -n "$group" ] || return 0
    kill -TERM -- "-$group" 2> /dev/null || true
    for signal in KILL -; do
        tries=0
        while pgrep -g "$group" > /dev/null && [ "$tries" -lt 50 ]; do
            tries=$((tries + 1))
            sleep 0.1
        done
        [ "$signal" = - ] || kill -"$signal" -- "-$group" 2> /dev/null || true
    done
    group=
}

# The parts that failed, and the command that runs them alone.
name_failures() {
    [ -n "$failures" ] || return 0
    echo "smoke: the parts that failed:$failures; the run is in $out; they run alone by" \
        "zig build smoke --$failures" >&2
}

trap 'end_group; exit 130' INT
trap 'end_group; exit 143' TERM
trap 'end_group; exit 129' HUP
trap 'status=$?; end_group; [ "$status" -eq 0 ] || [ -z "${part:-}" ] ||
    { echo "smoke: the run ended at the part $part; the run is in $out" >&2; name_failures; }' EXIT
for part in $chosen; do
    started=$(date +%s)
    attempt=1
    while :; do
        alone
        set -m
        (
            set -e
            trap 'failed $? "$BASH_COMMAND"' ERR
            "part_$(echo "$part" | tr - _)"
        ) &
        group=$!
        set +m
        status=0
        wait "$group" || status=$?
        end_group
        [ "$status" -eq "$disturbed" ] && [ "$attempt" -lt 3 ] || break
        echo "smoke: $part was disturbed by another app; it runs again" >&2
        attempt=$((attempt + 1))
    done
    if [ "$status" -eq 0 ]; then
        echo "smoke: $part passed in $(($(date +%s) - started)) s"
    else
        echo "smoke: $part failed in $(($(date +%s) - started)) s, with exit code $status; it is in $out/$part" >&2
        failures="$failures $part"
    fi
done
part=
if [ -n "$failures" ]; then
    name_failures
    exit 1
fi
echo "ok: $out"
