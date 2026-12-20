import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"
import "../../../ui/tests/support/reveal.js" as Scroll

// Settings choices reach the reader and composer without losing the message being edited.
Item {
    id: test
    readonly property bool busy: driver.busy
    // The test host does not initialize the native main-window chrome. Keep its temporary
    // window frameless so its system buttons cannot be mistaken for the real dev app's.
    Main { id: main; width: 1280; height: 800; x: 0; y: 40; flags: Qt.Window | Qt.FramelessWindowHint }
    TestEvent { id: events }
    readonly property var shell: main.contentItem.children[0].children.find(c => c.item && c.item.compose)?.item ?? null
    readonly property var settings: main.contentItem.children[0].children.find(c => c.item && c.item.removeDialog)?.item ?? null
    readonly property var tabs: find(main.contentItem, item => item.objectName === "workspaceTabs")
    property real clickedThread: -1
    property real readerThread: -1
    function check(ok, why) { if (!ok) console.error("FAIL: " + why) }
    function find(item, match) {
        if (!item || !item.visible) return null
        if (match(item)) return item
        for (const child of item.children) {
            const result = find(child, match)
            if (result) return result
        }
        return null
    }
    function named(name) { return find(settings?.pages, item => item.objectName === name) }
    function click(item, button = Qt.LeftButton) {
        if (!item) throw new Error("The requested control is missing")
        Scroll.reveal(item)
        events.mouseClick(item, item.width / 2, item.height / 2, button, Qt.NoModifier, -1)
    }
    function choose(name, label) {
        const control = named(name)
        click(find(control, item => item.clicked !== undefined && item.text === label))
    }
    function appearance() { main.openSettingsSection(qsTr("Appearance")) }
    function openThread() { click(shell.listPane.listView.itemAtIndex(0)) }
    StepDriver {
        id: driver
        windows: [main]
        timeout: 5000
        steps: [
            { what: "the inbox is ready", until: () => !!shell && main.visible && shell.listPane.listView.count > 2,
              then: () => {
                  test.clickedThread = shell.threads.threadId(2)
                  click(shell.listPane.listView.itemAtIndex(2), Qt.RightButton)
              } },
            { what: "open the clicked thread in a new tab", until: () => shell.readerActions.menu.opened,
              then: () => {
                  const action = shell.readerActions.menu.itemAt(0)
                  check(action.text === qsTr("Open in new tab"), "the thread menu offers a new tab")
                  click(action)
              } },
            { what: "the source inbox stays open", until: () => tabs.count === 2 && !shell.threadOpen,
              then: () => tabs.show(1) },
            { what: "the clicked thread opens in its tab", until: () => shell.threadOpen && shell.currentThread === test.clickedThread,
              then: () => tabs.show(0) },
            { what: "the original inbox returns", until: () => !shell.threadOpen && shell.mailbox === "inbox",
              then: () => shell.threads.archive(test.clickedThread) },
            { what: "the background tab's thread leaves the inbox", until: () => shell.threads.rowOf(test.clickedThread) < 0,
              then: () => tabs.show(1) },
            { what: "a missing thread tab never shows another thread", until: () => shell.pendingThread < 0 && !shell.threadOpen,
              then: () => tabs.show(0) },
            { what: "return from the missing thread tab", until: () => tabs.current === 0 && !shell.threadOpen,
              then: () => click(find(shell, item => item instanceof SidebarItem && item.text === qsTr("Starred")), Qt.RightButton) },
            { what: "open a mailbox in a new tab", until: () => !!find(main.contentItem, item => item.clicked !== undefined && item.text === qsTr("Open in new tab")),
              then: () => click(find(main.contentItem, item => item.clicked !== undefined && item.text === qsTr("Open in new tab"))) },
            { what: "the mailbox tab opens in the background", until: () => tabs.count === 3,
              then: () => { check(shell.mailbox === "inbox", "opening a mailbox tab preserves the current inbox"); tabs.show(2) } },
            { what: "the mailbox tab restores its destination", until: () => shell.mailbox === "starred",
              then: () => click(find(main.contentItem, item => item.objectName === "newTab")) },
            { what: "the plus opens a fresh inbox tab", until: () => tabs.count === 4 && shell.mailbox === "inbox" && !shell.threadOpen,
              then: () => tabs.show(0) },
            { what: "continue with the original inbox", until: () => tabs.current === 0 && shell.mailbox === "inbox",
              then: () => {
                  for (let index = 0; index < 10; index++)
                      tabs.openInBackground("mail", shell.tabLocation, "Extra " + index, "inbox")
              } },
            { what: "overflow arrows are available", until: () => !!find(main.contentItem, item => item.objectName === "scrollTabsRight"),
              then: () => click(find(main.contentItem, item => item.objectName === "scrollTabsRight")) },
            { what: "the right arrow reveals clipped tabs", until: () => find(main.contentItem, item => item.objectName === "tabViewport").contentX > 0,
              then: () => click(find(main.contentItem, item => item.objectName === "scrollTabsLeft")) },
            { what: "the left arrow returns to the first tabs", until: () => find(main.contentItem, item => item.objectName === "tabViewport").contentX === 0,
              then: appearance },
            { what: "reading settings are ready", until: () => !!named("readerModeControl") && !settings.pages.stack.busy,
              then: () => choose("readerModeControl", qsTr("Side peek")) },
            { what: "side peek is kept", until: () => shell.readerMode === "side", then: () => {
                check(settings.appearance.readerMode === "side", "the side peek setting is saved")
                main.closeSettings()
            } },
            { what: "open the side reader", until: () => !main.settingsOpen && shell.visible, then: openThread },
            { what: "the side reader opens", until: () => shell.peekShown && shell.readerMode === "side", then: () => {
                check(shell.listPane.visible && !shell.centerPeek, "side peek keeps the mail list visible")
                shell.readerActions.showThread(shell.currentThread, shell.readerArea.toolbar.moreButton, 0,
                                              shell.readerArea.toolbar.moreButton.height, false)
            } },
            { what: "the side menu stays in the reader", until: () => shell.readerActions.menu.opened, then: () => {
                const menu = shell.readerActions.menu
                check(menu.boundsItem === shell.readerArea, "the reader owns its context menu")
                check(menu.x >= 0 && menu.y >= 0 && menu.x + menu.width <= menu.boundsItem.width
                      && menu.y + menu.height <= menu.boundsItem.height, "the menu fits inside the side reader")
                menu.close()
            } },
            { what: "the side menu closes", until: () => !shell.readerActions.menu.visible, then: () => {
                shell.closeThread()
                appearance()
            } },
            { what: "choose centre peek", until: () => !!named("readerModeControl") && !settings.pages.stack.busy,
              then: () => { choose("readerModeControl", qsTr("Centre peek")); main.closeSettings() } },
            { what: "open the centre reader", until: () => !main.settingsOpen && shell.visible, then: openThread },
            { what: "the centre reader opens", until: () => shell.centerPeek, then: () => {
                check(settings.appearance.readerMode === "center", "the centre peek setting is saved")
                shell.closeThread()
                appearance()
            } },
            { what: "choose full screen", until: () => !!named("readerModeControl") && !settings.pages.stack.busy,
              then: () => { choose("readerModeControl", qsTr("Full screen")); main.closeSettings() } },
            { what: "open the full reader", until: () => !main.settingsOpen && shell.visible, then: openThread },
            { what: "the full reader opens", until: () => shell.peekShown && shell.readerMode === "full", then: () => {
                check(!shell.listPane.visible, "full screen gives the thread the mail surface")
                test.readerThread = shell.currentThread
                main.width = Theme.widthMedium - 40
            } },
            { what: "compact resize preserves the reader page", until: () => shell.compact && shell.page === 2,
              then: () => main.width = 1280 },
            { what: "expanded resize restores the same reader", until: () => !shell.compact && shell.threadOpen, then: () => {
                check(shell.currentThread === test.readerThread, "resizing keeps the reader's thread")
                shell.focusPage()
                check(shell.inside(main.activeFocusItem, shell.readerArea), "focus restoration targets the visible reader")
                shell.focusRegion(1)
                check(main.activeFocusItem?.visible && !shell.inside(main.activeFocusItem, shell.listPane),
                      "focus cycling skips the hidden list")
                shell.closeThread()
                shell.openInboxNotification(-1, test.readerThread, true)
            } },
            { what: "a notification reveals its requested reader", until: () => shell.threadOpen && shell.currentThread === test.readerThread,
              then: () => {
                shell.closeThread()
                click(shell.listPane.listView.itemAtIndex(1), Qt.RightButton)
            } },
            { what: "reply to another list thread", until: () => shell.readerActions.menu.opened,
              then: () => click(shell.readerActions.menu.itemAt(1)) },
            { what: "the other thread's sheet keeps the reader closed", until: () => shell.compose.sheet.opened,
              then: () => {
                check(!shell.threadOpen, "replying to another thread cannot reveal the current reader")
                shell.compose.sheet.close()
            } },
            { what: "the other reply sheet closes", until: () => !shell.compose.sheet.visible,
              then: () => {
                shell.compose.open("reply", shell.compose.message)
            } },
            { what: "reply from the closed list reveals the reader", until: () => shell.threadOpen && shell.compose.replying,
              then: () => shell.compose.closeReply() },
            { what: "the reply closes", until: () => !shell.compose.inlineEditing, then: () => {
                shell.closeThread()
                appearance()
            } },
            { what: "choose bottom-right compose", until: () => !!named("composePlacementControl") && !settings.pages.stack.busy,
              then: () => { choose("composePlacementControl", qsTr("Bottom right")); main.closeSettings() } },
            { what: "open a corner message", until: () => !main.settingsOpen && shell.visible,
              then: () => shell.compose.newMessage() },
            { what: "the corner composer opens", until: () => shell.compose.sheet.opened, then: () => {
                const sheet = shell.compose.sheet
                check(sheet.x > (main.width - sheet.width) / 2, "the composer opens at the right")
                check(Math.abs(sheet.x + sheet.width - main.width) <= 24, "the corner composer has a small right inset")
                sheet.subject = "Keep this draft while expanding"
                sheet.bodyEditor.insert(0, "The message stays in the same editor.")
                click(find(sheet.contentItem, item => item.objectName === "composeExpand"))
            } },
            { what: "the expanded composer stays centred and bounded", until: () => shell.compose.sheet.expanded, then: () => {
                const sheet = shell.compose.sheet
                check(sheet.width <= 840 && Math.abs(sheet.x - (main.width - sheet.width) / 2) <= 1,
                      "the expanded composer is centred and at most 840 px wide")
                check(sheet.subject === "Keep this draft while expanding"
                      && sheet.bodyEditor.text.includes("same editor"), "expansion keeps the draft text")
                click(find(sheet.contentItem, item => item.objectName === "composeExpand"))
            } },
            { what: "restore the corner composer", until: () => !shell.compose.sheet.expanded, then: () => {
                check(shell.compose.sheet.x > (main.width - shell.compose.sheet.width) / 2,
                      "restore returns to the corner")
                shell.compose.sheet.close()
            } },
            { what: "the corner draft closes", until: () => !shell.compose.sheet.visible, then: appearance },
            { what: "choose centred compose", until: () => !!named("composePlacementControl") && !settings.pages.stack.busy,
              then: () => { choose("composePlacementControl", qsTr("Centre")); main.closeSettings() } },
            { what: "open a centred message", until: () => !main.settingsOpen && shell.visible,
              then: () => shell.compose.newMessage() },
            { what: "the centred composer opens", until: () => shell.compose.sheet.opened, then: () => {
                const sheet = shell.compose.sheet
                check(!sheet.expanded && Math.abs(sheet.x - (main.width - sheet.width) / 2) <= 1,
                      "a fresh compose follows Centre and starts unexpanded")
                sheet.close()
            } },
            { what: "the composer closes", until: () => !shell.compose.sheet.visible,
              then: () => shell.compose.toast.close() },
            { what: "the save toast closes", until: () => !shell.compose.toast.visible },
        ]
    }
}
