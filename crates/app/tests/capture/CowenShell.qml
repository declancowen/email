import QtCore
import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// The shell in the demo (example.com accounts): the inbox, a thread, a reply in its own bubble,
// the search, the side and centre peeks, the palette, the calendar and the settings, each with the
// sidebar open and hidden, and the tabs they leave. The stills are <theme>-<name>.png in the out file's folder:
//   hb capture crates/app/tests/capture/CowenShell.qml /tmp/shell/x.png 1440 900 light
Item {
    id: test
    property bool busy: driver.busy || pending > 0
    readonly property int timeout: 90000
    readonly property var args: Qt.application.arguments.filter(a => !a.startsWith("-qmljsdebugger="))
    width: Number(args[3] ?? 1440)
    height: Number(args[4] ?? 900)
    readonly property string folder: args[2].replace(/[^/]*$/, "")
    readonly property string theme: args[5] ?? "light"
    property int pending: 0
    function click(item) {
        const point = item.mapToItem(main.contentItem, item.width / 2, item.height / 2)
        events.mouseClick(main, point.x, point.y, Qt.LeftButton, Qt.NoModifier, -1)
    }
    function toggleSidebar() {
        const button = findNamed(main.contentItem, "sidebarToggle")
        events.mouseClick(button, button.width / 2, button.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
    }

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

    // The first item under `item` that has the property `name`.
    function findNamed(item, name) {
        if (item.objectName === name) return item
        for (const child of item.children) {
            const found = findNamed(child, name)
            if (found) return found
        }
        return null
    }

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
            result.saveToFile(folder + theme + "-" + name + ".png")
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

    StepDriver {
        id: driver
        windows: test.main ? [test.main] : []
        timeout: 80000
        steps: [
            { what: "the window is up", until: () => !!test.shell && test.settled(2500), then: () => {
                main.width = test.width
                main.height = test.height
            } },
            ...test.still("inbox", () => {}, () => {
                const bookings = test.findNamed(main.contentItem, "bookingListRow")
                const accounts = test.findNamed(main.contentItem, "sidebarAddAccount")
                return bookings?.visible && accounts?.visible
                    && bookings.mapToItem(main.contentItem, 0, 0).y < accounts.mapToItem(main.contentItem, 0, 0).y
            }),
            { what: "a narrower window keeps the unopened inbox", then: () => { main.width = Theme.widthMedium - 40 } },
            { what: "compact mail stays on the list", until: () => test.shell.compact, then: () => {
                if (test.shell.page !== 1 || test.shell.threadOpen) throw new Error("The first thread opened on resize")
                main.width = test.width
            } },
            ...test.still("search", () => test.shell.openSearch(), () => !test.shell.compact),
            { what: "close the search", then: () => events.keyClick(Qt.Key_Escape, Qt.NoModifier, -1) },
            ...test.still("inbox-collapsed", () => test.toggleSidebar(), () => !test.shell.sidebarExpanded),
            { what: "open the sidebar again", then: () => test.toggleSidebar() },
            ...test.still("thread", () => test.shell.threadOpen = true),
            ...test.still("reply", () => test.shell.compose.reply(false), () => test.shell.compose.replying),
            { what: "close the reply", then: () => { main.requestActivate(); events.keyClick(Qt.Key_Escape, Qt.NoModifier, -1) } },
            ...test.still("side", () => { test.shell.readerMode = "side"; test.shell.threadOpen = true }),
            ...test.still("center", () => {
                test.shell.closeThread()
                test.shell.readerMode = "center"
                test.shell.threadOpen = true
            }),
            { what: "close the peek", then: () => { test.shell.closeThread(); test.shell.readerMode = "full" } },
            ...test.still("palette", () => test.shell.openCommandPalette()),
            { what: "close the palette", then: () => events.keyClick(Qt.Key_Escape, Qt.NoModifier, -1) },
            ...test.still("calendar", () => main.requestWorkspace(true), () => main.displayingCalendar && !main.calendarPending),
            ...test.still("calendar-collapsed", () => test.toggleSidebar(), () => !test.shell.sidebarExpanded),
            { what: "open the sidebar", then: () => test.toggleSidebar() },
            ...test.still("settings", () => main.showSettings(Qt.OtherFocusReason), () => main.settingsOpen),
            ...test.still("settings-collapsed", () => test.toggleSidebar(), () => !test.shell.sidebarExpanded),
            { what: "open the sidebar at last", then: () => test.toggleSidebar() },
            ...test.still("tabs", () => test.findNamed(main.contentItem, "workspaceTabs").show(0), () => !main.settingsOpen),
            { what: "done", then: () => Qt.exit(0) },
        ]
    }
}
