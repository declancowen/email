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
            ...test.still("sent", () => test.shell.go(test.shell.scope, "sent", ""), () => test.list.title === qsTr("Sent")),
            ...test.still("label", () => {
                const owner = test.shell.nav.accounts.find(account => account.rows.some(row => row.folder === "Travel"))
                if (!owner) throw new Error("The demo's Travel label is missing")
                test.shell.go(owner.id, "", "Travel")
            }, () => test.list.title === "Travel" && test.list.titleIcon !== ""),
            { what: "done", then: () => Qt.exit(0) },
        ]
    }
}
