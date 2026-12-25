// The menus: those of a menu view or a foldout of the machine, and the menu bar. An item is
// there, or enabled, while the event offers its action. The words are the core's, but for those
// of the platform: the app, File, Edit, Format, Font, View, Window and Help menus and their standard items,
// Finder and the default program (ADR 0098).

import AppKit
import CGitDesk

/// An item of the menu of a view that the menu bar has too, most for what is selected: its title, the
/// identifier of the view's item (`menu.<id>`), its action and what it sends. The menu bar's item
/// is `menubar.<action>`.
struct SharedItem {
    let title: String
    let id: String
    let action: gd_action_id
    let send: Send
}

/// An item of a remote's menu that the menu bar has for each remote, which sends its action with
/// the remote. The menu bar's item is `menubar.<action>.<remote>`.
struct SharedRemoteItem {
    let title: String
    let id: String
    let action: gd_action_id
    let send: SendWith<gd_Remote>
}

/// The groups of items the menu of a view and the menu bar share, each in its order, spelled once
/// (docs/adr/0259-the-menu-bar-acts-on-what-is-selected.md). An item a model words takes the
/// model's title in the view's menu, and the menu bar's while a main view's model words it.
@MainActor
enum SharedItems {
    /// A changed file's items that change the changes, Discard and Ignore worded by the count of the
    /// files they act on where a model words them; those that ignore their extensions, which a model
    /// words, follow them.
    static let changedFile = [
        SharedItem(title: text(GD_TEXT_discard_changes), id: "discard", action: GD_ACTION_changes_file_discard,
                   send: gd_send_changes_file_discard),
        SharedItem(title: text(GD_TEXT_stash_file), id: "stashFile", action: GD_ACTION_changes_file_stash,
                   send: gd_send_changes_file_stash),
        SharedItem(title: text(GD_TEXT_ignore_file), id: "ignore", action: GD_ACTION_changes_file_ignore,
                   send: gd_send_changes_file_ignore),
    ]
    /// The items of several changed files selected that include them in the next commit or leave
    /// them out.
    static let changedFiles = [
        SharedItem(title: text(GD_TEXT_include_selected_files), id: "includeSelected",
                   action: GD_ACTION_changes_files_include, send: gd_send_changes_files_include),
        SharedItem(title: text(GD_TEXT_exclude_selected_files), id: "excludeSelected",
                   action: GD_ACTION_changes_files_exclude, send: gd_send_changes_files_exclude),
    ]
    /// A file of the stash's item that brings its change back, the stash kept.
    static let stashFile = [
        SharedItem(title: text(GD_TEXT_restore_file), id: "restoreFile", action: GD_ACTION_stashFile_restore,
                   send: gd_send_stashFile_restore),
    ]
    /// A file's items that copy its path.
    static let filePath = [
        SharedItem(title: text(GD_TEXT_copy_path), id: "copyPath", action: GD_ACTION_file_copyPath,
                   send: gd_send_file_copyPath),
        SharedItem(title: text(GD_TEXT_copy_relative_path), id: "copyRelativePath",
                   action: GD_ACTION_file_copyRelativePath, send: gd_send_file_copyRelativePath),
    ]

    /// The items of `changedFile` and `filePath` that a model words by the count of the changed files
    /// they act on (`title(of:_:)`).
    static let counted = [GD_ACTION_changes_file_discard, GD_ACTION_changes_file_ignore, GD_ACTION_file_copyPath,
                          GD_ACTION_file_copyRelativePath]

    /// The title of an item of `changedFile` or `filePath` as `files` words it, by the count of the
    /// changed files it acts on; nil for an item they don't word, or where they word none.
    static func title(of item: SharedItem, _ files: gd_FilesItems) -> String? {
        let words: UnsafePointer<CChar>? = switch item.action {
        case GD_ACTION_changes_file_discard: files.discard
        case GD_ACTION_changes_file_ignore: files.ignore
        case GD_ACTION_file_copyPath: files.copyPath
        case GD_ACTION_file_copyRelativePath: files.copyRelativePath
        default: nil
        }
        return words.map { text($0) }.flatMap { $0.isEmpty ? nil : $0 }
    }
    /// The items of the diff's text that show more of the file or less.
    static let diffExpand = [
        SharedItem(title: text(GD_TEXT_expand_whole_file), id: "expandWholeFile",
                   action: GD_ACTION_diff_expandWholeFile, send: gd_send_diff_expandWholeFile),
        SharedItem(title: text(GD_TEXT_collapse_expanded_lines), id: "collapseExpanded",
                   action: GD_ACTION_diff_collapseExpanded, send: gd_send_diff_collapseExpanded),
    ]
    /// A commit's items that write a branch with it, cherry-picking it among them, the changes
    /// committed as its fixup or its squash and the autosquash that folds those in among them;
    /// Reorder counts the commits it moves, and Squash those it squashes, where a model words them.
    static let commitWrites = [
        SharedItem(title: text(GD_TEXT_amend_commit_ellipsis), id: "amend", action: GD_ACTION_commit_amend,
                   send: gd_send_commit_amend),
        SharedItem(title: text(GD_TEXT_reset_to_commit_ellipsis), id: "reset", action: GD_ACTION_commit_reset,
                   send: gd_send_commit_reset),
        SharedItem(title: text(GD_TEXT_checkout_commit), id: "checkoutCommit", action: GD_ACTION_commit_checkout,
                   send: gd_send_commit_checkout),
        SharedItem(title: text(GD_TEXT_reorder_commit), id: "reorder", action: GD_ACTION_commit_reorder,
                   send: gd_send_commit_reorder),
        SharedItem(title: text(GD_TEXT_squash_commits_ellipsis), id: "squash", action: GD_ACTION_commit_squash,
                   send: gd_send_commit_squash),
        SharedItem(title: text(GD_TEXT_edit_commit_message_ellipsis), id: "editMessage",
                   action: GD_ACTION_commit_editMessage, send: gd_send_commit_editMessage),
        SharedItem(title: text(GD_TEXT_create_fixup_commit), id: "createFixup", action: GD_ACTION_commit_createFixup,
                   send: gd_send_commit_createFixup),
        SharedItem(title: text(GD_TEXT_create_squash_commit), id: "createSquash", action: GD_ACTION_commit_createSquash,
                   send: gd_send_commit_createSquash),
        SharedItem(title: text(GD_TEXT_autosquash), id: "autosquash", action: GD_ACTION_history_autosquash,
                   send: gd_send_history_autosquash),
        SharedItem(title: text(GD_TEXT_revert_changes_in_commit), id: "revert", action: GD_ACTION_commit_revert,
                   send: gd_send_commit_revert),
        SharedItem(title: text(GD_TEXT_cherry_pick_commit_ellipsis), id: "cherryPick",
                   action: GD_ACTION_commit_cherryPick, send: gd_send_commit_cherryPick),
    ]
    /// A commit's items that make a branch or a tag of it; those that delete its tags, which a
    /// model words, follow them.
    static let commitMakes = [
        SharedItem(title: text(GD_TEXT_create_branch_from_commit_ellipsis), id: "createBranch",
                   action: GD_ACTION_commit_createBranch, send: gd_send_commit_createBranch),
        SharedItem(title: text(GD_TEXT_create_tag_ellipsis), id: "createTag", action: GD_ACTION_commit_createTag,
                   send: gd_send_commit_createTag),
    ]
    /// A commit's items of its files: shown as they were at it, as a ZIP, and its patch.
    static let commitFiles = [
        SharedItem(title: text(GD_TEXT_view_repository_at_commit), id: "viewFiles", action: GD_ACTION_commit_viewFiles,
                   send: gd_send_commit_viewFiles),
        SharedItem(title: text(GD_TEXT_export_as_zip_ellipsis), id: "exportZip", action: GD_ACTION_commit_exportZip,
                   send: gd_send_commit_exportZip),
        SharedItem(title: text(GD_TEXT_save_as_patch_ellipsis), id: "savePatch", action: GD_ACTION_commit_savePatch,
                   send: gd_send_commit_savePatch),
    ]
    /// A commit's items that copy its sha and its tag.
    static let commitCopies = [
        SharedItem(title: text(GD_TEXT_copy_sha), id: "copySha", action: GD_ACTION_commit_copySha,
                   send: gd_send_commit_copySha),
        SharedItem(title: text(GD_TEXT_copy_tag), id: "copyTag", action: GD_ACTION_commit_copyTag,
                   send: gd_send_commit_copyTag),
    ]
    /// An entry of the reflog's items: a branch made at its commit, and the current branch reset
    /// to it.
    static let reflogEntry = [
        SharedItem(title: text(GD_TEXT_create_branch_from_entry_ellipsis), id: "reflogCreateBranch",
                   action: GD_ACTION_reflog_createBranch, send: gd_send_reflog_createBranch),
        SharedItem(title: text(GD_TEXT_reset_to_entry_ellipsis), id: "reflogReset", action: GD_ACTION_reflog_reset,
                   send: gd_send_reflog_reset),
    ]
    /// The items of a remote's menu that act on it but Fetch, Remove… after a separator in each
    /// menu.
    static let remote = [
        SharedRemoteItem(title: text(GD_TEXT_rename_ellipsis), id: "renameRemote",
                         action: GD_ACTION_remote_rename_open, send: gd_send_remote_rename_open),
        SharedRemoteItem(title: text(GD_TEXT_edit_url_ellipsis), id: "editRemoteUrl",
                         action: GD_ACTION_remote_editUrl_open, send: gd_send_remote_editUrl_open),
        SharedRemoteItem(title: text(GD_TEXT_remove_ellipsis), id: "removeRemote",
                         action: GD_ACTION_remote_remove_open, send: gd_send_remote_remove_open),
    ]
    /// The items that add a repository, in the order of the list of repositories; File has them
    /// in its own order, each with its key.
    static let cloneRepository = SharedItem(title: text(GD_TEXT_clone_repository_ellipsis), id: "cloneRepository",
                                            action: GD_ACTION_repository_clone_open,
                                            send: gd_send_repository_clone_open)
    static let newRepository = SharedItem(title: text(GD_TEXT_new_repository_ellipsis), id: "newRepository",
                                          action: GD_ACTION_repository_create_open,
                                          send: gd_send_repository_create_open)
    static let addLocalRepository = SharedItem(title: text(GD_TEXT_add_local_repository_ellipsis),
                                               id: "addLocalRepository", action: GD_ACTION_repository_addLocal_open,
                                               send: gd_send_repository_addLocal_open)
    static let addRepository = [cloneRepository, newRepository, addLocalRepository]
    /// The items of a branch's menu that Branch has for the branch checked out, each in the order
    /// and with the key of its menu: Check Out, which the menu of a remote's branch has too, and
    /// Push Branch…, which the models name.
    static let checkOut = SharedItem(title: text(GD_TEXT_check_out), id: "checkOut",
                                     action: GD_ACTION_branch_checkoutSelected, send: gd_send_branch_checkoutSelected)
    static let renameBranch = SharedItem(title: text(GD_TEXT_rename_ellipsis), id: "renameBranch",
                                         action: GD_ACTION_branch_rename_open, send: gd_send_branch_rename_open)
    static let copyBranchName = SharedItem(title: text(GD_TEXT_copy_branch_name), id: "copyBranchName",
                                           action: GD_ACTION_branch_copyName, send: gd_send_branch_copyName)
    static let restack = SharedItem(title: text(GD_TEXT_restack), id: "restack", action: GD_ACTION_branch_restack,
                                    send: gd_send_branch_restack)
    static let pushBranch = SharedItem(title: text(GD_TEXT_push_branch_ellipsis), id: "pushBranch",
                                       action: GD_ACTION_branch_push_open, send: gd_send_branch_push_open)
    static let deleteBranch = SharedItem(title: text(GD_TEXT_delete_ellipsis), id: "deleteBranch",
                                         action: GD_ACTION_branch_delete_open, send: gd_send_branch_delete_open)
}

@MainActor
enum Menus {
    /// The views a menu draws: the menus of a changed file, a file of a commit, a file of the
    /// stash, a file of the area Files, a commit, a branch, a remote, a remote's branch, a worktree,
    /// a submodule, an entry of the reflog, a ref of the area Refs and the gutter and the text of a
    /// diff, the remote's menu, the
    /// strategies of the merge of a comparison, the options of the next commit, the commit
    /// templates, the list of repositories and the list of the branches to compare with.
    static func draws(_ view: gd_view_id) -> Bool {
        [GD_VIEW_ChangedFileContextMenu, GD_VIEW_CommittedFileContextMenu, GD_VIEW_StashFileContextMenu,
         GD_VIEW_TreeFileContextMenu, GD_VIEW_CommitContextMenu,
         GD_VIEW_BranchContextMenu, GD_VIEW_RemoteContextMenu, GD_VIEW_RemoteBranchContextMenu,
         GD_VIEW_WorktreeContextMenu, GD_VIEW_SubmoduleContextMenu, GD_VIEW_ReflogEntryContextMenu,
         GD_VIEW_RefContextMenu, GD_VIEW_DiffGutterContextMenu, GD_VIEW_DiffTextContextMenu,
         GD_VIEW_RemoteActionMenu, GD_VIEW_MergeStrategyMenu, GD_VIEW_CommitOptionsMenu,
         GD_VIEW_CommitTemplatesMenu, GD_VIEW_RepositoryListFoldout, GD_VIEW_CompareListFoldout].contains(view)
    }

    /// A menu of a view, and whether the user chose one of its items.
    @MainActor
    final class Open: NSObject, NSMenuDelegate {
        /// What an item sends, which it holds as its `representedObject`: an item clicked sends what
        /// it showed, though an event drew the menu's items again while it blinked.
        private final class Send: NSObject {
            let run: () -> Void
            init(_ run: @escaping () -> Void) { self.run = run }
        }

        let menu = NSMenu()
        private(set) var chosen = false
        /// Draws the items again from the event `shown`, while the menu is open, where its items
        /// follow what is typed into it; nil for a menu drawn once.
        var refresh: ((Shown) -> Void)?
        /// What runs as the menu opens.
        var opened: (() -> Void)?

        override init() {
            super.init()
            menu.delegate = self
            // An item is enabled unless it says otherwise.
            menu.autoenablesItems = false
        }

        /// Adds an item with the title `title` that runs `send`, if `shown` offers `action`; with
        /// `subtitle` under it and `badge` at its trailing end. Where `dims`, an item whose action is
        /// not offered is there and dimmed, as the guidelines let Copy be.
        func add(_ title: String, id: String, action: gd_action_id, in shown: Shown, on: Bool = false,
                 subtitle: String? = nil, badge: String? = nil, dims: Bool = false, send: @escaping () -> Void) {
            guard shown.can(action) || dims else { return }
            let item = NSMenuItem(title: title, action: #selector(picked(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = Send(send)
            item.identifier = NSUserInterfaceItemIdentifier(id)
            item.isEnabled = shown.can(action)
            item.explain(action, in: shown)
            item.state = on ? .on : .off
            item.subtitle = subtitle
            item.badge = badge.map { NSMenuItemBadge(string: $0) }
            menu.addItem(item)
        }

        /// Adds an item the menu bar shares, where `shown` offers its action, titled `title` where a
        /// model words it.
        func add(_ item: SharedItem, in shown: Shown, core: Core, title: String? = nil) {
            add(title ?? item.title, id: "menu.\(item.id)", action: item.action, in: shown) { core.send(item.send) }
        }

        /// Adds the items of a group the menu bar shares, each where `shown` offers its action, with
        /// the title `titled` gives it.
        func add(_ items: [SharedItem], in shown: Shown, core: Core, titled: (SharedItem) -> String = \.title) {
            for item in items { add(item, in: shown, core: core, title: titled(item)) }
        }

        /// The item that takes the place of the last one while Option is held, where its action is
        /// offered.
        func addAlternate(_ title: String, id: String, action: gd_action_id, in shown: Shown,
                          subtitle: String, send: @escaping () -> Void) {
            guard shown.can(action), menu.items.last?.isSeparatorItem == false else { return }
            add(title, id: id, action: action, in: shown, subtitle: subtitle, send: send)
            guard let item = menu.items.last else { return }
            item.isAlternate = true
            item.keyEquivalentModifierMask = .option
        }

        /// Adds the items `build` adds as the submenu `title`, where it adds any.
        func addSubmenu(_ title: String, id: String, build: () -> Void) {
            let start = menu.items.count
            build()
            let items = Array(menu.items[start...])
            guard !items.isEmpty else { return }
            items.forEach(menu.removeItem)
            let submenu = NSMenu(title: title)
            submenu.autoenablesItems = false
            items.forEach(submenu.addItem)
            let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            parent.identifier = NSUserInterfaceItemIdentifier(id)
            parent.submenu = submenu
            menu.addItem(parent)
        }

        /// A separator, where items come before it.
        func separate() {
            if let last = menu.items.last, !last.isSeparatorItem { menu.addItem(.separator()) }
        }

        /// Takes away a separator at the end, where no item came after it.
        func trim() {
            if let last = menu.items.last, last.isSeparatorItem { menu.removeItem(last) }
        }

        /// A dimmed item that says `title` and does nothing.
        func note(_ title: String, id: String) {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            item.identifier = NSUserInterfaceItemIdentifier(id)
            item.isEnabled = false
            menu.addItem(item)
        }

        /// Takes away the items after `kept`, the first of the menu, which has nothing to send.
        func removeItems(after kept: NSMenuItem) {
            while let last = menu.items.last, last !== kept { menu.removeItem(last) }
        }

        /// Closes the menu and runs `send`, as a choice of one of its items does.
        func choose(_ send: () -> Void) {
            chosen = true
            menu.cancelTracking()
            send()
        }

        func menuWillOpen(_: NSMenu) {
            opened?()
        }

        @objc private func picked(_ item: NSMenuItem) {
            chosen = true
            (item.representedObject as? Send)?.run()
        }
    }

    static func make(_ shown: Shown, core: Core) -> Open {
        let open = Open()
        // The menu is the top view: it reads its own entry.
        let top = shown.top
        if let model = gd_model_ChangedFileContextMenu(top)?.pointee {
            // Its items act on its file, or on the files selected where it is one of several, as the
            // model words them; the core withholds the items of one file there, which are absent.
            let files = model.fileItems
            let titled = { (item: SharedItem) in SharedItems.title(of: item, files) ?? item.title }
            for item in SharedItems.changedFile {
                open.add([item], in: shown, core: core, titled: titled)
                // The files checked, beside the file alone.
                if item.action == GD_ACTION_changes_file_stash {
                    open.add(text(GD_TEXT_stash_checked_files), id: "menu.stashChecked",
                             action: GD_ACTION_changes_stashChecked, in: shown) {
                        core.send(gd_send_changes_stashChecked)
                    }
                }
            }
            // The folders that hold the file, the deepest first, after Ignore File, as GitHub
            // Desktop's menu has them; none for a file at the top of the working tree.
            open.addSubmenu(text(GD_TEXT_ignore_folder), id: "menu.ignoreFolder") {
                for item in list(model.ignoreFolders, model.ignoreFolders_len) {
                    let folder = text(item.folder)
                    open.add(text(item.title), id: "menu.ignoreFolder:\(folder)",
                             action: GD_ACTION_changes_file_ignoreFolder, in: shown) {
                        core.send(folder, gd_send_changes_file_ignoreFolder)
                    }
                }
            }
            // An item for each extension of the files, as GitHub Desktop's menu has them.
            for item in list(files.ignoreExtensions, files.ignoreExtensions_len) {
                let ext = text(item.extension)
                open.add(text(item.title), id: "menu.ignoreExtension:\(ext)",
                         action: GD_ACTION_changes_file_ignoreExtension, in: shown) {
                    core.send(ext, gd_send_changes_file_ignoreExtension)
                }
            }
            // Track with Git LFS, or Untrack, of the file and of its extension, as the model words
            // them: beside the items that ignore it, as both write a file of git's rules for paths.
            open.add(text(model.lfs), id: "menu.lfs", action: GD_ACTION_changes_file_lfs, in: shown) {
                core.send(gd_send_changes_file_lfs)
            }
            if let lfsExtension = optional(model.has_lfsExtension, model.lfsExtension) {
                open.add(lfsExtension, id: "menu.lfsExtension", action: GD_ACTION_changes_file_lfsExtension,
                         in: shown) { core.send(gd_send_changes_file_lfsExtension) }
            }
            // Include Selected Files and Exclude Selected Files, of several files selected, in a group
            // of their own, as GitHub Desktop parts them from the rest.
            open.separate()
            open.add(SharedItems.changedFiles, in: shown, core: core)
            open.separate()
            fileItems(open, shown: shown, core: core, files: files)
        } else if let model = gd_model_DiffGutterContextMenu(top)?.pointee {
            // The item of the lines counts them; rows without a changed line have the hunk's alone.
            if let discardLines = optional(model.has_discardLines, model.discardLines) {
                open.add(discardLines, id: "menu.discardLines", action: GD_ACTION_diff_line_discard, in: shown) {
                    core.send(gd_send_diff_line_discard)
                }
            }
            // The run of changed lines the rows stand in, worded by the model, where it holds more.
            if let discardRun = optional(model.has_discardRun, model.discardRun) {
                open.add(discardRun, id: "menu.discardRun", action: GD_ACTION_diff_run_discard, in: shown) {
                    core.send(gd_send_diff_run_discard)
                }
            }
            open.add(text(GD_TEXT_discard_hunk_ellipsis), id: "menu.discardHunk", action: GD_ACTION_diff_hunk_discard,
                     in: shown) { core.send(gd_send_diff_hunk_discard) }
            // Over the diff of a commit, the commit its params name.
            if shown.can(GD_ACTION_commit_copySha) || shown.can(GD_ACTION_commit_copyTag) { open.separate() }
            open.add(SharedItems.commitCopies, in: shown, core: core)
        } else if shown.view == GD_VIEW_DiffTextContextMenu {
            // Copy, dimmed with no text selected, and Select All of the side clicked, in the
            // platform's words; showing the whole file, or hiding again what that showed.
            let side = gd_view_params_DiffTextContextMenu(top)
                .flatMap { optional($0.pointee.has_side, $0.pointee.side) }
            open.add(localized("Copy"), id: "menu.copy", action: GD_ACTION_diff_copy, in: shown, dims: true) {
                core.send(gd_send_diff_copy)
            }
            open.add(localized("Select All"), id: "menu.selectAll", action: GD_ACTION_diff_text_selectAll, in: shown) {
                core.send(gd_DiffTextSide(side: side), gd_send_diff_text_selectAll)
            }
            open.separate()
            open.add(SharedItems.diffExpand, in: shown, core: core)
        } else if shown.view == GD_VIEW_CommittedFileContextMenu || shown.view == GD_VIEW_TreeFileContextMenu {
            fileItems(open, shown: shown, core: core)
        } else if shown.view == GD_VIEW_StashFileContextMenu {
            open.add(SharedItems.stashFile, in: shown, core: core)
        } else if let model = gd_model_CommitContextMenu(top)?.pointee {
            commitItems(open, model, shown: shown, core: core)
        } else if shown.view == GD_VIEW_BranchContextMenu {
            // Checking the branch out; renaming it, copying its name, pinning or unpinning it and
            // exporting its files; deleting it. The global actions act on the branch of the menu while it is open.
            open.add(SharedItems.checkOut, in: shown, core: core)
            open.add(text(GD_TEXT_checkout_in_new_worktree_ellipsis), id: "menu.checkoutInWorktree",
                     action: GD_ACTION_branch_checkoutInWorktree, in: shown) {
                core.send(gd_send_branch_checkoutInWorktree)
            }
            open.separate()
            open.add(SharedItems.renameBranch, in: shown, core: core)
            open.add(SharedItems.copyBranchName, in: shown, core: core)
            open.add(text(GD_TEXT_pin), id: "menu.pinBranch", action: GD_ACTION_branch_pin, in: shown) {
                core.send(gd_send_branch_pin)
            }
            open.add(text(GD_TEXT_unpin), id: "menu.unpinBranch", action: GD_ACTION_branch_unpin, in: shown) {
                core.send(gd_send_branch_unpin)
            }
            let model = gd_model_BranchContextMenu(top)?.pointee
            // The branch it is stacked on, or none, the one it is on checked.
            if let model {
                open.addSubmenu(text(GD_TEXT_parent_branch), id: "menu.parentBranch") {
                    for item in list(model.parents, model.parents_len) {
                        let pick = ParentPick(item)
                        open.add(pick.title, id: "menu.parentBranch:\(pick.parent ?? "")",
                                 action: GD_ACTION_branch_parent_set, in: shown, on: pick.checked) {
                            pick.send(core)
                        }
                    }
                }
            }
            // The branch and those under it onto their parents, where one of them is not on its
            // parent's tip.
            open.add(SharedItems.restack, in: shown, core: core)
            // The branch pushed to a remote and a branch on it picked in a sheet, which names the
            // branch, as Tower's has it.
            if let model { open.add(SharedItems.pushBranch, in: shown, core: core, title: text(model.pushBranch)) }
            // Of a branch of a kind of git-flow's, its Finish, which names it, as Tower's has it.
            if let finish = model.flatMap({ optional($0.has_gitFlowFinish, $0.gitFlowFinish) }) {
                open.add(finish, id: "menu.gitFlowFinish", action: GD_ACTION_gitflow_finish_open, in: shown) {
                    core.send(gd_send_gitflow_finish_open)
                }
            }
            open.add(text(GD_TEXT_export_as_zip_ellipsis), id: "menu.exportZip", action: GD_ACTION_branch_exportZip,
                     in: shown) { core.send(gd_send_branch_exportZip) }
            open.separate()
            open.add(SharedItems.deleteBranch, in: shown, core: core)
        } else if shown.view == GD_VIEW_RemoteContextMenu {
            // Fetching the remote, named as the core words it; renaming it and editing its URL;
            // removing it, each sent with the remote of the menu's params.
            if let model = gd_model_RemoteContextMenu(top)?.pointee {
                open.add(text(model.fetch), id: "menu.fetchRemote", action: GD_ACTION_remote_fetchRemote,
                         in: shown) { core.send(gd_send_remote_fetchRemote) }
                open.separate()
            }
            let remote = gd_view_params_RemoteContextMenu(top).map { text($0.pointee.remote) } ?? ""
            for (index, item) in SharedItems.remote.enumerated() {
                if index == SharedItems.remote.count - 1 { open.separate() }
                open.add(item.title, id: "menu.\(item.id)", action: item.action, in: shown) {
                    core.send(remote, item.send)
                }
            }
        } else if shown.view == GD_VIEW_RemoteBranchContextMenu {
            // Checking out the local branch that tracks it, or one made for it; copying its name, the
            // remote's before it. The menu's actions act on its branch.
            open.add(SharedItems.checkOut, in: shown, core: core)
            open.separate()
            open.add(SharedItems.copyBranchName, in: shown, core: core)
        } else if let model = gd_model_RemoteActionMenu(top)?.pointee {
            open.add(text(model.fetch.title), id: "menu.fetch", action: GD_ACTION_remote_fetch, in: shown,
                     subtitle: optional(model.fetch.has_description, model.fetch.description)) {
                core.send(gd_send_remote_fetch)
            }
            open.add(text(model.forcePush.title), id: "menu.forcePush", action: GD_ACTION_remote_forcePush, in: shown,
                     subtitle: optional(model.forcePush.has_description, model.forcePush.description)) {
                core.send(gd_send_remote_forcePush)
            }
        } else if let model = gd_model_RepositoryListFoldout(top)?.pointee {
            // The filter at the top, over the repositories it shows, which follow each keystroke
            // while the menu is open.
            let filter = MenuFilter(open: open, text: text(model.filter), id: "repositoryList.filter") { typed in
                core.send(typed, gd_send_repositoryList_filter)
            }
            filter.show(GD_ACTION_repositoryList_filter, in: shown) { [unowned open] shown in
                repositoryItems(open, filter: filter, shown: shown, core: core)
            }
        } else if let model = gd_model_CompareListFoldout(top)?.pointee {
            // The same: the filter over the branches it shows.
            let filter = MenuFilter(open: open, text: text(model.filter), id: "compareList.filter") { typed in
                core.send(typed, gd_send_compareList_filter)
            }
            filter.show(GD_ACTION_compareList_filter, in: shown) { [unowned open] shown in
                compareItems(open, filter: filter, shown: shown, core: core)
            }
        } else if shown.view == GD_VIEW_WorktreeContextMenu {
            // Switching to the worktree, absent on the one open, and renaming it, absent on the main
            // worktree; removing it and showing its folder.
            open.add(text(GD_TEXT_switch_to_worktree), id: "menu.switchWorktree", action: GD_ACTION_worktree_switch,
                     in: shown) { core.send(gd_send_worktree_switch) }
            open.add(text(GD_TEXT_rename_ellipsis), id: "menu.renameWorktree",
                     action: GD_ACTION_worktree_rename_open, in: shown) { core.send(gd_send_worktree_rename_open) }
            open.separate()
            open.add(text(GD_TEXT_remove_ellipsis), id: "menu.removeWorktree", action: GD_ACTION_worktree_remove,
                     in: shown) { core.send(gd_send_worktree_remove) }
            open.add(localized("Show in Finder"), id: "menu.showInFinder", action: GD_ACTION_worktree_showInFinder,
                     in: shown) {
                core.send(gd_send_worktree_showInFinder)
            }
        } else if shown.view == GD_VIEW_SubmoduleContextMenu {
            // Opening it in a window of its own, absent on one not initialized; updating it.
            open.add(text(GD_TEXT_open_in_new_window), id: "menu.openSubmodule", action: GD_ACTION_submodule_open,
                     in: shown) { core.send(gd_send_submodule_open) }
            open.separate()
            open.add(text(GD_TEXT_update_submodule), id: "menu.updateSubmodule", action: GD_ACTION_submodule_update,
                     in: shown) { core.send(gd_send_submodule_update) }
            open.separate()
            open.add(text(GD_TEXT_remove_ellipsis), id: "menu.removeSubmodule", action: GD_ACTION_submodule_remove,
                     in: shown) { core.send(gd_send_submodule_remove) }
        } else if shown.view == GD_VIEW_ReflogEntryContextMenu {
            // A branch made at the entry's commit; the current branch reset to it, absent while
            // something waits.
            open.add(SharedItems.reflogEntry, in: shown, core: core)
        } else if shown.view == GD_VIEW_RefContextMenu {
            // A ref's full name copied, and the SHA of what it points at, absent where it points at
            // none.
            open.add(text(GD_TEXT_copy_ref_name), id: "menu.copyRefName", action: GD_ACTION_ref_copyName,
                     in: shown) { core.send(gd_send_ref_copyName) }
            open.add(text(GD_TEXT_copy_sha), id: "menu.copyRefSha", action: GD_ACTION_ref_copySha,
                     in: shown) { core.send(gd_send_ref_copySha) }
        } else if let model = gd_model_MergeStrategyMenu(top)?.pointee {
            for choice in list(model.strategies, model.strategies_len) {
                let strategy = choice.strategy
                open.add(text(gd_MergeStrategy_text(language, strategy)), id: "strategy:\(strategy.rawValue)",
                         action: GD_ACTION_merge_strategy_select, in: shown, on: choice.selected != 0,
                         subtitle: text(choice.description)) {
                    core.send(gd_MergeStrategyChoice(strategy: strategy), gd_send_merge_strategy_select)
                }
            }
        } else if let model = gd_model_CommitOptionsMenu(top)?.pointee {
            // The options of the next commit in the model's words, each checked while it is on.
            for item in list(model.items, model.items_len) {
                let option = item.option
                open.add(text(item.label), id: "commitOption:\(option.rawValue)",
                         action: GD_ACTION_commitOptions_toggle, in: shown, on: item.on != 0) {
                    core.send(gd_CommitOptionToggle(option: option), gd_send_commitOptions_toggle)
                }
            }
        } else if let model = gd_model_CommitTemplatesMenu(top)?.pointee {
            // The templates by their names, git's first, then Edit Templates… after a separator. A
            // pick replaces the message, which ⌘Z brings back
            // (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
            for (place, item) in list(model.items, model.items_len).enumerated() {
                let pick = item.pick
                open.add(text(item.name), id: "commitTemplate:\(place)", action: GD_ACTION_commitTemplate_pick,
                         in: shown) {
                    TemplateUndo.register(shown, core: core)
                    core.send(pick, gd_send_commitTemplate_pick)
                }
            }
            open.separate()
            open.add(text(GD_TEXT_edit_templates_ellipsis), id: "commitTemplates.edit",
                     action: GD_ACTION_commitTemplates_edit, in: shown) { core.send(gd_send_commitTemplates_edit) }
        }
        // No menu ends in a separator, where the core withholds the items of its last group.
        open.trim()
        return open
    }

    /// The items of the list of repositories under its filter, drawn again from each event while
    /// the list is open: the repositories the filter shows by name, with their folder under it,
    /// the one open checked, or the core's sentence while it shows none; after them, a group that
    /// adds one, as GitHub Desktop's Add button under its list offers, in its order and in the
    /// File menu's words (docs/decisions.md).
    private static func repositoryItems(_ open: Open, filter: MenuFilter, shown: Shown, core: Core) {
        guard let model = gd_model_RepositoryListFoldout(shown.top)?.pointee else { return }
        open.removeItems(after: filter.item)
        let current = optional(model.has_current, model.current)
        filter.first = nil
        if let path = optional(model.has_returnPicks, model.returnPicks), shown.can(GD_ACTION_repository_select) {
            filter.first = { core.send(path, gd_send_repository_select) }
        }
        // The groups' sections, each under a header with its name, Other last; one with none
        // while no group holds a repository (ADR 0296).
        for (place, section) in list(model.sections, model.sections_len).enumerated() {
            if let header = optional(section.has_header, section.header) {
                if place > 0 { open.separate() }
                let item = NSMenuItem.sectionHeader(title: text(header))
                item.identifier = NSUserInterfaceItemIdentifier("repositoryList.header:\(place)")
                open.menu.addItem(item)
            }
            repositoryRows(open, section: section, current: current, shown: shown, core: core)
        }
        if model.noneFound != 0 { open.note(text(GD_TEXT_no_repository_found), id: "repositoryList.noneFound") }
        open.separate()
        open.add(SharedItems.addRepository, in: shown, core: core)
        // Edit Groups… opens the settings at the pane Repositories, as Edit Templates… ends the menu
        // of the commit templates.
        open.separate()
        open.add(text(GD_TEXT_edit_groups_ellipsis), id: "repositoryList.editGroups",
                 action: GD_ACTION_repositoryList_editGroups, in: shown) {
            core.send(gd_send_repositoryList_editGroups)
        }
        open.trim()
    }

    /// The rows of the repositories of one section of the list, each with its alternate.
    private static func repositoryRows(_ open: Open, section: gd_RepositorySection, current: String?, shown: Shown,
                                       core: Core) {
        for repository in list(section.repositories, section.repositories_len) {
            let path = text(repository.path)
            open.add(text(repository.name), id: "repository:\(path)", action: GD_ACTION_repository_select,
                     in: shown, on: path == current, subtitle: path) {
                core.send(path, gd_send_repository_select)
            }
            // With Option held, the row opens the repository in a window of its own.
            open.addAlternate(text(repository.inNewWindow), id: "repository.newWindow:\(path)",
                              action: GD_ACTION_repository_openInNewWindow, in: shown, subtitle: path) {
                core.send(path, gd_send_repository_openInNewWindow)
            }
        }
    }

    /// The items of the list of the branches to compare with under its filter, drawn again from each
    /// event while the list is open: the branches the filter shows by name, their counts against the
    /// current branch as each one's badge, as GitHub Desktop's rows have them, the one compared
    /// checked, or the core's sentence while it shows none; after a separator End Comparison while a
    /// comparison is shown. A row and End Comparison send the history's actions, which close the
    /// list first.
    private static func compareItems(_ open: Open, filter: MenuFilter, shown: Shown, core: Core) {
        guard let model = gd_model_CompareListFoldout(shown.top)?.pointee else { return }
        let history = shown.drawing(shown.main)
        open.removeItems(after: filter.item)
        let compared = optional(model.has_compared, model.compared)
        filter.first = nil
        if let name = optional(model.has_returnPicks, model.returnPicks), history.can(GD_ACTION_compare_branch_select) {
            filter.first = { core.send(name, gd_send_compare_branch_select) }
        }
        for branch in list(model.branches, model.branches_len) {
            let name = text(branch.name)
            open.add(name, id: "compareBranch:\(name)", action: GD_ACTION_compare_branch_select, in: history,
                     on: name == compared, badge: optional(branch.has_badge, branch.badge)) {
                core.send(name, gd_send_compare_branch_select)
            }
        }
        if model.noneFound != 0 { open.note(text(GD_TEXT_no_branch_found), id: "compareList.noneFound") }
        open.separate()
        open.add(text(GD_TEXT_end_comparison_item), id: "compareList.end", action: GD_ACTION_compare_clear,
                 in: history) {
            core.send(gd_send_compare_clear)
        }
        open.trim()
    }

    /// The items of a file's menu that copy its path and open it: the core's words, those that copy
    /// as `files` words them for the changed files they act on, and the platform's for Finder and the
    /// default program.
    private static func fileItems(_ open: Open, shown: Shown, core: Core, files: gd_FilesItems? = nil) {
        open.add(SharedItems.filePath, in: shown, core: core) { item in
            files.flatMap { SharedItems.title(of: item, $0) } ?? item.title
        }
        open.separate()
        open.add(localized("Reveal in Finder"), id: "menu.reveal", action: GD_ACTION_file_reveal, in: shown) {
            core.send(gd_send_file_reveal)
        }
        open.add(text(GD_TEXT_open_in_editor), id: "menu.openInEditor", action: GD_ACTION_file_openInEditor,
                 in: shown) {
            core.send(gd_send_file_openInEditor)
        }
        open.add(localized("Open with Default Program"), id: "menu.openDefault", action: GD_ACTION_file_openDefault,
                 in: shown) { core.send(gd_send_file_openDefault) }
        // Left out while the settings name no diff tool.
        open.add(text(GD_TEXT_open_in_diff_tool), id: "menu.openInDiffTool", action: GD_ACTION_file_openInDiffTool,
                 in: shown) { core.send(gd_send_file_openInDiffTool) }
        open.add(text(GD_TEXT_show_file_history), id: "menu.fileHistory", action: GD_ACTION_file_history, in: shown) {
            core.send(gd_send_file_history)
        }
    }

    /// The items of a commit's menu, in three groups, as the guidelines have about three: those that
    /// write a branch with the commit, cherry-picking it among them; those that make a branch or a
    /// tag of it; and those that take it out of GitDesk, to a file or by copying its sha or its tag.
    private static func commitItems(_ open: Open, _ model: gd_CommitMenuModel, shown: Shown, core: Core) {
        // Reorder counts the commits it moves, and Squash those it squashes, in the model's words.
        open.add(SharedItems.commitWrites, in: shown, core: core) { item in
            switch item.action {
            case GD_ACTION_commit_reorder: text(model.reorder)
            case GD_ACTION_commit_squash: text(model.squash)
            default: item.title
            }
        }
        open.separate()
        // The core gives Create Branch the menu's commit as the start of the branch.
        open.add(SharedItems.commitMakes, in: shown, core: core)
        if let deleteTag = optional(model.has_deleteTag, model.deleteTag) {
            open.add(deleteTag, id: "menu.deleteTag", action: GD_ACTION_tag_delete, in: shown) {
                core.send(gd_send_tag_delete)
            }
        }
        // A commit with several tags has an item per tag too.
        for item in list(model.deleteTags, model.deleteTags_len) {
            let tag = text(item.tag)
            open.add(text(item.title), id: "menu.deleteTag:\(tag)", action: GD_ACTION_tag_deleteOne, in: shown) {
                core.send(tag, gd_send_tag_deleteOne)
            }
        }
        open.separate()
        // Its files as they were, as a ZIP and its patch, or that of the commits selected with it,
        // then the files of each of its tags, beside copying.
        open.add(SharedItems.commitFiles, in: shown, core: core)
        for item in list(model.exportTags, model.exportTags_len) {
            let tag = text(item.tag)
            open.add(text(item.title), id: "menu.exportZip:\(tag)", action: GD_ACTION_tag_exportZip, in: shown) {
                core.send(tag, gd_send_tag_exportZip)
            }
        }
        open.add(SharedItems.commitCopies, in: shown, core: core)
        // Its author's commits alone, last, as Show File History ends a file's menu: an action of
        // the history under the menu, which the core closes first.
        if let author = optional(model.has_authorCommits, model.authorCommits) {
            let email = text(author.author)
            open.separate()
            open.add(text(author.title), id: "menu.authorCommits", action: GD_ACTION_history_author,
                     in: shown.drawing(shown.main)) {
                core.send(gd_send_history_author) { text in gd_AuthorChoice(author: text(email)) }
            }
        }
    }
}

/// The undo of a pick of a commit template: the message the commit form held before comes back
/// with ⌘Z, as the person's edits of its two fields, as a text field undoes an edit
/// (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md). It goes, dimming Undo, once
/// its message no longer stands: when the core replaces the message after the pick, as a commit
/// and a reset do, and when the window's form closes or shows another repository, as another area
/// and another repository have it.
@MainActor
final class TemplateUndo {
    /// The undos of picks not taken back nor gone, each of its window.
    private static var live: [TemplateUndo] = []
    private weak var undo: UndoManager?
    private let window: UInt64
    private let repository: String?
    /// The message the form showed at the last event of its window, and how many edits of it the
    /// core had then: a message changed with no edit was replaced by the core.
    private var message: [String]
    private var edits: UInt64
    /// Whether the pick has replaced the message, which it does first.
    private var picked = false

    private init(undo: UndoManager, window: UInt64, repository: String?, form: (message: [String], edits: UInt64)) {
        self.undo = undo
        self.window = window
        self.repository = repository
        message = form.message
        edits = form.edits
    }

    /// The pick of a template from the menu of `shown`, which is about to be sent, is undone by
    /// sending the message its commit form holds.
    static func register(_ shown: Shown, core: Core) {
        guard let undo = NSApp.keyWindow?.undoManager, let form = commitForm(shown) else { return }
        let pick = TemplateUndo(undo: undo, window: shown.c.id, repository: shown.sidebarRepository, form: form)
        live.append(pick)
        let before = form.message
        undo.registerUndo(withTarget: pick) { pick in
            pick.drop()
            core.edit(GD_FORM_CommitMessageForm, before[0], gd_edit_CommitMessageForm_summary)
            core.edit(GD_FORM_CommitMessageForm, before[1], gd_edit_CommitMessageForm_description)
        }
        undo.setActionName(text(GD_TEXT_commit_templates))
    }

    /// Follows an event of a window with the picks of its form.
    static func follow(_ shown: Shown) {
        for pick in live where pick.window == shown.c.id {
            pick.follow(shown)
        }
    }

    private func follow(_ shown: Shown) {
        guard undo != nil, let form = TemplateUndo.commitForm(shown), shown.sidebarRepository == repository else {
            return drop()
        }
        defer { (message, edits) = form }
        guard form.message != message, form.edits == edits else { return }
        if picked { drop() } else { picked = true }
    }

    private func drop() {
        undo?.removeAllActions(withTarget: self)
        TemplateUndo.live.removeAll { $0 === self }
    }

    /// The summary and the description of the commit form of the window of `shown`, and how many
    /// edits of it the core had; nil where no view of the window has the form.
    private static func commitForm(_ shown: Shown) -> (message: [String], edits: UInt64)? {
        for place in (0..<shown.c.stack_len).reversed() {
            guard let form = shown.c.stack[place].form?.pointee, form.form_id == GD_FORM_CommitMessageForm,
                  let fields = form.fields?.assumingMemoryBound(to: gd_CommitMessageFields.self).pointee
            else { continue }
            return ([optional(fields.has_summary, fields.summary) ?? "",
                     optional(fields.has_description, fields.description) ?? ""], form.edits)
        }
        return nil
    }
}

/// An item of the submenu Parent Branch: it sends `branch.parent.set` with its branch and the
/// parent it stacks it on, or none.
final class ParentPick: NSObject {
    let branch: String
    let parent: String?
    let title: String
    let checked: Bool

    /// What an item shows and sends, by which the menu bar knows its items changed.
    struct Key: Equatable {
        let branch: String
        let parent: String?
        let title: String
        let checked: Bool
    }

    var key: Key { Key(branch: branch, parent: parent, title: title, checked: checked) }

    init(_ item: gd_BranchParentItem) {
        branch = text(item.branch)
        parent = optional(item.has_parent, item.parent)
        title = text(item.title)
        checked = item.checked != 0
    }

    @MainActor
    func send(_ core: Core) {
        core.send(gd_send_branch_parent_set) { text in
            let (hasParent, parent) = text.optional(self.parent)
            return gd_BranchParentPick(branch: text(branch), has_parent: hasParent, parent: parent)
        }
    }
}

/// The filter at the top of a list a menu shows, the repositories' or the branches' to compare
/// with: a search field in an item of its own, with the core's placeholder "Filter", which takes
/// the focus as the list opens, its text selected, as GitHub Desktop's does. It sends its text at
/// each keystroke, the list's items under it are drawn again from each event while the menu is
/// open, and Return picks the first row the list shows while it has a text, as GitHub Desktop's
/// Enter does (docs/decisions.md).
@MainActor
final class MenuFilter: NSObject, NSSearchFieldDelegate {
    let field = NSSearchField()
    let item = NSMenuItem()
    /// Picks the row Return picks, the model's `returnPicks`: the first the list shows, where the
    /// filter has a text but white space; nil where Return picks none.
    var first: (() -> Void)?
    private unowned let open: Menus.Open
    private let sends: (String) -> Void
    private var sent: String

    /// The filter of the menu `open`, with the text `text`, whose field has the identifier `id`;
    /// `sends` sends a text typed.
    init(open: Menus.Open, text: String, id: String, sends: @escaping (String) -> Void) {
        self.open = open
        self.sends = sends
        sent = text
        super.init()
        field.placeholderString = GitDesk.text(GD_TEXT_filter)
        field.setAccessibilityIdentifier(id)
        field.stringValue = text
        field.sendsSearchStringImmediately = true
        field.delegate = self
        field.target = self
        field.action = #selector(searched)
        // The field is inset as a menu's items are, in a view as wide as the menu's rows.
        let box = NSView(frame: NSRect(x: 0, y: 0, width: 280, height: 32))
        field.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(field)
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            field.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
            field.centerYAnchor.constraint(equalTo: box.centerYAnchor),
        ])
        box.autoresizingMask = .width
        item.view = box
        item.identifier = NSUserInterfaceItemIdentifier("\(id)Item")
    }

    /// Puts the filter at the top of the menu, enabled while `shown` offers `action`, with the rows
    /// `rows` draws under it from this event and from each while the menu is open; it takes the
    /// focus as the menu opens.
    func show(_ action: gd_action_id, in shown: Shown, rows: @escaping (Shown) -> Void) {
        field.isEnabled = shown.can(action)
        open.menu.addItem(item)
        // The menu keeps the filter, which keeps the menu unowned.
        open.opened = { self.focus() }
        open.refresh = rows
        rows(shown)
    }

    /// The field takes the focus, its text selected, once the menu's window shows.
    func focus() {
        RunLoop.performOnMain { [weak self] in
            guard let field = self?.field else { return }
            field.window?.makeFirstResponder(field)
            field.currentEditor()?.selectAll(nil)
        }
    }

    func controlTextDidChange(_: Notification) {
        send()
    }

    /// The field's action: its clear button empties it, which sends the empty text.
    @objc private func searched() {
        send()
    }

    /// Return picks the row the core says it picks, where it says one.
    func control(_: NSControl, textView _: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.insertNewline(_:)) else { return false }
        if let first { open.choose(first) }
        return true
    }

    /// Sends the text of the field, unless it was sent last.
    private func send() {
        guard field.stringValue != sent else { return }
        sent = field.stringValue
        sends(field.stringValue)
    }
}

/// The menu bar. Its items send actions through the shell, which enables each while the event
/// offers its action; an item has GitHub Desktop's key on macOS, but where the guidelines leave
/// that key to the system, to Control or to a standard command, and an item GitHub Desktop lacks
/// may have a key of its own (docs/ux/macos-conventions.md, "Keyboard shortcuts"). Each item that
/// sends an action has the identifier `menubar.<action>`, for the script that drives the app; an
/// item of an area adds the area: `menubar.area.select.changes`.
@MainActor
enum MainMenu {
    struct Entry {
        /// What choosing the item does.
        enum Does {
            /// Sends the action, with the payload it builds.
            case send((Core) -> Void)
            /// Sends what the item picked of a submenu the models fill carries.
            case pick((Core, NSMenuItem) -> Void)
            /// Moves the focus in the window: the item is enabled while the event offers `action`,
            /// which the control it focuses sends.
            case focus((Shell) -> Void)
        }

        let action: gd_action_id
        let does: Does
        /// The area `area.select` goes to: the item is enabled while the model's sidebar lists it.
        var area: gd_Area?
        /// The part of the sidebar the item shows or hides: it is checked while the model's sidebar
        /// says it is shown.
        var section: gd_SidebarSection?
        /// What of the history's model checks the item, an option of the history: with no history
        /// shown, it is not.
        var history: ((gd_HistoryModel) -> Bool)?
        /// What of the issues' model checks the item, their layout: with no issues shown, it is not.
        var issues: ((gd_IssuesModel) -> Bool)?
        /// Whether the item has a checkmark, which the model sets.
        var checks: Bool { section != nil || history != nil || issues != nil }
        /// What the window does once the item sent its action: the graph's zoom, whose scale is the
        /// shell's.
        var then: ((Shell) -> Void)?

        init(action: gd_action_id, send: @escaping (Core) -> Void, area: gd_Area? = nil,
             section: gd_SidebarSection? = nil, history: ((gd_HistoryModel) -> Bool)? = nil,
             issues: ((gd_IssuesModel) -> Bool)? = nil, then: ((Shell) -> Void)? = nil) {
            self.action = action
            does = .send(send)
            self.area = area
            self.section = section
            self.history = history
            self.issues = issues
            self.then = then
        }

        init(action: gd_action_id, pick: @escaping (Core, NSMenuItem) -> Void) {
            self.action = action
            does = .pick(pick)
        }

        init(action: gd_action_id, focus: @escaping (Shell) -> Void) {
            self.action = action
            does = .focus(focus)
        }
    }

    /// The items of Issue › Move to: the detail's workflow states for the issue selected, on the
    /// board, the graph and the list alike, where the event offers its move.
    static func moveTargets(_ shown: Shown) -> [CardMenu.Target] {
        guard shown.can(GD_ACTION_issue_move), let model = gd_model_IssuesView(shown.main)?.pointee,
              let issue = optional(model.has_issue, model.issue) else { return [] }
        return CardMenu.targets(issue)
    }

    /// The items that send an action, by their tag, which is the index here plus one.
    private static var entries: [Entry] = []

    /// Adds the entry of `action` that items of a submenu the models fill send, with what the item
    /// picked carries, and returns its tag.
    private static func pickEntry(_ action: gd_action_id, _ pick: @escaping (Core, NSMenuItem) -> Void) -> Int {
        entries.append(Entry(action: action, pick: pick))
        return entries.count
    }

    /// Branch › Update from {default}, whose title the models of the main views give.
    private static var updateFromDefault: NSMenuItem?

    /// The entry of an item of the menu bar, nil for an item of the platform.
    static func entry(of item: NSMenuItem) -> Entry? {
        item.tag > 0 && item.tag <= entries.count ? entries[item.tag - 1] : nil
    }

    /// Branch › Check Out, whose title the models of the main views give.
    private static var checkOut: NSMenuItem?

    /// Branch › Git-Flow › Finish, whose title the models of the main views give.
    private static var gitFlowFinish: NSMenuItem?

    /// Branch › Push Branch, whose title the models of the main views give.
    private static var pushBranch: NSMenuItem?

    /// View › Hide Blame or Show Blame, whose title the model of the area Files gives.
    private static var blameToggle: NSMenuItem?

    /// View › Hide Issue Details or Show Issue Details, whose title the model of the issues gives.
    private static var detailToggle: NSMenuItem?

    /// The event the menu bar was rendered with last, or none where `renderedNone`: one rendered
    /// again is skipped, as each item validated renders the menu bar with the key window's.
    private static weak var rendered: Shown?
    private static var renderedNone = false

    /// Words the items a model names: that of the main view at the bottom of every stack, from its
    /// entry, under a view over it too. With no such main view, as with no window, the items have
    /// the core's words alone: "Update from Default Branch" and "Check Out". An event the menu bar
    /// was rendered with last is not rendered again.
    static func render(_ shown: Shown?) {
        if let shown { if shown === rendered { return } } else if renderedNone { return }
        rendered = shown
        renderedNone = shown == nil
        if let shown { TemplateUndo.follow(shown) }
        let main = shown?.main
        let model = shown?.repository
        updateFromDefault?.title = model?.updateFromDefault ?? text(GD_TEXT_update_from_default_branch)
        checkOut?.title = model?.checkoutSelected ?? SharedItems.checkOut.title
        gitFlowFinish?.title = model?.gitFlowFinish ?? text(GD_TEXT_finish_branch_ellipsis)
        pushBranch?.title = model?.pushBranch ?? SharedItems.pushBranch.title
        // The items for what is selected: the changes word those that act on the files selected by
        // their count and those that ignore their extensions, the history Reorder, Squash and the
        // one that deletes tags (ADR 0259).
        let changes = main.flatMap { gd_model_ChangesView($0) }?.pointee
        for (item, shared) in counted {
            item.title = changes.flatMap { SharedItems.title(of: shared, $0.fileItems) } ?? shared.title
        }
        renderIgnoreExtensions(changes.map { Array(list($0.fileItems.ignoreExtensions,
                                                        $0.fileItems.ignoreExtensions_len)) } ?? [])
        lfs?.title = changes.flatMap { optional($0.has_lfs, $0.lfs) } ?? text(GD_TEXT_track_with_git_lfs)
        lfsExtension?.title = changes.flatMap { optional($0.has_lfsExtension, $0.lfsExtension) }
            ?? text(GD_TEXT_lfs_extension_of_selected)
        renderIgnoreFolders(changes.map { Array(list($0.ignoreFolders, $0.ignoreFolders_len)) } ?? [])
        let history = main.flatMap { gd_model_HistoryView($0) }?.pointee
        reorder?.title = history.map { text($0.reorder) } ?? text(GD_TEXT_reorder_commit)
        squash?.title = history.map { text($0.squash) } ?? text(GD_TEXT_squash_commits_ellipsis)
        deleteTag?.title = history.flatMap { optional($0.has_deleteTag, $0.deleteTag) } ?? text(GD_TEXT_delete_tag)
        blameToggle?.title = main.flatMap { gd_model_FilesView($0) }.map { text($0.pointee.blameItem) }
            ?? text(GD_TEXT_hide_blame)
        detailToggle?.title = main.flatMap { gd_model_IssuesView($0) }.map { text($0.pointee.detailToggle) }
            ?? text(GD_TEXT_hide_issue_details)
        renderParents(model?.parentBranches ?? [])
        renderRemotes(model?.remotes ?? [])
        renderMoves(shown.map(moveTargets) ?? [])
        renderSort(main.flatMap { gd_model_IssuesView($0) }?.pointee)
    }

    /// A submenu the models fill, of an item of the menu bar: with nothing to show, the item has no
    /// submenu and is dimmed. Its items are made again only where what they show changed, as the
    /// menu bar is rendered with each event of the key window, and with it and with none in turn
    /// while a menu tracks.
    @MainActor
    final class ModelSubmenu<Item: Equatable> {
        /// The item that holds the submenu, made with the menu bar.
        var item: NSMenuItem?
        /// The tag of the entry its items send, where they send one entry.
        var tag = 0
        private var shown: [Item] = []

        /// Shows `shown`, in a submenu `build` makes for the item that holds it.
        func show(_ shown: [Item], build: (NSMenuItem) -> NSMenu) {
            guard let item, shown != self.shown || (item.submenu == nil) != shown.isEmpty else { return }
            self.shown = shown
            item.submenu = shown.isEmpty ? nil : build(item)
        }
    }

    /// View › Sort Issues By, its items those of the order of the issues' model (`IssueSortMenu`),
    /// each enabled while the event offers what it sends, and present while issues are shown. Its
    /// items are not made while a menu tracks: the items validated then render the menu bar with
    /// the key window's event and with none in turn, each another than the one rendered last, and
    /// a submenu made again each time stalls the window server on Darwin 27.2. They are made once
    /// the last menu has ended tracking.
    private static let sortIssues = ModelSubmenu<IssueSortMenu.Item>()
    /// The tags of the entries of the four actions of the order.
    private static var sortTags: [(action: gd_action_id, tag: Int)] = []
    /// The menus that track, and the items of the order that wait for them to end.
    private static var tracking: Set<ObjectIdentifier> = []
    private static var sortWaits: [IssueSortMenu.Item]?

    private static func renderSort(_ model: gd_IssuesModel?) {
        let items = IssueSortMenu.items(model, titled: false)
        guard tracking.isEmpty else {
            sortWaits = items
            return
        }
        showSort(items)
    }

    /// Follows the menus that track, and makes the order's items that waited once none does.
    private static func followTracking() {
        let center = NotificationCenter.default
        center.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { note in
            // The queue is the main one, where the menu tracks.
            let menu = (note.object as? NSMenu).map(ObjectIdentifier.init)
            MainActor.assumeIsolated { if let menu { tracking.insert(menu) } }
        }
        center.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main) { note in
            let menu = (note.object as? NSMenu).map(ObjectIdentifier.init)
            MainActor.assumeIsolated {
                if let menu { tracking.remove(menu) }
                guard tracking.isEmpty, let waiting = sortWaits else { return }
                sortWaits = nil
                showSort(waiting)
            }
        }
    }

    private static func showSort(_ items: [IssueSortMenu.Item]) {
        sortIssues.show(items) { sortItem in
            let submenu = NSMenu(title: text(GD_TEXT_sort_issues_by))
            IssueSortMenu.add(items, to: submenu, prefix: "menubar.") { sort in
                pickItem("", under: sortItem, tag: sortTags.first { $0.action == sort.action }?.tag ?? 0,
                         carrying: IssueSortPick(sort))
            }
            return submenu
        }
    }

    /// An item titled `title` that the models make, in the submenu of `parent` or beside it, which
    /// sends the entry of `tag` with what it carries, `value`, through `parent`'s target; dimmed,
    /// with no action, where it doesn't `send`.
    private static func pickItem(_ title: String, under parent: NSMenuItem, tag: Int, carrying value: Any?,
                                 sends: Bool = true) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: sends ? #selector(Windows.menuBarItem(_:)) : nil, keyEquivalent: "")
        item.target = parent.target
        item.tag = tag
        item.representedObject = value
        return item
    }

    /// Issue › Move to, its items the columns for the issue selected (`moveTargets`).
    private static let moveTo = ModelSubmenu<CardMenu.Target>()

    private static func renderMoves(_ targets: [CardMenu.Target]) {
        moveTo.show(targets) { parent in
            CardMenu.moveTo(targets, id: "menubar.issue.move.to") { move in
                pickItem("", under: parent, tag: moveTo.tag, carrying: move.map(MovePick.init), sends: move != nil)
            }
        }
    }

    /// Branch › Parent Branch, its items those the model of the main view gives for the branch
    /// checked out.
    private static let parentBranch = ModelSubmenu<ParentPick.Key>()

    private static func renderParents(_ picks: [ParentPick]) {
        parentBranch.show(picks.map(\.key)) { parent in
            let submenu = NSMenu(title: text(GD_TEXT_parent_branch))
            for pick in picks {
                let item = pickItem(pick.title, under: parent, tag: parentBranch.tag, carrying: pick)
                item.state = pick.checked ? .on : .off
                item.identifier = NSUserInterfaceItemIdentifier("menubar.branch.parent.set.\(pick.parent ?? "")")
                submenu.addItem(item)
            }
            return submenu
        }
    }

    /// Branch › Ignore Folder (Add to .gitignore), its items the folders that hold the changed file
    /// selected, as the changes' model lists them.
    private static let ignoreFolder = ModelSubmenu<FolderPick>()

    /// An item of Ignore Folder: the folder it sends and its title.
    private struct FolderPick: Equatable {
        let folder: String
        let title: String
    }

    private static func renderIgnoreFolders(_ items: [gd_FolderItem]) {
        let shown = items.map { FolderPick(folder: text($0.folder), title: text($0.title)) }
        ignoreFolder.show(shown) { parent in
            let submenu = NSMenu(title: text(GD_TEXT_ignore_folder))
            for pick in shown {
                let item = pickItem(pick.title, under: parent, tag: ignoreFolder.tag, carrying: pick.folder)
                item.identifier = NSUserInterfaceItemIdentifier("menubar.changes.file.ignoreFolder.\(pick.folder)")
                submenu.addItem(item)
            }
            return submenu
        }
    }

    /// Repository › Remotes, an item for each remote the model of the main view lists, whose
    /// submenu has the items of a remote's menu that act on it but Fetch: Rename…, Edit URL… and
    /// Remove…, each sending its action with the remote.
    private static let remotes = ModelSubmenu<String>()
    /// The items of a remote's submenu, each with the tag of its entry.
    private static var remoteItems: [(item: SharedRemoteItem, tag: Int)] = []

    private static func renderRemotes(_ shown: [String]) {
        remotes.show(shown) { parent in
            let submenu = NSMenu(title: text(GD_TEXT_remotes))
            for remote in shown {
                let actions = NSMenu(title: remote)
                for (index, entry) in remoteItems.enumerated() {
                    // Remove… after a separator, as in a remote's menu.
                    if index == remoteItems.count - 1 { actions.addItem(.separator()) }
                    let item = pickItem(entry.item.title, under: parent, tag: entry.tag, carrying: remote)
                    item.identifier = NSUserInterfaceItemIdentifier(
                        "menubar.\(text(gd_action_name(entry.item.action))).\(remote)")
                    actions.addItem(item)
                }
                let item = NSMenuItem(title: remote, action: nil, keyEquivalent: "")
                item.identifier = NSUserInterfaceItemIdentifier("menubar.remotes.\(remote)")
                item.submenu = actions
                submenu.addItem(item)
            }
            return submenu
        }
    }

    /// Branch › Ignore All *.txt Files (Add to .gitignore) and the items of the other extensions after
    /// it, each the extension of the changed files selected the changes' model lists in its place;
    /// the first says `ignore_extension_of_selected`, dimmed, while it lists none, and the others
    /// are hidden while it lists fewer. Each is made once, the first time the model lists that many,
    /// and after that only titled and hidden, as an item validated may render the menu bar with
    /// another event and a menu changed while it is validated may stall.
    private static var ignoreExtensions: [NSMenuItem] = []
    private static var ignoreExtensionsShown: [ExtensionPick] = []
    /// Makes the item of the extension in place `index`, after the one before it.
    private static var makeIgnoreExtension: ((Int) -> NSMenuItem)?

    /// An item of Ignore All … Files: the extension it sends and its title.
    private struct ExtensionPick: Equatable {
        let ext: String
        let title: String
    }

    private static func renderIgnoreExtensions(_ items: [gd_ExtensionItem]) {
        let shown = items.map { ExtensionPick(ext: text($0.extension), title: text($0.title)) }
        guard shown != ignoreExtensionsShown, let first = ignoreExtensions.first else { return }
        ignoreExtensionsShown = shown
        if let make = makeIgnoreExtension {
            while ignoreExtensions.count < shown.count { ignoreExtensions.append(make(ignoreExtensions.count)) }
        }
        first.title = shown.first?.title ?? text(GD_TEXT_ignore_extension_of_selected)
        first.representedObject = shown.first?.ext
        first.action = shown.isEmpty ? nil : #selector(Windows.menuBarItem(_:))
        for (index, item) in ignoreExtensions.enumerated().dropFirst() {
            let pick = index < shown.count ? shown[index] : nil
            item.isHidden = pick == nil
            item.title = pick?.title ?? ""
            item.representedObject = pick?.ext
            item.identifier = NSUserInterfaceItemIdentifier(
                "menubar.changes.file.ignoreExtension:\(pick?.ext ?? String(index))")
        }
    }

    /// Branch's and File's items that the changes' model words by the count of the files selected:
    /// Discard Changes…, Ignore File, Copy File Path and Copy Relative File Path.
    private static var counted: [(item: NSMenuItem, shared: SharedItem)] = []

    /// Branch › Track with Git LFS and Track All *.psd Files with Git LFS, or their Untrack.
    private static var lfs: NSMenuItem?
    private static var lfsExtension: NSMenuItem?
    /// Commit › Reorder Commit, Squash Commits… and Delete Tag, whose titles the models of the main
    /// views give.
    private static var reorder: NSMenuItem?
    private static var squash: NSMenuItem?
    private static var deleteTag: NSMenuItem?

    /// Whether the entry can be chosen in `shown`: the event offers its action, and the sidebar of
    /// the model of the main view lists its area.
    static func enabled(_ entry: Entry, in shown: Shown) -> Bool {
        guard shown.can(entry.action) else { return false }
        guard let area = entry.area else { return true }
        guard let sidebar = shown.repository?.sidebar else { return false }
        return list(sidebar.areas, sidebar.areas_len).contains { $0.area == area }
    }

    /// Whether the item of `entry` is checked in `shown`: the sidebar of the model of the main view
    /// shows its part, or the history's model has its option. With no such model, none is.
    static func checked(_ entry: Entry, in shown: Shown?) -> Bool {
        if let option = entry.history {
            return shown.flatMap { gd_model_HistoryView($0.main) }.map { option($0.pointee) } ?? false
        }
        if let option = entry.issues {
            return shown.flatMap { gd_model_IssuesView($0.main) }.map { option($0.pointee) } ?? false
        }
        guard let section = entry.section, let sidebar = shown?.repository?.sidebar else {
            return false
        }
        return list(sidebar.sections, sidebar.sections_len).contains { $0.section == section && $0.shown != 0 }
    }

    static func make(windows: Windows, quit: Selector, target: AnyObject) -> NSMenu {
        func item(_ title: String, _ action: gd_action_id, _ send: @escaping Send, key: String = "",
                  modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
            add(title, Entry(action: action, send: { $0.send(send) }), key: key, modifiers: modifiers)
        }
        // An item the menu of a view has too.
        func sharedItem(_ shared: SharedItem, key: String = "", modifiers: NSEvent.ModifierFlags = .command)
            -> NSMenuItem
        {
            item(shared.title, shared.action, shared.send, key: key, modifiers: modifiers)
        }
        // An item of an area, which sends `area.select` with it.
        func areaItem(_ title: String, _ area: gd_Area, name: String, key: String) -> NSMenuItem {
            add(title, Entry(action: GD_ACTION_area_select,
                             send: { $0.send(gd_AreaChoice(area: area), gd_send_area_select) }, area: area),
                suffix: name, key: key)
        }
        // An item named `menubar.<action>`, or `menubar.<action>.<suffix>` where several send its
        // action.
        func add(_ title: String, _ entry: Entry, suffix: String? = nil, key: String = "",
                 modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
            entries.append(entry)
            let item = NSMenuItem(title: title, action: #selector(Windows.menuBarItem(_:)), keyEquivalent: key)
            item.keyEquivalentModifierMask = modifiers
            item.target = windows
            item.tag = entries.count
            let id = text(gd_action_name(entry.action))
            item.identifier = NSUserInterfaceItemIdentifier("menubar.\(id)\(suffix.map { ".\($0)" } ?? "")")
            return item
        }
        // Adds to `menu` the items of a group the menu of a view has too; the items of `actions`
        // the group has are returned, in their order. Those the changes' model words by the count of
        // the files selected are kept in `counted`.
        @discardableResult
        func addShared(_ items: [SharedItem], to menu: NSMenu, returning actions: [gd_action_id] = [])
            -> [NSMenuItem]
        {
            var found: [(action: gd_action_id, item: NSMenuItem)] = []
            for shared in items {
                let made = sharedItem(shared)
                menu.addItem(made)
                if actions.contains(shared.action) { found.append((shared.action, made)) }
                if SharedItems.counted.contains(shared.action) { counted.append((made, shared)) }
            }
            return actions.compactMap { action in found.first { $0.action == action }?.item }
        }
        // Adds to `menu` the item that holds `submenu`, named `menubar.<id>`, whose items send
        // through `windows`; with no submenu it is dimmed.
        func addSubmenu<Item>(_ submenu: ModelSubmenu<Item>, _ title: String, id: String, to menu: NSMenu) {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            item.target = windows
            item.identifier = NSUserInterfaceItemIdentifier("menubar.\(id)")
            menu.addItem(item)
            submenu.item = item
        }
        let shifted: NSEvent.ModifierFlags = [.command, .shift]

        let main = NSMenu()
        let app = NSMenu(title: "GitDesk")
        app.addItem(item(text(GD_TEXT_about_title), GD_ACTION_app_about_open, gd_send_app_about_open))
        app.addItem(.separator())
        app.addItem(item(localized("Settings…"), GD_ACTION_app_settings_open, gd_send_app_settings_open, key: ","))
        // The link to the command line tool, after Settings…, as GitHub Desktop places it
        // (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md).
        app.addItem(item(text(GD_TEXT_install_command_line_tool_ellipsis), GD_ACTION_commandLineTool_install,
                         gd_send_commandLineTool_install))
        app.addItem(.separator())
        // The platform's Services, which the system fills, and its items that hide and show apps.
        let services = NSMenu(title: localized("Services"))
        let servicesItem = app.addItem(withTitle: localized("Services"), action: nil, keyEquivalent: "")
        servicesItem.submenu = services
        servicesItem.identifier = NSUserInterfaceItemIdentifier("menubar.app.services")
        NSApp.servicesMenu = services
        app.addItem(.separator())
        let hide = app.addItem(withTitle: localized("Hide GitDesk"), action: #selector(NSApplication.hide(_:)),
                               keyEquivalent: "h")
        hide.identifier = NSUserInterfaceItemIdentifier("menubar.app.hide")
        let hideOthers = app.addItem(withTitle: localized("Hide Others"),
                                     action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        hideOthers.identifier = NSUserInterfaceItemIdentifier("menubar.app.hideOthers")
        let showAll = app.addItem(withTitle: localized("Show All"),
                                  action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        showAll.identifier = NSUserInterfaceItemIdentifier("menubar.app.showAll")
        app.addItem(.separator())
        // Quit asks the core, which takes it whatever runs and ends the session once the calls that
        // run have ended; not AppKit's `terminate:`, which does nothing while a window has a sheet.
        // The item's word is the platform's.
        let quitItem = app.addItem(withTitle: localized("Quit GitDesk"), action: quit, keyEquivalent: "q")
        quitItem.target = target
        quitItem.identifier = NSUserInterfaceItemIdentifier("menubar.app.quit")

        let file = NSMenu(title: localized("File"))
        // A window of no repository, the welcome or the blank slate: ⌥⌘N, since ⌘N is New
        // Repository…, as in GitHub Desktop.
        file.addItem(item(localized("New Window"), GD_ACTION_window_new, gd_send_window_new, key: "n",
                          modifiers: [.command, .option]))
        file.addItem(sharedItem(SharedItems.newRepository, key: "n"))
        file.addItem(sharedItem(SharedItems.addLocalRepository, key: "o"))
        file.addItem(sharedItem(SharedItems.cloneRepository, key: "o", modifiers: shifted))
        file.addItem(.separator())
        // The platform's Close, which asks the core to close the key window (`windowShouldClose`).
        let close = file.addItem(withTitle: localized("Close"), action: #selector(NSWindow.performClose(_:)),
                                 keyEquivalent: "w")
        close.identifier = NSUserInterfaceItemIdentifier("menubar.window.close")
        // The items of the menu of a file, for the changed file or the file of a commit selected,
        // after Close, as Finder has its items of the item selected; each names the file, apart
        // from Repository's that open the repository's folder (ADR 0259).
        file.addItem(.separator())
        file.addItem(item(text(GD_TEXT_open_file_in_editor), GD_ACTION_file_openInEditor, gd_send_file_openInEditor))
        file.addItem(item(localized("Open File with Default Program"), GD_ACTION_file_openDefault,
                          gd_send_file_openDefault))
        file.addItem(item(text(GD_TEXT_open_file_in_diff_tool), GD_ACTION_file_openInDiffTool,
                          gd_send_file_openInDiffTool))
        file.addItem(item(localized("Reveal File in Finder"), GD_ACTION_file_reveal, gd_send_file_reveal))
        file.addItem(item(text(GD_TEXT_show_file_history), GD_ACTION_file_history, gd_send_file_history))
        file.addItem(.separator())
        addShared(SharedItems.filePath, to: file)

        let edit = NSMenu(title: localized("Edit"))
        let undo = edit.addItem(withTitle: localized("Undo"), action: Selector(("undo:")), keyEquivalent: "z")
        undo.identifier = NSUserInterfaceItemIdentifier("menubar.edit.undo")
        edit.addItem(withTitle: localized("Redo"), action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: localized("Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        let copy = edit.addItem(withTitle: localized("Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        copy.identifier = NSUserInterfaceItemIdentifier("menubar.edit.copy")
        edit.addItem(withTitle: localized("Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        let delete = edit.addItem(withTitle: localized("Delete"), action: #selector(NSText.delete(_:)),
                                  keyEquivalent: "")
        delete.identifier = NSUserInterfaceItemIdentifier("menubar.edit.delete")
        edit.addItem(withTitle: localized("Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(.separator())
        // The platform's Find, which acts on the text finder of the responder that has one, the
        // find bar of the side of a diff that has the focus, and is disabled where none has.
        let find = NSMenu(title: localized("Find"))
        let finds: [(String, NSTextFinder.Action, String, NSEvent.ModifierFlags, String)] = [
            (localized("Find…"), .showFindInterface, "f", .command, "find"),
            (localized("Find Next"), .nextMatch, "g", .command, "findNext"),
            (localized("Find Previous"), .previousMatch, "g", shifted, "findPrevious"),
            (localized("Use Selection for Find"), .setSearchString, "e", .command, "useSelectionForFind"),
        ]
        for (title, action, key, modifiers, id) in finds {
            let item = find.addItem(withTitle: title, action: #selector(NSTextView.performTextFinderAction(_:)),
                                    keyEquivalent: key)
            item.keyEquivalentModifierMask = modifiers
            item.tag = action.rawValue
            item.identifier = NSUserInterfaceItemIdentifier("menubar.edit.\(id)")
        }
        let jump = find.addItem(withTitle: localized("Jump to Selection"),
                                action: #selector(NSTextView.centerSelectionInVisibleArea(_:)), keyEquivalent: "j")
        jump.identifier = NSUserInterfaceItemIdentifier("menubar.edit.jumpToSelection")
        // The platform's key of the search field, as Mail's Mailbox Search has it: the focus goes to
        // the issues' search field, while the event offers the search.
        find.addItem(.separator())
        find.addItem(add(text(GD_TEXT_search_issues_item),
                         Entry(action: GD_ACTION_issues_search, focus: { $0.focusSearch() }),
                         key: "f", modifiers: [.command, .option]))
        let findItem = edit.addItem(withTitle: localized("Find"), action: nil, keyEquivalent: "")
        findItem.submenu = find
        findItem.identifier = NSUserInterfaceItemIdentifier("menubar.edit.findMenu")

        // Format, as Notes has it: the kinds of a paragraph, then Font's styles, then Add Link…, each
        // sent to the rich text editor with the focus, which checks the one in effect and disables
        // them elsewhere (docs/ux/macos-conventions.md, "A text edited in place").
        let format = NSMenu(title: localized("Format"))
        func formatItem(_ title: String, _ action: Selector, tag: Int, id: String, key: String = "") -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.tag = tag
            item.identifier = NSUserInterfaceItemIdentifier("menubar.format.\(id)")
            return item
        }
        let kinds: [(String, RichTextView.Kind, String)] = [
            (text(GD_TEXT_body), .body, "body"), (text(GD_TEXT_heading_1), .heading1, "heading1"),
            (text(GD_TEXT_heading_2), .heading2, "heading2"), (text(GD_TEXT_heading_3), .heading3, "heading3"),
            (text(GD_TEXT_bulleted_list), .bulleted, "bulletedList"),
            (text(GD_TEXT_numbered_list), .numbered, "numberedList"),
            (text(GD_TEXT_checklist), .checklist, "checklist"), (text(GD_TEXT_quote), .quote, "quote"),
            (text(GD_TEXT_code_block), .codeBlock, "codeBlock"),
        ]
        for (title, kind, id) in kinds {
            if kind == .bulleted || kind == .quote { format.addItem(.separator()) }
            format.addItem(formatItem(title, #selector(RichTextView.formatKind(_:)), tag: kind.rawValue, id: id))
        }
        format.addItem(.separator())
        let font = NSMenu(title: localized("Font"))
        let styles: [(String, RichTextView.Style, String, String)] = [
            (text(GD_TEXT_bold), .bold, "bold", "b"), (text(GD_TEXT_italic), .italic, "italic", "i"),
            (text(GD_TEXT_strikethrough), .strike, "strikethrough", ""), (text(GD_TEXT_code), .code, "code", ""),
        ]
        for (title, style, id, key) in styles {
            let made = formatItem(title, #selector(RichTextView.formatStyle(_:)), tag: style.rawValue, id: id,
                                  key: key)
            if style == .italic { italic = made }
            font.addItem(made)
        }
        let fontItem = format.addItem(withTitle: localized("Font"), action: nil, keyEquivalent: "")
        fontItem.submenu = font
        fontItem.identifier = NSUserInterfaceItemIdentifier("menubar.format.font")
        format.addItem(formatItem(text(GD_TEXT_add_link_ellipsis), #selector(RichTextView.formatLink(_:)), tag: 0,
                                  id: "link", key: "k"))
        format.addItem(.separator())
        format.addItem(TableCommand.submenu(prefix: "menubar.format.table."))

        let view = NSMenu(title: localized("View"))
        // Showing and hiding the toolbar is the window's, which words the item as the toolbar is,
        // with the platform's key; a window without one, the settings and About, disables it.
        let toolbar = view.addItem(withTitle: localized("Hide Toolbar"),
                                   action: #selector(NSWindow.toggleToolbarShown(_:)), keyEquivalent: "t")
        toolbar.keyEquivalentModifierMask = [.command, .option]
        toolbar.identifier = NSUserInterfaceItemIdentifier("menubar.view.toolbar")
        // Showing and hiding the sidebar is the window's, in the platform's words, which the window
        // gives as the sidebar is (`WindowContent`): the key of the Finder and Mail.
        let sidebar = view.addItem(withTitle: localized("Hide Sidebar"),
                                   action: #selector(NSSplitViewController.toggleSidebar(_:)),
                                   keyEquivalent: "s")
        sidebar.keyEquivalentModifierMask = [.control, .command]
        sidebar.identifier = NSUserInterfaceItemIdentifier("menubar.view.sidebar")
        view.addItem(.separator())
        // The areas of the repository, as the sidebar lists them, each its number as its key.
        for (area, name, key) in [(GD_Area_changes, "changes", "1"), (GD_Area_history, "history", "2"),
                                  (GD_Area_issues, "issues", "3"), (GD_Area_stash, "stash", "4"),
                                  (GD_Area_reflog, "reflog", "5"), (GD_Area_files, "files", "6"),
                                  (GD_Area_authors, "authors", "7"), (GD_Area_refs, "refs", "8")] {
            view.addItem(areaItem(text(gd_Area_text(language, area)), area, name: name, key: key))
        }
        view.addItem(.separator())
        // Back and Forward along the places the window showed, as the toolbar's, with the keys
        // Finder's Go and Safari's History give them; GitDesk has no Go menu.
        view.addItem(item(text(GD_TEXT_back), GD_ACTION_window_back, gd_send_window_back, key: "["))
        view.addItem(item(text(GD_TEXT_forward), GD_ACTION_window_forward, gd_send_window_forward, key: "]"))
        view.addItem(.separator())
        // The parts of the sidebar a person shows or hides, each with the same title, checked
        // while it is shown, and no key.
        for (section, action, send) in [
            (GD_SidebarSection_issues, GD_ACTION_sidebar_issues_toggle, gd_send_sidebar_issues_toggle),
            (GD_SidebarSection_milestones, GD_ACTION_sidebar_milestones_toggle, gd_send_sidebar_milestones_toggle),
            (GD_SidebarSection_reflog, GD_ACTION_sidebar_reflog_toggle, gd_send_sidebar_reflog_toggle),
            (GD_SidebarSection_refs, GD_ACTION_sidebar_refs_toggle, gd_send_sidebar_refs_toggle),
        ] {
            view.addItem(add(text(gd_SidebarSection_text(language, section)),
                             Entry(action: action, send: { $0.send(send) }, section: section)))
        }
        view.addItem(.separator())
        view.addItem(item(text(GD_TEXT_show_repository_list), GD_ACTION_repositoryList_open,
                          gd_send_repositoryList_open, key: "t"))
        view.addItem(item(text(GD_TEXT_diff_settings_ellipsis), GD_ACTION_diffSettings_open, gd_send_diffSettings_open))
        // The items of the menu of the diff's text that are no Edit's.
        addShared(SharedItems.diffExpand, to: view)
        view.addItem(.separator())
        // The history's options, as Finder's View has its sorts: the graph on or off, and the order
        // of the commits, each checked while it is so in the history's model, and no key.
        view.addItem(add(text(GD_TEXT_show_commit_graph),
                         Entry(action: GD_ACTION_history_graph_toggle,
                               send: { $0.send(gd_send_history_graph_toggle) }, history: { $0.showsGraph != 0 })))
        for (order, title, name) in [(GD_CommitOrder_date, text(GD_TEXT_sort_commits_by_date), "date"),
                                     (GD_CommitOrder_topology, text(GD_TEXT_sort_commits_by_topology), "topology")] {
            view.addItem(add(title, Entry(action: GD_ACTION_history_order_set,
                                          send: { $0.send(gd_HistoryOrder(order: order), gd_send_history_order_set) },
                                          history: { $0.order == order }), suffix: name))
        }
        // The history's commits of everyone again, while it lists one person's.
        view.addItem(item(text(GD_TEXT_show_everyones_commits), GD_ACTION_history_author_clear,
                          gd_send_history_author_clear))
        view.addItem(.separator())
        // How the issues are laid out, as Finder's View has its layouts, each checked while the
        // issues are so, and no key: ⌘1 to ⌘8 are the areas'.
        for (layout, name) in [(GD_IssuesLayout_list, "list"), (GD_IssuesLayout_board, "board"),
                               (GD_IssuesLayout_graph, "graph")] {
            let choice = gd_IssuesLayoutChoice(issuesLayout: layout)
            view.addItem(add(text(gd_IssuesLayout_item(language, layout)),
                             Entry(action: GD_ACTION_issues_layout,
                                   send: { $0.send(choice, gd_send_issues_layout) },
                                   issues: { $0.layout == layout }), suffix: name))
        }
        // The commits and the people the graph shows beside its issues, each checked while it shows
        // them, enabled while the graph is shown, and no key.
        view.addItem(add(text(GD_TEXT_show_commits),
                         Entry(action: GD_ACTION_issues_commits_toggle,
                               send: { $0.send(gd_send_issues_commits_toggle) }, issues: { $0.showCommits != 0 })))
        view.addItem(add(text(GD_TEXT_show_people),
                         Entry(action: GD_ACTION_issues_people_toggle,
                               send: { $0.send(gd_send_issues_people_toggle) }, issues: { $0.showPeople != 0 })))
        // The graph's zoom, enabled while the graph is shown, each sent and then done by the canvas,
        // whose scale is the shell's: the keys of Preview and Safari, Zoom In's ⌘= too, by an item
        // hidden beside it, as the key of + takes Shift on many keyboards.
        for (title, action, send, zoom, key) in [
            (text(GD_TEXT_zoom_in), GD_ACTION_issues_zoom_in, gd_send_issues_zoom_in, IssueGraph.Zoom.zoomIn, "+"),
            (text(GD_TEXT_zoom_out), GD_ACTION_issues_zoom_out, gd_send_issues_zoom_out, .zoomOut, "-"),
            (text(GD_TEXT_actual_size), GD_ACTION_issues_zoom_actual, gd_send_issues_zoom_actual, .actual, "0"),
        ] {
            let made = add(title, Entry(action: action, send: { $0.send(send) }, then: { $0.zoomGraph(zoom) }),
                           key: key)
            view.addItem(made)
            guard zoom == .zoomIn else { continue }
            let equals = NSMenuItem(title: title, action: made.action, keyEquivalent: "=")
            equals.keyEquivalentModifierMask = .command
            equals.target = made.target
            equals.tag = made.tag
            equals.isHidden = true
            equals.allowsKeyEquivalentWhenHidden = true
            equals.identifier = NSUserInterfaceItemIdentifier("menubar.\(text(gd_action_name(action))).equals")
            view.addItem(equals)
        }
        // The order of the list or the board of issues shown, as Finder's View has Sort By: a submenu of the criteria
        // and their directions, each item sending what it holds, and no key
        // (docs/ux/macos-conventions.md, "A list sorted by the person").
        sortTags = [GD_ACTION_issues_sort, GD_ACTION_issues_sort_reversed, GD_ACTION_issues_sort_then,
                    GD_ACTION_issues_sort_then_reversed].map { action in
            (action, pickEntry(action) { core, item in (item.representedObject as? IssueSortPick)?.sort.send(core) })
        }
        addSubmenu(sortIssues, text(GD_TEXT_sort_issues_by), id: "issues.sort", to: view)
        followTracking()
        renderSort(nil)
        view.addItem(item(text(GD_TEXT_edit_columns_item), GD_ACTION_issues_columns_open, gd_send_issues_columns_open))
        // The detail beside the board or the graph, hidden and shown again, its title the issues'
        // model's; ⌥⌘0, Xcode's key of its inspectors, as a pane that can be hidden has a key.
        let detailItem = item(text(GD_TEXT_hide_issue_details), GD_ACTION_issues_detail_toggle,
                              gd_send_issues_detail_toggle, key: "0", modifiers: [.option, .command])
        detailToggle = detailItem
        view.addItem(detailItem)
        view.addItem(.separator())
        // The blame of the area Files, hidden and shown again, its title the files' model's, and no
        // key, as View's other options of a view have none.
        let blameItem = item(text(GD_TEXT_hide_blame), GD_ACTION_files_blame_toggle, gd_send_files_blame_toggle)
        blameToggle = blameItem
        view.addItem(blameItem)
        view.addItem(.separator())
        view.addItem(item(text(GD_TEXT_view_conflicts_ellipsis), GD_ACTION_conflicts_view, gd_send_conflicts_view))

        let repository = NSMenu(title: text(GD_TEXT_repository_menu))
        // ⌘P and ⇧⌘P are Print and Page Setup in Apple's table, which GitDesk doesn't have.
        repository.addItem(item(text(GD_TEXT_push), GD_ACTION_remote_push, gd_send_remote_push, key: "p"))
        repository.addItem(item(text(GD_TEXT_pull), GD_ACTION_remote_pull, gd_send_remote_pull, key: "p",
                                modifiers: shifted))
        repository.addItem(item(text(GD_TEXT_fetch), GD_ACTION_remote_fetch, gd_send_remote_fetch, key: "t",
                                modifiers: shifted))
        // Every remote, the one of a remote's menu among them, as Tower fetches all; no key.
        repository.addItem(item(text(GD_TEXT_fetch_all_remotes), GD_ACTION_remote_fetchAll, gd_send_remote_fetchAll))
        repository.addItem(item(text(GD_TEXT_remove_ellipsis), GD_ACTION_repository_remove_open,
                                gd_send_repository_remove_open, key: "\u{8}"))
        repository.addItem(.separator())
        // The repository open: copying its name and path, and opening its folder elsewhere, in the
        // platform's words for the Finder (ADR 0098).
        repository.addItem(item(text(GD_TEXT_copy_repository_name), GD_ACTION_repository_copyName,
                                gd_send_repository_copyName))
        repository.addItem(item(text(GD_TEXT_copy_repository_path), GD_ACTION_repository_copyPath,
                                gd_send_repository_copyPath))
        repository.addItem(.separator())
        // The alias it is shown under: given or changed in its dialog, and removed (ADR 0172).
        repository.addItem(item(text(GD_TEXT_edit_alias_ellipsis), GD_ACTION_repository_alias_edit,
                                gd_send_repository_alias_edit))
        repository.addItem(item(text(GD_TEXT_remove_alias), GD_ACTION_repository_alias_remove,
                                gd_send_repository_alias_remove))
        repository.addItem(.separator())
        // No key, as Xcode's Open Terminal at Location and Tower have none: GitHub Desktop's ⌃` takes
        // Control, which the system uses, and ` with Command is the system's.
        repository.addItem(item(text(GD_TEXT_open_in_terminal), GD_ACTION_repository_openInTerminal,
                                gd_send_repository_openInTerminal))
        repository.addItem(item(localized("Show in Finder"), GD_ACTION_repository_showInFinder,
                                gd_send_repository_showInFinder, key: "f", modifiers: shifted))
        repository.addItem(item(text(GD_TEXT_open_in_editor), GD_ACTION_repository_openInEditor,
                                gd_send_repository_openInEditor, key: "a", modifiers: shifted))
        // A program the person picks in the shell's chooser, under GitHub Desktop's key.
        repository.addItem(item(text(GD_TEXT_open_with_ellipsis), GD_ACTION_repository_openWith,
                                gd_send_repository_openWith, key: "a", modifiers: [.command, .option, .shift]))
        repository.addItem(.separator())
        repository.addItem(item(text(GD_TEXT_add_worktree_ellipsis), GD_ACTION_worktree_new_open,
                                gd_send_worktree_new_open))
        repository.addItem(item(text(GD_TEXT_add_remote_ellipsis), GD_ACTION_remote_add_open, gd_send_remote_add_open))
        // Remotes, a submenu of the remotes, each with the items of its menu that act on it but
        // Fetch, which send the remote their item carries (docs/ux/macos-conventions.md, The menu
        // bar).
        remoteItems = SharedItems.remote.map { shared in
            (shared, pickEntry(shared.action) { core, item in
                if let remote = item.representedObject as? String { core.send(remote, shared.send) }
            })
        }
        addSubmenu(remotes, text(GD_TEXT_remotes), id: "repository.remotes", to: repository)
        repository.addItem(item(text(GD_TEXT_add_submodule_ellipsis), GD_ACTION_submodule_add_open,
                                gd_send_submodule_add_open))
        // The toolbar's New Issue and Sync Issues while Issues is shown: ⌘I, GitHub Desktop's key of
        // its issue, which Format › Font › Italic shares while a text is edited (`italic`), and ⌘R,
        // Tower's key that reloads from the remote.
        let newIssueItem = item(text(GD_TEXT_new_issue_ellipsis), GD_ACTION_issue_new_open, gd_send_issue_new_open,
                                key: "i")
        newIssue = newIssueItem
        repository.addItem(newIssueItem)
        repository.addItem(item(text(GD_TEXT_sync_issues), GD_ACTION_issues_sync, gd_send_issues_sync, key: "r"))
        repository.addItem(.separator())
        repository.addItem(item(text(GD_TEXT_repository_settings_ellipsis), GD_ACTION_repository_settings_open,
                                gd_send_repository_settings_open))

        let branch = NSMenu(title: text(GD_TEXT_branch_menu))
        // Worded by the model of a main view: the branch of the row's menu, else the one shown.
        let checkOutItem = sharedItem(SharedItems.checkOut, key: "k", modifiers: shifted)
        checkOut = checkOutItem
        branch.addItem(checkOutItem)
        branch.addItem(.separator())
        branch.addItem(item(text(GD_TEXT_new_branch_ellipsis), GD_ACTION_branch_new_open, gd_send_branch_new_open,
                            key: "n", modifiers: shifted))
        branch.addItem(sharedItem(SharedItems.renameBranch, key: "r", modifiers: shifted))
        // The item of a branch's menu, which copies the current branch's name here.
        branch.addItem(sharedItem(SharedItems.copyBranchName))
        branch.addItem(sharedItem(SharedItems.deleteBranch, key: "d", modifiers: shifted))
        branch.addItem(item(text(GD_TEXT_review_branches_ellipsis), GD_ACTION_branch_review_open,
                            gd_send_branch_review_open))
        // The submenu of a branch's menu, for the branch checked out; its items send the pick each
        // carries.
        parentBranch.tag = pickEntry(GD_ACTION_branch_parent_set) { core, item in
            (item.representedObject as? ParentPick)?.send(core)
        }
        addSubmenu(parentBranch, text(GD_TEXT_parent_branch), id: "branch.parent", to: branch)
        branch.addItem(sharedItem(SharedItems.restack))
        // A branch's menu's Push Branch… for the branch checked out, which the model names.
        let pushBranchItem = sharedItem(SharedItems.pushBranch)
        pushBranch = pushBranchItem
        branch.addItem(pushBranchItem)
        // Git-Flow, a submenu: its setup, a branch of each kind started, and the branch checked out
        // finished, which the model names, each item dimmed where the repository's setup doesn't
        // offer it (docs/adr/0300-branches-follow-a-workflow.md).
        let gitFlow = NSMenu(title: text(GD_TEXT_git_flow))
        gitFlow.addItem(item(text(GD_TEXT_set_up_git_flow_ellipsis), GD_ACTION_gitflow_setup_open,
                             gd_send_gitflow_setup_open))
        gitFlow.addItem(item(text(GD_TEXT_edit_git_flow_ellipsis), GD_ACTION_gitflow_edit_open,
                             gd_send_gitflow_edit_open))
        gitFlow.addItem(.separator())
        for (title, kind, name) in [
            (text(GD_TEXT_start_feature_ellipsis), GD_GitFlowKind_feature, "feature"),
            (text(GD_TEXT_start_bugfix_ellipsis), GD_GitFlowKind_bugfix, "bugfix"),
            (text(GD_TEXT_start_release_ellipsis), GD_GitFlowKind_release, "release"),
            (text(GD_TEXT_start_hotfix_ellipsis), GD_GitFlowKind_hotfix, "hotfix"),
        ] {
            gitFlow.addItem(add(title, Entry(action: GD_ACTION_gitflow_start_open, send: {
                $0.send(gd_GitFlowStart(kind: kind), gd_send_gitflow_start_open)
            }), suffix: name))
        }
        gitFlow.addItem(.separator())
        let finish = item(text(GD_TEXT_finish_branch_ellipsis), GD_ACTION_gitflow_finish_open,
                          gd_send_gitflow_finish_open)
        gitFlowFinish = finish
        gitFlow.addItem(finish)
        let gitFlowItem = NSMenuItem(title: text(GD_TEXT_git_flow), action: nil, keyEquivalent: "")
        gitFlowItem.identifier = NSUserInterfaceItemIdentifier("menubar.branch.gitFlow")
        gitFlowItem.submenu = gitFlow
        branch.addItem(gitFlowItem)
        branch.addItem(.separator())
        branch.addItem(item(text(GD_TEXT_discard_all_changes_ellipsis), GD_ACTION_changes_discardAll,
                            gd_send_changes_discardAll, key: "\u{8}", modifiers: shifted))
        branch.addItem(item(text(GD_TEXT_stash_all_changes), GD_ACTION_changes_stashAll, gd_send_changes_stashAll,
                            key: "s", modifiers: shifted))
        branch.addItem(item(text(GD_TEXT_stash_checked_files), GD_ACTION_changes_stashChecked,
                            gd_send_changes_stashChecked))
        // The item of the menu of a file of the stash, for the one selected (ADR 0259).
        addShared(SharedItems.stashFile, to: branch)
        // The changes included written to a patch, and a patch applied to the working tree.
        branch.addItem(item(text(GD_TEXT_create_patch_ellipsis), GD_ACTION_changes_createPatch,
                            gd_send_changes_createPatch))
        branch.addItem(item(text(GD_TEXT_apply_patch_ellipsis), GD_ACTION_changes_applyPatch,
                            gd_send_changes_applyPatch))
        branch.addItem(.separator())
        // The items of the menu of a changed file that change the changes, for the one selected
        // (ADR 0259); the one that ignores its extension is worded by the changes' model.
        addShared(SharedItems.changedFile, to: branch)
        // The submenu of a changed file's menu, for the one selected; its items send the folder
        // each carries.
        ignoreFolder.tag = pickEntry(GD_ACTION_changes_file_ignoreFolder) { core, item in
            if let folder = item.representedObject as? String { core.send(folder, gd_send_changes_file_ignoreFolder) }
        }
        addSubmenu(ignoreFolder, text(GD_TEXT_ignore_folder), id: "changes.file.ignoreFolder", to: branch)
        // The items of the extensions of the files selected; each sends the extension it carries, and
        // the first has no action, which dims it, while the changes' model lists none.
        let ignoreExtensionEntry = Entry(action: GD_ACTION_changes_file_ignoreExtension, pick: { core, item in
            if let ext = item.representedObject as? String { core.send(ext, gd_send_changes_file_ignoreExtension) }
        })
        let ignoreExtensionId = text(gd_action_name(GD_ACTION_changes_file_ignoreExtension))
        let firstExtension = add(text(GD_TEXT_ignore_extension_of_selected), ignoreExtensionEntry)
        firstExtension.action = nil
        branch.addItem(firstExtension)
        ignoreExtensions = [firstExtension]
        // The others send the first one's entry, by its tag.
        makeIgnoreExtension = { [unowned branch, unowned firstExtension] index in
            let made = pickItem("", under: firstExtension, tag: firstExtension.tag, carrying: nil)
            made.identifier = NSUserInterfaceItemIdentifier("menubar.\(ignoreExtensionId):\(index)")
            made.isHidden = true
            branch.insertItem(made, at: branch.index(of: ignoreExtensions[index - 1]) + 1)
            return made
        }
        let lfsItem = item(text(GD_TEXT_track_with_git_lfs), GD_ACTION_changes_file_lfs, gd_send_changes_file_lfs)
        lfs = lfsItem
        branch.addItem(lfsItem)
        let lfsExtensionItem = item(text(GD_TEXT_lfs_extension_of_selected), GD_ACTION_changes_file_lfsExtension,
                                    gd_send_changes_file_lfsExtension)
        lfsExtension = lfsExtensionItem
        branch.addItem(lfsExtensionItem)
        // Include Selected Files and Exclude Selected Files, of several changed files selected.
        addShared(SharedItems.changedFiles, to: branch)
        branch.addItem(.separator())
        // Worded by the model of a main view, and by the core's words while none is.
        let update = item(text(GD_TEXT_update_from_default_branch), GD_ACTION_branch_updateFromDefault,
                          gd_send_branch_updateFromDefault, key: "u", modifiers: shifted)
        updateFromDefault = update
        branch.addItem(update)
        branch.addItem(item(text(GD_TEXT_compare_to_branch), GD_ACTION_branch_compare, gd_send_branch_compare,
                            key: "b", modifiers: shifted))
        branch.addItem(item(text(GD_TEXT_merge_into_current_branch_ellipsis), GD_ACTION_branch_merge_open,
                            gd_send_branch_merge_open, key: "m", modifiers: shifted))
        branch.addItem(item(text(GD_TEXT_squash_and_merge_into_current_branch_ellipsis),
                            GD_ACTION_branch_squashMerge_open, gd_send_branch_squashMerge_open, key: "h",
                            modifiers: shifted))
        branch.addItem(item(text(GD_TEXT_rebase_current_branch_ellipsis), GD_ACTION_branch_rebase_open,
                            gd_send_branch_rebase_open, key: "e", modifiers: shifted))

        // The items of a commit's menu for the commit the history has selected, in its three
        // groups; Reorder and Squash for the commits selected, Squash into the oldest of them, and
        // one item that deletes every tag of the commit, as a menu always shows the same items
        // (ADR 0259). No item has a key: Copy SHA's ⌘C would be Edit › Copy's.
        let commit = NSMenu(title: text(GD_TEXT_commit_menu))
        let worded = addShared(SharedItems.commitWrites, to: commit,
                               returning: [GD_ACTION_commit_reorder, GD_ACTION_commit_squash])
        reorder = worded.first
        squash = worded.last
        commit.addItem(.separator())
        addShared(SharedItems.commitMakes, to: commit)
        let deleteTagItem = item(text(GD_TEXT_delete_tag), GD_ACTION_tag_delete, gd_send_tag_delete)
        deleteTag = deleteTagItem
        commit.addItem(deleteTagItem)
        commit.addItem(.separator())
        addShared(SharedItems.commitFiles, to: commit)
        addShared(SharedItems.commitCopies, to: commit)
        // The items of an entry's menu for the entry the reflog has selected, its commit's, after
        // those of a commit of the history, as Create Branch from Commit… and Reset to Commit… are
        // of the commit the history has selected.
        commit.addItem(.separator())
        addShared(SharedItems.reflogEntry, to: commit)

        // The items of a card's menu for the issue selected: Move to, whose items send the move each
        // carries, and Move Up and Move Down, which move the card the board has selected, with keys
        // no other item and no text takes (docs/ux/macos-conventions.md, "A board of cards").
        let issue = NSMenu(title: text(GD_TEXT_issue_menu))
        moveTo.tag = pickEntry(GD_ACTION_issue_move) { core, item in
            (item.representedObject as? MovePick)?.move.send(core)
        }
        addSubmenu(moveTo, text(GD_TEXT_move_to), id: "issue.move.to", to: issue)
        issue.addItem(.separator())
        issue.addItem(item(text(GD_TEXT_move_up), GD_ACTION_issue_move_up, gd_send_issue_move_up, key: "\u{F700}",
                           modifiers: [.command, .option]))
        issue.addItem(item(text(GD_TEXT_move_down), GD_ACTION_issue_move_down, gd_send_issue_move_down,
                           key: "\u{F701}", modifiers: [.command, .option]))
        // The forges the issues are mirrored to, a setting of the repository's issues rather than of
        // the issue selected, after a separator.
        issue.addItem(.separator())
        issue.addItem(item(text(GD_TEXT_edit_mirrors_item), GD_ACTION_issues_mirrors_open,
                           gd_send_issues_mirrors_open))

        // The platform's Window menu with its standard items, to which AppKit adds the windows.
        let window = NSMenu(title: localized("Window"))
        window.addItem(withTitle: localized("Minimize"), action: #selector(NSWindow.performMiniaturize(_:)),
                       keyEquivalent: "m")
        window.addItem(withTitle: localized("Zoom"), action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        window.addItem(.separator())
        window.addItem(withTitle: localized("Bring All to Front"), action: #selector(NSApplication.arrangeInFront(_:)),
                       keyEquivalent: "")
        // Help: GitDesk Help first, to which AppKit adds the search of the menus, then after a
        // separator the keyboard shortcuts and the log, windows of the app, and the issues, as GitHub
        // Desktop puts its logs after its keyboard shortcuts. GitDesk Help and
        // Report Issue… open the page of the web the core names for their topic. None has a key:
        // ⇧⌘/ is the system's, which opens the search of the Help menu.
        let help = NSMenu(title: localized("Help"))
        func helpItem(_ title: String, _ topic: gd_HelpTopic, name: String) -> NSMenuItem {
            // An action of the app, sent from any window or none: the core names the page of the topic.
            add(title, Entry(action: GD_ACTION_help_open,
                             send: { $0.send(gd_HelpOpen(topic: topic), gd_send_help_open) }),
                suffix: name)
        }
        help.addItem(helpItem(text(GD_TEXT_gitdesk_help), GD_HelpTopic_userGuides, name: "userGuides"))
        help.addItem(.separator())
        help.addItem(item(text(GD_TEXT_show_keyboard_shortcuts), GD_ACTION_app_keyboardShortcuts_open,
                          gd_send_app_keyboardShortcuts_open))
        help.addItem(item(text(GD_TEXT_show_log), GD_ACTION_app_log_open, gd_send_app_log_open))
        help.addItem(helpItem(text(GD_TEXT_report_issue_ellipsis), GD_HelpTopic_reportIssue, name: "reportIssue"))

        let menus = [app, file, edit, format, view, repository, branch, commit, issue, window, help]
        for menu in menus {
            let item = NSMenuItem()
            item.submenu = menu
            main.addItem(item)
        }
        // Read before AppKit adds its items, and before a model words an item.
        shortcuts = menus.compactMap { menu in
            let items = keyed(menu)
            return items.isEmpty ? nil : (menu.title, items)
        }
        // Listed with ⌘I, which it takes while a rich text editor has the focus. A window that becomes
        // key, as the main window does once a sheet ends with the focus in its editor, gives the key by
        // its own focus, as no editor of the sheet resigns it.
        italicTakesKey(false)
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil,
                                               queue: .main) { _ in
            MainActor.assumeIsolated {
                let focus = NSApp.keyWindow?.firstResponder
                italicTakesKey(focus is RichTextView || (focus as? TableCellView)?.isEditable == true)
            }
        }
        NSApp.windowsMenu = window
        NSApp.helpMenu = help
        return main
    }

    /// Format › Font › Italic and Repository › New Issue…, which share ⌘I: one holds it at a time,
    /// as AppKit takes a key two items of the menu bar have from the one of its own Format menu.
    private static var italic: NSMenuItem?
    private static var newIssue: NSMenuItem?

    /// Gives ⌘I to Italic while a rich text editor has the focus, and to New Issue… otherwise.
    static func italicTakesKey(_ takes: Bool) {
        italic?.keyEquivalent = takes ? "i" : ""
        newIssue?.keyEquivalent = takes ? "" : "i"
    }

    /// An item of the menu bar that has a key, as the window Keyboard Shortcuts lists it: its
    /// title, its key as the menu writes it, and its identifier, where it has one.
    struct Shortcut {
        let title: String
        let keys: String
        let id: String?
    }

    /// The items of each menu that have a key, a submenu's among them, by the menu's title, in the
    /// order of the menu bar, as the menu bar is made; a menu with none is left out. The window
    /// Keyboard Shortcuts lists them, so it says what the menus do
    /// (docs/ux/macos-conventions.md, "The list of keyboard shortcuts").
    private(set) static var shortcuts: [(menu: String, items: [Shortcut])] = []

    /// The items of `menu` that have a key, in its order, those of its submenus in their place; an
    /// item hidden that gives a shown one a second key, as Zoom In's ⌘=, is not listed.
    private static func keyed(_ menu: NSMenu) -> [Shortcut] {
        menu.items.flatMap { item -> [Shortcut] in
            if let submenu = item.submenu { return keyed(submenu) }
            if item.keyEquivalent.isEmpty || item.isSeparatorItem || item.isHidden { return [] }
            return [Shortcut(title: item.title, keys: keys(of: item), id: item.identifier?.rawValue)]
        }
    }

    /// The key of `item` as a menu writes it: its modifiers in the order Control, Option, Shift,
    /// Command, then the key. A capital letter is the key with Shift, as Redo's Z.
    static func keys(of item: NSMenuItem) -> String {
        let key = item.keyEquivalent
        var modifiers = item.keyEquivalentModifierMask
        if key != key.lowercased() { modifiers.insert(.shift) }
        let symbols: [(NSEvent.ModifierFlags, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"),
                                                          (.command, "⌘")]
        let written = symbols.filter { modifiers.contains($0.0) }.map(\.1).joined()
        return written + (keySymbols[key] ?? key.uppercased())
    }

    /// The keys a menu writes as a symbol.
    private static let keySymbols: [String: String] = [
        "\u{8}": "⌫", "\u{7f}": "⌫", "\u{F728}": "⌦", "\r": "↩", "\u{1b}": "⎋", "\t": "⇥",
        "\u{F700}": "↑", "\u{F701}": "↓", "-": "−",
    ]
}
