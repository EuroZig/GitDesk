// GitDesk for macOS: an AppKit shell on the Zig core. It draws what the core's events say and
// reports what the user does; it holds no rule and runs no git.

import AppKit
import CGitDesk

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var session: Session?
    private var windows: Windows?
    private var script: UIScript?
    /// The core ended the session, and is destroyed: the app ends now.
    private var ended = false
    /// The system asked the app to end, which answers once the core has ended the session, or
    /// withdrew the quit.
    private var asked = false
    /// The quits the core had withdrawn when the app was asked to end: one more answers no.
    private var withdrawnAtAsk: UInt32 = 0
    /// What the system handed the app before its core was made, which comes at the start.
    private var handed: [URL] = []

    /// A folder from the Dock or `open -a`, or a URL of the command line tool: the core is to show
    /// its repository (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md). At the
    /// start it comes before the core is made, and waits for it.
    func application(_: NSApplication, open urls: [URL]) {
        if let windows { windows.open(urls) } else { handed += urls }
    }

    /// The core is made once the environment git runs with is read, which may take the login
    /// shell five seconds, on another thread (`LoginShell.read`).
    func applicationDidFinishLaunching(_: Notification) {
        LoginShell.read { [weak self] gits in self?.start(git: gits) }
    }

    /// Makes the core, with `gits` the environment git runs with, and starts its session.
    private func start(git gits: [String: String]) {
        // The core's words, which the header has with no core: the title, and the sentence of the
        // kind; the log gets the failure's own line. OK is AppKit's.
        var why = gd_create_failure()
        guard let session = Session(git: gits, why: &why) else {
            let said = withUnsafeBytes(of: why.text) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            NSLog("GitDesk: the core could not be created (%u): %@", why.kind.rawValue, said)
            let alert = NSAlert()
            alert.messageText = text(GD_TEXT_core_not_created_title)
            alert.informativeText = text(gd_create_failure_text(language, why.kind))
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        let windows = Windows(session: session)
        NSApp.mainMenu = MainMenu.make(windows: windows, quit: #selector(quit), target: self)
        session.receive = { [weak windows] delivery in windows?.receive(delivery) }
        windows.ended = { [weak self] in self?.end() }
        windows.withdrawn = { [weak self] count in self?.withdrawn(count) }
        self.session = session
        self.windows = windows
        session.start()
        windows.open(handed)
        handed = []
        NSApp.activate(ignoringOtherApps: true)
        script = UIScript(windows: windows)
        script?.start()
    }

    /// The Quit item and its key ask the core to quit (`Windows.quit`), which takes it whatever
    /// runs; the app ends once the core has ended the session. It is not AppKit's `terminate:`,
    /// which does nothing while a window has a sheet, as a dialog of the core is.
    @objc private func quit() {
        windows?.quit()
    }

    /// The core ended the session, on the main thread, outside its callback: the core is destroyed,
    /// then the app ends, or answers the system that asked it to.
    private func end() {
        ended = true
        session?.destroy()
        if asked {
            NSApp.reply(toApplicationShouldTerminate: true)
        } else {
            NSApp.terminate(nil)
        }
    }

    /// The core withdrew a quit, `count` in the session: where it is one the app was asked for, the
    /// app answers no, and goes on.
    private func withdrawn(_ count: UInt32) {
        guard asked, count > withdrawnAtAsk else { return }
        asked = false
        NSApp.reply(toApplicationShouldTerminate: false)
    }

    /// The system, or the app itself, asks the app to end: the core is asked to quit, which it
    /// takes whatever runs, the start among it, and the app answers once the core has ended the
    /// session, or withdrawn the quit. A quit already on its way is answered later again
    /// (docs/adr/0265-a-quit-runs-the-machines-quit-operation-whatever-blocks.md). Before the
    /// core is made, while the login shell is read, the app ends at once.
    func applicationShouldTerminate(_: NSApplication) -> NSApplication.TerminateReply {
        if ended { return .terminateNow }
        guard let windows else { return .terminateNow }
        if !asked {
            asked = true
            withdrawnAtAsk = windows.withdrawnCount
            windows.quit()
        }
        return .terminateLater
    }

    /// The working tree of each window may have changed while another app was in front.
    func applicationDidBecomeActive(_: Notification) {
        windows?.activated()
    }

    /// The app stays with no window open, as an app of documents does on macOS: File › New Window
    /// opens one (docs/adr/0236-a-machine-has-windows-and-a-repository-opens-in-its-own.md).
    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool {
        false
    }

    /// A click on the icon in the Dock, or an `open` of the app, while it runs: with no window open
    /// the core is asked for a new one, where it offers it (`Windows.reopen`); with one, minimized
    /// or not, AppKit does its own, which brings a minimized one back. AppKit's opening of an
    /// untitled document is not the app's: answering true where the core offers no new window does
    /// nothing more.
    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        !(windows?.reopen() ?? false)
    }

    func applicationWillTerminate(_: Notification) {
        session?.destroy()
    }
}

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.setActivationPolicy(.regular)
// The Dock reads the icon of an app the system has registered. One started by its executable,
// as `zig build run` starts it, is not, so the app sets the icon of its bundle itself.
if let url = Bundle.main.url(forResource: "GitDesk", withExtension: "icns"), let icon = NSImage(contentsOf: url) {
    NSApplication.shared.applicationIconImage = icon
}
NSApplication.shared.run()
