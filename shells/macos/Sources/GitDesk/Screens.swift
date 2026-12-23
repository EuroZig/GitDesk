// The main views that fill the window: the onboarding, the blank slate, the view of a start that
// failed, that of a repository that can't be found, and a placeholder for a view this shell
// doesn't draw.

import AppKit
import CGitDesk

/// Centers `inner` in a view of its own, `width` wide, or as wide as its parts need where it has none.
@MainActor
private func centered(_ inner: NSView, width: CGFloat? = nil) -> NSView {
    let view = NSView()
    inner.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(inner)
    NSLayoutConstraint.activate([
        inner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        inner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
    ])
    if let width {
        inner.widthAnchor.constraint(equalToConstant: width).isActive = true
    } else {
        inner.setContentHuggingPriority(.defaultHigh, for: .horizontal)
    }
    return view
}

/// The top of a view of its own: a large symbol over the title and what it explains, centred.
@MainActor
private func intro(symbol name: String, title: String, explanation: String?) -> NSView {
    let image = symbol(name, size: 44, weight: .light, color: .secondaryLabelColor)
    let heading = label(title, size: 22)
    heading.font = .systemFont(ofSize: 22, weight: .bold)
    heading.alignment = .center
    var parts: [NSView] = [image, heading]
    if let explanation {
        let text = label(explanation)
        text.textColor = .secondaryLabelColor
        text.alignment = .center
        text.preferredMaxLayoutWidth = 400
        parts.append(text)
    }
    let stack = column(parts, spacing: 8)
    stack.alignment = .centerX
    stack.setCustomSpacing(16, after: image)
    return stack
}

/// The label over a field of a form.
@MainActor
private func fieldLabel(_ text: String) -> NSTextField {
    let title = label(text)
    title.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
    return title
}

/// `WelcomeConfigureGit`: the name and the email of the git author.
final class WelcomeScreen: Screen {
    let view: NSView
    var content: ScreenContent { .whole(view) }
    private let core: Core
    private let name: FormField
    private let email: FormField
    private let nameError = errorLabel(identifier: "welcome.name.error")
    private let emailError = errorLabel(identifier: "welcome.email.error")
    private let finish: ActionButton
    private let quit: ActionButton

    init(core: Core) {
        self.core = core
        let form = GD_FORM_WelcomeConfigureGit
        name = FormField(placeholder: text(GD_TEXT_name), identifier: "welcome.name") {
            core.edit(form, $0, gd_edit_WelcomeConfigureGit_name)
        }
        email = FormField(placeholder: text(GD_TEXT_email), identifier: "welcome.email") {
            core.edit(form, $0, gd_edit_WelcomeConfigureGit_email)
        }
        finish = ActionButton(text(GD_TEXT_finish), identifier: "welcome.finish", stands: GD_ACTION_dialog_submit) {
            core.send(gd_send_dialog_submit)
        }
        finish.keyEquivalent = "\r"
        quit = ActionButton(text(GD_TEXT_quit), identifier: "welcome.quit", stands: GD_ACTION_app_quit) {
            core.send(gd_send_app_quit)
        }
        // Each field with its label and its error, apart from the next whether the error shows or not.
        let fields = column([
            column([fieldLabel(text(GD_TEXT_name)), name.field, nameError], spacing: 6),
            column([fieldLabel(text(GD_TEXT_email)), email.field, emailError], spacing: 6),
        ], spacing: 16)
        for field in [name.field, email.field] {
            field.controlSize = .large
            field.width(400)
        }
        for button in [quit, finish] {
            button.controlSize = .large
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 88).isActive = true
        }
        let buttons = row([NSView(), quit, finish])
        let stack = column([
            intro(symbol: "person.crop.circle.badge.checkmark", title: text(GD_TEXT_welcome_title),
                  explanation: text(GD_TEXT_welcome_explanation)),
            fields, buttons,
        ], spacing: 28)
        stack.alignment = .centerX
        buttons.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        view = centered(stack, width: 400)
    }

    func render(_ shown: Shown) {
        if let form = shown.form, let fields = gd_form_WelcomeConfigureGit(shown.window)?.pointee {
            let current = core.includesEdits(form)
            name.show(optional(fields.has_name, fields.name) ?? "", current: current)
            email.show(optional(fields.has_email, fields.email) ?? "", current: current)
            nameError.stringValue = text(gd_WelcomeConfigureGit_error(shown.formEntry, GD_WelcomeConfigureGit_name))
            emailError.stringValue = text(gd_WelcomeConfigureGit_error(shown.formEntry, GD_WelcomeConfigureGit_email))
            nameError.isHidden = nameError.stringValue.isEmpty
            emailError.isHidden = emailError.stringValue.isEmpty
        }
        finish.enable(shown)
        quit.enable(shown)
    }
}

/// `NoRepositoriesView`: the blank slate, while no repository is open. Creating a repository,
/// cloning one and adding one from the disk; under them the button that opens the list of the
/// repositories kept, shown while it is offered, under which the list is drawn as the menu it is
/// under the toolbar's button
/// (docs/adr/index.md#0191); and under it the settings,
/// the about dialog and quitting, each enabled while offered. The settings are named as the
/// platform names them (ADR 0098).
final class NoRepositoriesScreen: Screen {
    let view: NSView
    var content: ScreenContent { .whole(view) }
    private let buttons: [ActionButton]
    private let list: ActionButton

    init(core: Core) {
        let add = ActionButton(text(GD_TEXT_add_local_repository_ellipsis), identifier: "blank.addLocal",
                               stands: GD_ACTION_repository_addLocal_open) {
            core.send(gd_send_repository_addLocal_open)
        }
        add.tintProminence = .primary
        let create = ActionButton(text(GD_TEXT_new_repository_ellipsis), identifier: "blank.create",
                                  stands: GD_ACTION_repository_create_open) {
            core.send(gd_send_repository_create_open)
        }
        let clone = ActionButton(text(GD_TEXT_clone_repository_ellipsis), identifier: "blank.clone",
                                 stands: GD_ACTION_repository_clone_open) {
            core.send(gd_send_repository_clone_open)
        }
        for button in [create, clone, add] { button.controlSize = .large }
        list = ActionButton(text(GD_TEXT_show_repository_list), identifier: "blank.repositoryList",
                            stands: GD_ACTION_repositoryList_open) {
            core.send(gd_send_repositoryList_open)
        }
        let settings = ActionButton(localized("Settings…"), identifier: "blank.settings",
                                    stands: GD_ACTION_app_settings_open) {
            core.send(gd_send_app_settings_open)
        }
        let about = ActionButton(text(GD_TEXT_about_title), identifier: "blank.about",
                                 stands: GD_ACTION_app_about_open) {
            core.send(gd_send_app_about_open)
        }
        let quit = ActionButton(text(GD_TEXT_quit), identifier: "blank.quit", stands: GD_ACTION_app_quit) {
            core.send(gd_send_app_quit)
        }
        for button in [settings, about, quit] {
            button.bezelStyle = .accessoryBarAction
            button.controlSize = .small
        }
        buttons = [add, create, clone, list, settings, about, quit]
        let stack = column([
            intro(symbol: "folder.badge.plus", title: text(GD_TEXT_no_repositories_title),
                  explanation: text(GD_TEXT_no_repositories_explanation)),
            row([create, clone, add]),
            list,
            row([settings, about, quit], spacing: 4),
        ], spacing: 24)
        stack.alignment = .centerX
        // As wide as the row of its buttons, which stay whole in every language; the explanation
        // keeps its own readable width.
        view = centered(stack)
    }

    func render(_ shown: Shown) {
        for button in buttons { button.enable(shown) }
        list.isHidden = !shown.can(GD_ACTION_repositoryList_open)
    }

    func anchor(for view: gd_view_id) -> NSView? {
        view == GD_VIEW_RepositoryListFoldout ? list : nil
    }
}

/// `StartErrorView`: the app's state could not be loaded.
final class StartErrorScreen: Screen {
    let view: NSView
    var content: ScreenContent { .whole(view) }
    private let cause = label()
    private let retry: ActionButton
    private let quit: ActionButton

    init(core: Core) {
        retry = ActionButton(text(GD_TEXT_try_again), identifier: "start.retry", stands: GD_ACTION_start_retry) {
            core.send(gd_send_start_retry)
        }
        quit = ActionButton(text(GD_TEXT_quit), identifier: "start.quit", stands: GD_ACTION_app_quit) {
            core.send(gd_send_app_quit)
        }
        cause.font = .monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        cause.textColor = .secondaryLabelColor
        cause.isSelectable = true
        cause.alignment = .center
        for button in [quit, retry] { button.controlSize = .large }
        retry.tintProminence = .primary
        let stack = column([
            intro(symbol: "exclamationmark.triangle", title: text(GD_TEXT_start_failed_title), explanation: nil),
            cause, row([quit, retry]),
        ], spacing: 20)
        stack.alignment = .centerX
        cause.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        view = centered(stack, width: 400)
    }

    func render(_ shown: Shown) {
        cause.stringValue = shown.error?.cause ?? ""
        retry.enable(shown)
        quit.enable(shown)
    }
}

/// The window's repository can't be found: what the model says of it, and Remove, Check Again,
/// Clone Again and Locate…, the last two while they are offered, Locate… prominent. Where git
/// refused it as another user's, what trusting it does under why, and Trust Repository after Check
/// Again, while it is offered; then no button is prominent, so people read before they trust it
/// (docs/ux/macos-conventions.md, "A blank slate").
final class MissingRepositoryScreen: Screen {
    private static let width: CGFloat = 420
    let view: NSView
    var content: ScreenContent { .whole(view) }
    private let title = label(size: 16, bold: true)
    private let details = label()
    private let trustText = label()
    private let remove: ActionButton
    private let again: ActionButton
    private let cloneAgain: ActionButton
    private let locate: ActionButton
    private let trust: ActionButton

    init(core: Core) {
        remove = ActionButton(text(GD_TEXT_remove), identifier: "missing.remove", stands: GD_ACTION_missing_remove) {
            core.send(gd_send_missing_remove)
        }
        again = ActionButton(text(GD_TEXT_check_again), identifier: "missing.checkAgain",
                             stands: GD_ACTION_missing_checkAgain) {
            core.send(gd_send_missing_checkAgain)
        }
        cloneAgain = ActionButton(text(GD_TEXT_clone_again), identifier: "missing.cloneAgain",
                                  stands: GD_ACTION_missing_cloneAgain) {
            core.send(gd_send_missing_cloneAgain)
        }
        locate = ActionButton(text(GD_TEXT_locate_ellipsis), identifier: "missing.locate",
                              stands: GD_ACTION_missing_locate) {
            core.send(gd_send_missing_locate)
        }
        locate.tintProminence = .primary
        trust = ActionButton(text(GD_TEXT_trust_repository), identifier: "missing.trust",
                             stands: GD_ACTION_missing_trust) {
            core.send(gd_send_missing_trust)
        }
        for text in [details, trustText] {
            text.textColor = .secondaryLabelColor
            text.alignment = .center
            text.preferredMaxLayoutWidth = Self.width
        }
        title.alignment = .center
        title.preferredMaxLayoutWidth = Self.width
        title.setAccessibilityIdentifier("missing.title")
        details.setAccessibilityIdentifier("missing.details")
        trustText.setAccessibilityIdentifier("missing.trustText")
        for button in [remove, again, cloneAgain, locate, trust] { button.controlSize = .large }
        let stack = column([title, details, trustText, row([remove, again, cloneAgain, locate, trust])],
                           spacing: 16)
        stack.alignment = .centerX
        stack.setCustomSpacing(8, after: details)
        // As wide as the row of its buttons, which stay whole in every language, and no narrower
        // than the texts' readable width.
        stack.widthAnchor.constraint(greaterThanOrEqualToConstant: Self.width).isActive = true
        view = centered(stack)
    }

    func render(_ shown: Shown) {
        let model = gd_model_MissingRepositoryView(shown.main)?.pointee
        title.stringValue = model.map { text($0.title) } ?? ""
        details.stringValue = model.map { text($0.details) } ?? ""
        let said = model.flatMap { optional($0.has_trust, $0.trust) }
        trustText.stringValue = said ?? ""
        trustText.isHidden = said == nil
        for button in [remove, again, cloneAgain, locate, trust] { button.enable(shown) }
        cloneAgain.isHidden = !shown.can(GD_ACTION_missing_cloneAgain)
        locate.isHidden = !shown.can(GD_ACTION_missing_locate)
        trust.isHidden = !shown.can(GD_ACTION_missing_trust)
    }
}

/// A main view this shell doesn't draw.
final class UnbuiltScreen: Screen {
    let view: NSView
    var content: ScreenContent { .whole(view) }

    init(view id: gd_view_id) {
        view = centered(column([label(text(gd_view_name(id)), size: 16, bold: true),
                                label(text(GD_TEXT_view_not_built))]), width: 420)
    }

    func render(_: Shown) {}
}
