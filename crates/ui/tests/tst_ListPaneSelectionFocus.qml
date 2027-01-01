import QtQuick
import QtTest
import Hyperbox.Ui
import "support"

// A checkbox does not turn the list's old current row into a phantom hover. Pointer checks
// leave only checked/hovered rows filled; actual keyboard navigation and context menus keep
// their own cursor feedback, including after a reorder.
Item {
    id: test
    readonly property bool busy: driver.busy
    TestEvent { id: input }
    ListModel {
        id: threads
        ListElement { threadId: 1; from: "First sender"; subject: "First"; checked: false }
        ListElement { threadId: 2; from: "Second sender"; subject: "Second"; checked: false }
        ListElement { threadId: 3; from: "Old cursor"; subject: "Third"; checked: false }
        ListElement { threadId: 4; from: "Next sender"; subject: "Fourth"; checked: false }
    }
    ListPane {
        id: pane
        anchors.fill: parent
        model: threads
        showCurrentThread: false
        selectionEnabled: true
        selecting: selectedCount > 0
        onCursorMoved: keyboardCursor = true
        onToggleRequested: index => {
            threads.setProperty(index, "checked", !threads.get(index).checked)
            test.recount()
        }
        onSelectAllRequested: {
            for (let i = 0; i < threads.count; i++) threads.setProperty(i, "checked", true)
            test.recount()
        }
    }
    readonly property var view: pane.listView
    function row(index) { return view.itemAtIndex(index) }
    function find(item, name) {
        if (item.objectName === name) return item
        for (const child of item.children) {
            const found = find(child, name)
            if (found) return found
        }
        return null
    }
    function check(ok, why) { if (!ok) throw new Error(why) }
    function recount() {
        let count = 0
        for (let i = 0; i < threads.count; i++) count += Number(threads.get(i).checked)
        pane.selectedCount = count
    }
    function leaveRows() { input.mouseMove(pane, 20, 10, -1, Qt.NoButton, Qt.NoModifier) }
    function clickBox(index) {
        const box = find(row(index), "rowCheckbox")
        check(!!box, "the checkbox is instantiated")
        input.mouseClick(box, box.width / 2, box.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
        leaveRows()
    }
    StepDriver {
        id: driver
        steps: [
            { what: "the list has a retained cursor", until: () => !!row(3), then: () => {
                  Theme.motionScale = 0
                  view.currentIndex = 2
                  view.forceActiveFocus()
                  input.mouseMove(row(0), row(0).width / 2, row(0).height / 2, -1, Qt.NoButton, Qt.NoModifier)
              } },
            { what: "check another row", until: () => !!find(row(0), "rowCheckbox"), then: () => clickBox(0) },
            { what: "only the checked row is selected", then: () => {
                  check(row(0).checked && row(0).showSelected, "the clicked row is selected")
                  check(!row(2).focused && !row(2).showHover, "the old cursor is not a second hover")
                  input.keyClick(Qt.Key_Down, Qt.NoModifier, -1)
              } },
            { what: "keyboard navigation still paints the cursor", until: () => view.currentIndex === 3, then: () => {
                  check(row(3).focused && pane.keyboardCursor, "the real keyboard cursor is visible")
                  clickBox(1)
              } },
            { what: "a pointer check ends keyboard cursor feedback", then: () => {
                  check(pane.selectedCount === 2 && row(1).checked, "the second pointer check is kept")
                  check(!row(3).focused && !pane.keyboardCursor, "the previous keyboard cursor no longer looks hovered")
                  threads.move(0, 3, 1)
              } },
            { what: "reordering preserves checked identities without a stray fill", then: () => {
                  check(row(0).model.threadId === 2 && row(0).checked, "the second selected ID remains checked")
                  check(row(3).model.threadId === 1 && row(3).checked, "the first selected ID remains checked")
                  check(!row(1).focused && !row(2).focused, "unselected rows remain unfilled")
                  pane.contextThread = 3
              } },
            { what: "the context-menu target remains visible deliberately", then: () => {
                  check(row(1).focused, "the menu target has feedback")
                  pane.contextThread = -1
                  pane.keyboardCursor = true
                  const all = find(pane, "selectAllThreads")
                  input.mouseClick(all, all.width / 2, all.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
                  leaveRows()
              } },
            { what: "pointer select-all does not paint a keyboard cursor", then: () => {
                  check(pane.selectedCount === 4 && !pane.keyboardCursor, "select-all resets pointer modality")
              } }
        ]
    }
}
