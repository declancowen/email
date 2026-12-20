import QtQuick
import Hyperbox.Ui
import "support"

// Different subject lengths, status marks and hover actions keep the preview column in place.
Item {
    id: test
    readonly property bool busy: driver.busy
    property real previewX: 0
    property real previewWidth: 0
    ListModel {
        id: mail
        ListElement { from: "Lina"; subject: "Flight"; snippet: "The preview starts in its own column"; time: "09:41"; threadId: 1; count: 1; unread: false; attachment: false }
        ListElement { from: "Omar Farouk"; subject: "A much longer subject that should truncate before the preview"; snippet: "Another preview at the same column"; time: "Yesterday"; threadId: 2; count: 5; unread: true; attachment: true }
    }
    ListPane {
        id: list
        width: 1000
        height: 400
        title: "Inbox"
        titleIcon: "inbox"
        selectionEnabled: true
        viewOptions: true
        refreshAvailable: true
        commandSearch: true
        model: mail
    }
    function check(ok, why) { if (!ok) console.error("FAIL: " + why) }
    function named(item, name) {
        if (item.objectName === name) return item
        for (const child of item.children) {
            const found = named(child, name)
            if (found) return found
        }
        return null
    }
    function preview(index) {
        const row = list.listView.itemAtIndex(index)
        return row.previewItems[0]
    }
    function startX(item) { return item.mapToItem(list, 0, 0).x }
    StepDriver {
        id: driver
        steps: [
            { what: "wide rows have separate preview columns", until: () => list.listView.itemAtIndex(1) !== null,
              then: () => {
                  const first = preview(0), second = preview(1)
                  check(first.visible && second.visible, "both wide rows show their previews")
                  check(Math.abs(startX(first) - startX(second)) <= 0.5, "previews align despite different subject lengths and attachments")
                  previewX = startX(first)
                  previewWidth = first.width
                  const box = named(list, "selectAllThreads")
                  const action = list.viewButton
                  const rightInset = list.width - action.mapToItem(list, (action.width + action.iconSize) / 2, 0).x
                  check(Math.abs(startX(box) - rightInset) <= 0.5,
                        "the toolbar's left and right visible controls have equal insets: " + startX(box) + " vs " + rightInset)
                  list.listView.itemAtIndex(0).forceState = "hover"
              } },
            { what: "hover actions keep the preview still", until: () => list.listView.itemAtIndex(0).actionsShown,
              then: () => {
                  check(Math.abs(startX(preview(0)) - previewX) <= 0.5 && Math.abs(preview(0).width - previewWidth) <= 0.5,
                        "hover does not move or resize the preview")
                  list.listView.itemAtIndex(0).forceState = ""
                  list.width = 620
              } },
            { what: "narrow rows keep a consistent preview layout", then: () => {
                  const first = preview(0), second = preview(1)
                  check(first.visible === second.visible, "a narrow view shows or hides the preview column for the whole list")
                  if (first.visible) check(Math.abs(startX(first) - startX(second)) <= 0.5, "narrow previews stay aligned")
                  list.density = "comfortable"
                  list.width = 1000
              } },
            { what: "comfortable rows stay within the list", then: () => {
                  const first = preview(0), second = preview(1)
                  check(first.visible && second.visible, "comfortable rows have a dedicated preview column")
                  if (first.visible && second.visible) check(Math.abs(startX(first) - startX(second)) <= 0.5,
                      "comfortable previews share a left edge")
                  const row = list.listView.itemAtIndex(0)
                  row.actions = false
                  row.time = "November 2, 2025"
              } },
            { what: "long absolute dates have enough room", then: () => {
                  const stamp = named(list.listView.itemAtIndex(0), "threadTimestamp")
                  check(stamp.width >= Math.ceil(stamp.implicitWidth), "a long date cannot paint outside its reserved slot")
              } },
        ]
    }
}
