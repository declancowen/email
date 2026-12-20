import QtCore
import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// The cowen mail list in the demo (example.com accounts): the header (the mailbox's icon and name,
// search, refresh, view), select-all with the
// selection bar in the header, a row's menu, and opening search from a collapsed sidebar. The stills are <theme>-list-<name>.png in the out file's folder:
//   hb capture crates/app/tests/capture/CowenList.qml /tmp/list/x.png 1440 900 light
Item {
    id: test
    property bool busy: driver.busy || pending > 0
    readonly property int timeout: 90000
    width: 1440
    height: 900

    readonly property var args: Qt.application.arguments.filter(a => !a.startsWith("-qmljsdebugger="))
    readonly property string folder: args[2].replace(/[^/]*$/, "")
    readonly property string theme: args[5] ?? "light"
    property int pending: 0

    TestEvent { id: events }
    Settings { id: look; location: AppInfo.settingsFile; category: "appearance" }
    Component.onCompleted: {
        look.setValue("theme", test.theme)
        look.sync()
        mainLoader.active = true
    }
    Loader { id: mainLoader; active: false; sourceComponent: Main {} }
    readonly property var main: mainLoader.item
    readonly property var shell: main?.contentItem.children[0].children.find(c => c.item && c.item.compose)?.item ?? null
    readonly property var list: shell?.listPane ?? null

    function findNamed(item, name) {
        if (item.objectName === name && item.visible) return item
        for (const child of item.children) {
            const found = findNamed(child, name)
            if (found) return found
        }
        return null
    }
    function click(item, button = Qt.LeftButton) {
        const point = item.mapToItem(main.contentItem, item.width / 2, item.height / 2)
        events.mouseClick(main, point.x, point.y, button, Qt.NoModifier, -1)
    }
    readonly property Item tabs: main ? findNamed(main.contentItem, "workspaceTabs") : null
    property real openedThread: -1
    property real firstRowY: 0
    property point headerIconCenter
    property real rowSubjectX: 0
    property real rowPreviewWidth: 0
    property real starredThread: -1
    property real trashThread: -1
    property real spamThread: -1

    property real since: 0
    function settled(ms) {
        if (!since) since = Date.now()
        if (Date.now() - since < ms) return false
        since = 0
        return true
    }
    function save(name) {
        pending++
        main.contentItem.grabToImage(result => {
            result.saveToFile(folder + theme + "-list-" + name + ".png")
            pending--
        })
    }
    function still(name, setUp, until) {
        return [
            { what: name, then: setUp },
            { what: name + ": ready", until: () => (until ? until() : true) && test.settled(1200), then: () => test.save(name) },
            { what: name + ": saved", until: () => test.pending === 0 },
        ]
    }
    function headerCenter() {
        const icon = findNamed(list, "mailboxTitleIcon")
        return icon.mapToItem(main.contentItem, icon.width / 2, icon.height / 2)
    }
    function assertMailboxLayout() {
        const current = headerCenter()
        if (Math.abs(current.x - headerIconCenter.x) > 0.5 || Math.abs(current.y - headerIconCenter.y) > 0.5)
            throw new Error("The mailbox header moved in " + shell.mailboxTitle)
        const row = list.listView.itemAtIndex(0)
        if (row && shell.draftsView) {
            const draft = list.model.get(0)
            if (row.subject !== draft.subject || row.from !== draft.from)
                throw new Error("Drafts retained the previous mailbox's row content")
        }
        const heading = findNamed(list, "mailGroupHeading")
        if (row && heading && heading.text) {
            const sender = row.senderItems[0]
            const senderX = sender.mapToItem(main.contentItem, 0, 0).x
            if (Math.abs(heading.mapToItem(main.contentItem, 0, 0).x - senderX) > 0.5)
                throw new Error("The group heading is not aligned with the sender")
        }
    }
    function mailboxStill(name, account, key, folder = "") {
        return still(name, () => {
            list.listView.forceActiveFocus(Qt.OtherFocusReason)
            shell.go(account, key, folder)
        }, () =>
            shell.scope === account && shell.mailbox === key && shell.folder === folder
                && shell.localRead && !shell.threads.folderLoading).concat([
            { what: name + ": header alignment", then: assertMailboxLayout }
        ])
    }

    // The pointer over a point of the list (in its own coordinates).
    function hover(x, y) {
        const p = list.mapToItem(main.contentItem, x, y)
        events.mouseMove(main, p.x, p.y, -1, Qt.NoButton, Qt.NoModifier)
    }
    StepDriver {
        id: driver
        windows: test.main ? [test.main] : []
        timeout: 80000
        steps: [
            { what: "the window is up", until: () => !!test.shell && test.settled(2500), then: () => {
                main.width = test.width
                main.height = test.height
            } },
            ...test.still("inbox", () => {}),
            { what: "record the shared header", then: () => {
                test.headerIconCenter = test.headerCenter()
                test.assertMailboxLayout()
                const row = test.list.listView.itemAtIndex(0)
                const subject = test.findNamed(row, "threadSubject")
                const preview = test.findNamed(row, "threadPreview")
                test.rowSubjectX = subject.mapToItem(main.contentItem, 0, 0).x
                test.rowPreviewWidth = preview.width
                const point = row.mapToItem(test.list, row.width - 80, row.height / 2)
                test.hover(point.x, point.y)
            } },
            { what: "hover preserves preview alignment", until: () => test.list.listView.itemAtIndex(0).actionsShown, then: () => {
                const row = test.list.listView.itemAtIndex(0)
                const subject = test.findNamed(row, "threadSubject")
                const preview = test.findNamed(row, "threadPreview")
                if (Math.abs(subject.mapToItem(main.contentItem, 0, 0).x - test.rowSubjectX) > 0.5
                        || Math.abs(preview.width - test.rowPreviewWidth) > 0.5)
                    throw new Error("Hover actions shifted the preview")
            } },
            ...test.still("selected", () => {
                const row = test.list.listView.itemAtIndex(0)
                test.firstRowY = row.mapToItem(main.contentItem, 0, 0).y
                test.hover(test.list.width - 10, test.list.height - 10)
                test.click(test.findNamed(main.contentItem, "selectAllThreads"))
            }, () => test.shell.threads.checkedCount === test.list.listView.count),
            { what: "header and row checks line up", then: () => {
                const header = test.findNamed(main.contentItem, "selectAllThreads")
                const row = test.findNamed(test.list.listView.itemAtIndex(0), "rowCheckbox")
                const x = item => item.mapToItem(main.contentItem, item.width / 2, 0).x
                if (Math.abs(x(header) - x(row)) > 0.5) throw new Error("Header and row checkboxes are not aligned")
                const first = test.list.listView.itemAtIndex(0)
                if (Math.abs(first.mapToItem(main.contentItem, 0, 0).y - test.firstRowY) > 0.5)
                    throw new Error("Selecting threads moved the list")
                test.click(header)
            } },
            { what: "the checks clear", until: () => !test.shell.selecting },
            ...test.still("menu", () => {
                openedThread = test.shell.threads.threadId(2)
                const row = test.list.listView.itemAtIndex(2)
                const p = row.mapToItem(main.contentItem, 220, row.height / 2)
                events.mouseClick(main, p.x, p.y, Qt.RightButton, Qt.NoModifier, -1)
            }, () => test.shell.readerActions.menu.opened),
            { what: "open the clicked thread in a background tab", then: () => {
                const item = test.shell.readerActions.menu.itemAt(0)
                if (item.text !== qsTr("Open in new tab")) throw new Error("New tab is missing from the thread menu")
                test.click(item)
            } },
            { what: "the source list remains open", until: () => tabs.count === 2 && !test.shell.threadOpen },
            { what: "activate the thread tab", then: () => tabs.show(1) },
            { what: "the clicked thread is restored", until: () => test.shell.threadOpen && test.shell.currentThread === openedThread },
            { what: "return to the first tab", then: () => tabs.show(0) },
            { what: "the inbox list is restored", until: () => !test.shell.threadOpen },
            ...test.still("collapsed", () => test.shell.sidebarExpanded = false),
            ...test.still("collapsed-search", () => test.shell.openSearch()),
            { what: "close the search", then: () => events.keyClick(Qt.Key_Escape, Qt.NoModifier, -1) },
            { what: "open the sidebar again", then: () => test.shell.sidebarExpanded = true },
            ...test.mailboxStill("trash-empty", -1, "trash"),
            ...test.mailboxStill("spam-empty", -1, "spam"),
            ...test.mailboxStill("starred-empty", -1, "starred"),
            ...test.mailboxStill("drafts-empty", -1, "drafts"),
            ...test.mailboxStill("sent", -1, "sent"),
            ...test.still("label", () => {
                const owner = test.shell.nav.accounts.find(account => account.rows.some(row => row.folder === "Travel"))
                if (!owner) throw new Error("The demo's Travel label is missing")
                test.shell.go(owner.id, "", "Travel")
            }, () => test.list.title === "Travel" && test.shell.localRead && !test.shell.threads.folderLoading),
            { what: "the label uses the shared layout", then: test.assertMailboxLayout },
            ...test.mailboxStill("inbox-again", -1, "inbox"),
            { what: "populate demo mailboxes", then: () => {
                test.starredThread = test.shell.threads.threadId(2)
                test.trashThread = test.shell.threads.threadId(3)
                test.spamThread = test.shell.threads.threadId(4)
                MailService.setStarred(test.starredThread, true)
                test.shell.threads.trash(test.trashThread)
                test.shell.readerActions.request(test.spamThread, "action", null, 0, 0, false, "spam")
            } },
            ...test.mailboxStill("starred", -1, "starred"),
            ...test.mailboxStill("trash", -1, "trash"),
            ...test.mailboxStill("spam", -1, "spam"),
            { what: "start a demo draft", then: () => test.shell.compose.newMessage() },
            { what: "write and save the draft", until: () => test.shell.compose.sheet.opened, then: () => {
                test.shell.compose.sheet.subject = "Friday dinner plans"
                test.shell.compose.sheet.bodyEditor.insert(0, "Please keep a seat for two.")
                test.shell.compose.sheet.close()
            } },
            { what: "the draft is saved", until: () => !test.shell.compose.sheet.visible
                && JSON.parse(Composer.draftsJson || "[]").length > 0 },
            ...test.mailboxStill("drafts", -1, "drafts"),
            { what: "Drafts uses date groups", then: () => {
                if (test.list.listView.count < 1 || !test.list.grouped || test.list.groups.length === 0)
                    throw new Error("Drafts has no date groups")
                const row = test.list.listView.itemAtIndex(0)
                test.click(row)
            } },
            { what: "the draft resumes", until: () => test.shell.compose.sheet.opened, then: () => {
                if (test.shell.compose.sheet.subject !== "Friday dinner plans") throw new Error("A different draft opened")
                test.shell.compose.sheet.close()
            } },
            { what: "the draft closes", until: () => !test.shell.compose.sheet.visible },
            { what: "done", then: () => Qt.exit(0) },
        ]
    }
}
