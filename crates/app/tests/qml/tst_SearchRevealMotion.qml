import QtQuick
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// Search uses the sidebar's reversible motion: space opens with the field, the same input is
// retained on reversal, a query keeps it open, and reduced motion settles without a transition.
Item {
    id: test
    readonly property bool busy: driver.busy
    AppShell { id: shell; anchors.fill: parent }
    readonly property var field: shell.listPane.search
    readonly property var slot: field.parent
    readonly property var reveal: slot?.parent
    property var kept: null
    property var below: null
    property real closedY: 0
    property real reversedAt: 0
    function check(ok, why) { if (!ok) throw new Error(why) }
    function fullHeight() { return Theme.controlMd }
    function openAndFocused() { return Math.abs(reveal.height - fullHeight()) < 0.01 && slot.opacity === 1 && field.input.activeFocus }
    function belowY() { return below.mapToItem(reveal.parent, 0, 0).y }
    function defocus() { shell.listPane.listView.forceActiveFocus(Qt.MouseFocusReason) }
    function runSearchCommand() {
        const source = shell.commandSources.find(source => source.rank === 1 && source.active)
        check(!!source, "Mail supplies commands to the palette")
        for (const group of source.groups()) {
            const command = group.items.find(item => item.id === "search")
            if (command) { command.run(); return }
        }
        throw new Error("The command palette does not offer Search")
    }

    StepDriver {
        id: driver
        steps: [
            { what: "the inbox and search host are ready", until: () => shell.threads.threadCount > 0 && shell.listPane.searchHost !== null,
              then: () => {
                  check(reveal.objectName === "sidebarSearchReveal" && !reveal.visible, "empty search starts closed")
                  below = reveal.parent.children.find(item => item instanceof Flickable)
                  check(!!below, "the sidebar's mailbox list follows search")
                  closedY = belowY()
                  kept = field
                  Theme.motionScale = 1
                  runSearchCommand()
              } },
            { what: "search opens through intermediate frames", layout: false,
              until: () => reveal.height > 0.1 && reveal.height < fullHeight() - 0.1,
              then: () => {
                  check(slot.opacity > 0 && slot.opacity < 1 && slot.y < 0, "the field fades and slides in")
                  check(belowY() > closedY && belowY() < closedY + fullHeight() + 12,
                        "mailboxes move with the reveal instead of jumping at its end")
              } },
            { what: "the field settles with keyboard focus", until: openAndFocused,
              then: () => {
                  check(field === kept && Math.abs(belowY() - closedY - fullHeight() - 12) <= 1,
                        "the same input fills the final search slot")
                  field.text = "flight"
                  defocus()
              } },
            { what: "a query keeps the field open out of focus", until: () => !field.input.activeFocus && field.hasQuery,
              then: () => {
                  check(Math.abs(reveal.height - fullHeight()) < 0.01 && reveal.visible, "a saved query keeps its search field")
                  field.clearQuery()
              } },
            { what: "empty search closes through intermediate frames", layout: false,
              until: () => reveal.visible && reveal.height > 0.1 && reveal.height < fullHeight() * 0.7,
              then: () => {
                  check(!reveal.enabled && slot.opacity > 0 && slot.opacity < 1, "closing content stays drawn without taking input")
                  reversedAt = reveal.height
                  shell.openSearch()
                  check(reveal.height === reversedAt && field === kept, "reopening retains the field and its current geometry")
              } },
            { what: "reversal grows from the current frame", layout: false,
              until: () => reveal.height > reversedAt + 0.1 && reveal.height < fullHeight() - 0.1 },
            { what: "the reversed reveal settles", until: openAndFocused,
              then: defocus },
            { what: "switching to reduced motion finishes a close", layout: false,
              until: () => reveal.height > 0.1 && reveal.height < fullHeight() - 0.1,
              then: () => Theme.motionScale = 0 },
            { what: "the closed slot leaves no space", until: () => !reveal.visible && reveal.implicitHeight === 0,
              then: () => {
                  check(Math.abs(belowY() - closedY) <= 1, "the mailbox list returns to its original position")
                  shell.openSearch()
              } },
            { what: "reduced motion opens at once", until: openAndFocused,
              then: () => {
                  check(field === kept, "reduced motion also keeps the same input")
                  defocus()
              } },
            { what: "reduced motion closes at once", until: () => !reveal.visible && reveal.implicitHeight === 0,
              then: () => shell.sidebarExpanded = false },
            { what: "Search also works with the sidebar collapsed", until: () => shell.navWidth === 0 && shell.listPane.searchHost === null,
              then: () => { Theme.motionScale = 1; runSearchCommand() } },
            { what: "the command restores the sidebar and its search field", until: () => shell.sidebarExpanded && shell.listPane.searchHost !== null && openAndFocused(),
              then: () => {
                  check(field === kept && reveal.objectName === "sidebarSearchReveal", "the command returns the same field to the sidebar")
                  defocus()
              } },
            { what: "the command's empty search closes cleanly", until: () => !reveal.visible && reveal.implicitHeight === 0 }
        ]
    }
}
