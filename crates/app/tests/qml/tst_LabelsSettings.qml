import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"
import "../../../ui/tests/support/reveal.js" as Scroll

// Real Settings controls feed the shared sidebar immediately, preserve full-path selection,
// remain account-scoped and survive a new Settings instance loading the saved file.
Item {
    id: test
    readonly property bool busy: driver.busy
    Main { id: main; width: 1280; height: 800; x: 40; y: 40; flags: Qt.Window | Qt.FramelessWindowHint }
    Item { parent: main.contentItem; TestEvent { id: events } }
    readonly property var shell: main.contentItem.children[0].children.find(c => c.item && c.item.compose)?.item ?? null
    readonly property var settings: main.contentItem.children[0].children.find(c => c.item && c.item.removeDialog)?.item ?? null
    readonly property var gmail: shell?.nav.accounts.find(a => a.name === "Gmail") ?? null
    readonly property var travel: gmail?.rows.find(row => row.folder === "Travel") ?? null
    readonly property var child: gmail?.rows.find(row => row.folder === "Travel/2026") ?? null
    property var reopened: null
    Component { id: savedPreferences; LabelPreferences {} }

    function check(ok, why) { if (!ok) throw new Error(why) }
    function find(item, match) {
        if (!item || !item.visible) return null
        if (match(item)) return item
        for (const c of item.children) { const found = find(c, match); if (found) return found }
        return null
    }
    function group() { return find(settings?.pages, item => item.objectName === "labelSettingsAccount" && item.accountData.id === gmail.id) }
    function row(folder) { return find(group(), item => item.objectName === "labelSettingsRow" && item.modelData.folder === folder) }
    function click(item) {
        check(!!item, "the requested control exists")
        Scroll.reveal(item)
        events.mouseClick(item, item.width / 2, item.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
    }
    function visiblePaths() { return shell.sidebarAccounts.find(a => a.id === gmail.id).rows.filter(r => r.folder).map(r => r.folder) }

    StepDriver {
        id: driver
        windows: [main]
        timeout: 6000
        steps: [
            { what: "mail and its nested labels are ready", until: () => !!child && !!travel,
              then: () => main.openSettingsSection(qsTr("Labels")) },
            { what: "Labels is a real Settings section", until: () => !!group() && !settings.pages.stack.busy,
              then: () => {
                  check(settings.section === qsTr("Labels"), "Labels is navigable")
                  check(row("Travel/2026").title === "Travel/2026", "the full nested path is displayed")
                  check(row("Travel/2026").visibilitySwitch.transitionDuration === Theme.duration.fast,
                        "label switches use the faster transition")
                  click(row("Travel/2026").visibilitySwitch)
              } },
            { what: "hidden child disappears only from the sidebar", until: () => !visiblePaths().includes("Travel/2026"),
              then: () => {
                  check(visiblePaths().includes("Travel"), "the parent remains visible")
                  check(!!row("Travel/2026") && !row("Travel/2026").visibilitySwitch.checked, "hidden labels stay manageable")
                  check(shell.searchAssistant.folders().some(f => f.clause.includes("Travel/2026")), "hidden labels remain searchable")
                  // Rapid reversal acts on the latest choice while the knob is still moving.
                  const toggle = row("Travel/2026").visibilitySwitch
                  click(toggle)
                  check(visiblePaths().includes("Travel/2026"), "show applies immediately")
                  click(toggle)
                  check(!visiblePaths().includes("Travel/2026") && !toggle.checked, "a quick reversal keeps the final hidden choice")
                  click(row("Travel").upButton)
              } },
            { what: "reordering changes the live sidebar", until: () => {
                  const paths = visiblePaths(); return paths.indexOf("Travel") < paths.indexOf("Receipts")
              }, then: () => {
                  const other = {id: 999, rows: [Object.assign({}, child)]}
                  check(main.labelPreferences.isVisible(other.id, other.rows[0]), "another account's equal label is independent")
                  main.labelPreferences.sync()
                  reopened = savedPreferences.createObject(test)
              } },
            { what: "saved preferences reload", until: () => !!reopened,
              then: () => {
                  check(!reopened.isVisible(gmail.id, child), "visibility survives reopening")
                  const paths = reopened.orderedRows(gmail).map(r => r.folder)
                  check(paths.indexOf("Travel") < paths.indexOf("Receipts"), "order survives reopening")
                  const renamed = Object.assign({}, child, { folder: "Travel/2027", label: "Travel/2027" })
                  check(renamed.remoteId && !reopened.isVisible(gmail.id, renamed), "provider identity follows a display-name change")
                  reopened.destroy(); reopened = null
                  main.width = 620
              } },
            { what: "narrow Labels page keeps controls usable", until: () => settings.narrow && !!row("Travel/2026"),
              then: () => {
                  click(row("Travel/2026").visibilitySwitch)
                  check(visiblePaths().includes("Travel/2026"), "a hidden label can be shown at narrow width")
                  click(find(group(), item => item.objectName === "labelReset"))
              } },
            { what: "reset restores visibility and server order", until: () => visiblePaths().join() === gmail.rows.filter(r => r.folder).map(r => r.folder).join(),
              then: () => { main.width = 1280; main.closeSettings(); shell.go(gmail.id, "", "Travel/2026") } },
            { what: "full-path folder selection remains exact", until: () => shell.folder === "Travel/2026" && shell.localRead,
              then: () => {
                  const selected = find(shell, item => item instanceof SidebarItem && item.current && item.text === "Travel/2026")
                  check(!!selected, "the full path selects its own sidebar row")
                  check(!find(shell, item => item instanceof SidebarItem && item.current && item.text === "Travel"), "the parent is not selected with the child")
                  main.labelPreferences.setVisible(gmail.id, child, false)
              } },
            { what: "hiding the open label preserves keyboard entry", until: () => !visiblePaths().includes("Travel/2026"),
              then: () => {
                  const sidebar = find(shell, item => item instanceof Sidebar && item.enabled)
                  check(!!sidebar, "the active sidebar exists")
                  sidebar.focusCurrent()
                  check(sidebar.tabEntry && sidebar.tabEntry.activeFocus && sidebar.tabEntry.focusPolicy === Qt.TabFocus,
                        "a visible mailbox remains reachable when the current label is hidden")
                  check(shell.folder === "Travel/2026", "hiding a label does not change its open view")
              } }
        ]
    }
}
