import QtCore
import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// The shell in the demo (example.com accounts): the inbox, a thread, a reply in its own bubble,
// the side and centre peeks, the palette, the calendar and the settings. The stills are <theme>-<name>.png in the out file's folder:
//   hb capture crates/app/tests/capture/CowenShell.qml /tmp/shell/x.png 1440 900 light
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
            ...test.still("inbox", () => {}),
            ...test.still("thread", () => test.shell.threadOpen = true),
            ...test.still("reply", () => test.shell.compose.reply(false), () => test.shell.compose.replying),
            { what: "close the reply", then: () => { main.requestActivate(); events.keyClick(Qt.Key_Escape, Qt.NoModifier, -1) } },
            ...test.still("side", () => { test.shell.readerMode = "side"; test.shell.threadOpen = true }),
            ...test.still("center", () => { test.shell.readerMode = "center"; test.shell.threadOpen = true }),
            { what: "close the peek", then: () => { test.shell.closeThread(); test.shell.readerMode = "full" } },
            ...test.still("palette", () => test.shell.openCommandPalette()),
            { what: "close the palette", then: () => events.keyClick(Qt.Key_Escape, Qt.NoModifier, -1) },
            ...test.still("calendar", () => main.requestWorkspace(true), () => main.displayingCalendar && !main.calendarPending),
            ...test.still("settings", () => main.showSettings(Qt.OtherFocusReason), () => main.settingsOpen),
            { what: "done", then: () => Qt.exit(0) },
        ]
    }
}
