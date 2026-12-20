import QtQuick
import Hyperbox.Ui
import "support"

// A fast direction change should use rows already prepared outside the viewport. The cache
// stays proportional to the window, rather than creating the whole mailbox.
Item {
    id: test
    readonly property bool busy: driver.busy
    property int topIndex: -1
    property int bottomIndex: -1
    property real position: 0
    ListModel { id: threads }
    ListPane {
        id: pane
        anchors.fill: parent
        model: threads
        currentIndex: -1
    }
    Component.onCompleted: {
        for (let i = 0; i < 500; i++)
            threads.append({threadId:i, from:"Sender " + i, subject:"Subject " + i,
                snippet:"Preview", time:"1 hr ago", unread:false})
    }
    readonly property var view: pane.listView
    function check(ok, why) { if (!ok) throw new Error(why) }
    function shownRows() {
        return view.contentItem.children.filter(item => item.pooled === false && item.index >= 0)
    }
    function cached() {
        return !!view.itemAtIndex(topIndex) && !!view.itemAtIndex(bottomIndex)
    }
    function visibleRowsReady() {
        const first = view.indexAt(20, view.contentY + 1)
        const last = view.indexAt(20, view.contentY + view.height - 1)
        check(first >= 0 && last >= first, "the viewport has rows")
        for (let i = first; i <= last; i++)
            check(view.itemAtIndex(i)?.from === "Sender " + i, "visible row " + i + " is ready with its correct data")
    }
    StepDriver {
        id: driver
        steps: [
            { what: "a long mailbox", until: () => view.itemAtIndex(0) !== null,
              then: () => view.positionViewAtIndex(230, ListView.Beginning) },
            { what: "scroll forward through prepared rows", until: () => view.itemAtIndex(250) !== null,
              then: () => view.positionViewAtIndex(250, ListView.Beginning) },
            { what: "the middle of the mailbox is laid out", until: () => view.itemAtIndex(250) !== null,
              then: () => {
                  const rowHeight = view.itemAtIndex(250).height + view.spacing
                  const extra = Math.floor(view.height * 0.75 / rowHeight)
                  test.topIndex = 250 - extra
                  test.bottomIndex = 250 + Math.floor(view.height / rowHeight) + extra
                  test.position = view.contentY
              } },
            { what: "rows on both sides are already prepared", until: () => test.cached(),
              then: () => {
                  check(shownRows().length < 100, "the cache stays bounded instead of constructing all 500 rows")
                  view.contentY = test.position + view.height * 0.65
              } },
            { what: "a fast swipe down has ready rows", then: () => {
                  test.visibleRowsReady()
                  view.contentY = test.position - view.height * 0.65
              } },
            { what: "a direction reversal has ready rows", then: () => test.visibleRowsReady() }
        ]
    }
}
