import QtQuick
import QtQuick.Layouts
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// Platform wheel input: mailbox pulls visibly follow the fingers at both ends, keep the
// excess of an event that crosses an edge, and retain the quick rebound and in-bounds travel.
Item {
    id: test
    readonly property bool busy: driver.busy
    property double released: 0
    property real before: 0
    ListModel { id: threads }
    ListPane { id: pane; anchors.fill: parent; model: threads; showCurrentThread: false }
    ReaderPane {
        id: reader
        visible: false
        anchors.fill: parent
        Rectangle { Layout.fillWidth: true; implicitHeight: 4000; color: Theme.island }
    }
    readonly property var view: reader.visible ? reader.flickable : pane.listView
    readonly property var scroller: find(view)
    function find(item) {
        if (item instanceof WheelScroller) return item
        for (const child of item.children) {
            const result = find(child)
            if (result) return result
        }
        return null
    }
    function check(ok, why) { if (!ok) throw new Error(why) }
    // Observe the actual visual position, independently of the scroller's intent distance.
    function offset() { return view.contentItem.mapToItem(view, 0, 0).y + view.contentY }
    function wheel(pixels, phase = Qt.ScrollUpdate) {
        const p = view.mapToItem(null, view.width / 2, view.height / 2)
        WheelInput.send(p.x, p.y, pixels, pixels * 8, phase, true)
    }
    function begin(y) { view.contentY = y; wheel(0, Qt.ScrollBegin) }
    function end() { wheel(0, Qt.ScrollEnd); released = Date.now() }
    Component.onCompleted: {
        for (let i = 0; i < 100; i++) threads.append({threadId:i, from:"Sender " + i,
            subject:"Subject " + i, snippet:"Preview", unread:false})
    }
    StepDriver {
        id: driver
        timeout: 1500
        steps: [
            { what: "a scrollable mailbox", until: () => !!scroller && view.contentHeight > view.height,
              then: () => {
                  Theme.motionScale = 1
                  scroller.elastic = true
                  test.begin(scroller.minY())
                  test.wheel(80)
                  check(offset() >= 3 && offset() <= 6, "an 80 px top pull has visible travel: " + offset())
                  test.end()
              } },
            { what: "top release still returns promptly", until: () => Math.abs(offset()) < 0.5,
              then: () => {
                  check(Date.now() - test.released < 650, "the restored resistance keeps the quick rebound")
                  test.begin(scroller.minY() + 300)
                  test.before = view.contentY
                  test.wheel(60)
                  check(Math.abs(view.contentY - (test.before - 60 * scroller.touchpadFactor)) < 1,
                      "ordinary travel is unchanged")
                  check(Math.abs(offset()) < 0.5, "ordinary travel does not stretch")
                  test.end()
                  test.begin(scroller.minY() + 50)
                  test.wheel(130)
                  check(view.contentY === scroller.minY(), "the crossing event reaches the top")
                  check(offset() >= 3 && offset() <= 6, "its excess visibly stretches the top immediately")
                  test.end()
              } },
            { what: "crossing the bottom keeps its excess too", until: () => Math.abs(offset()) < 0.5,
              then: () => {
                  test.begin(scroller.maxY() - 50)
                  test.wheel(-130)
                  check(view.contentY === scroller.maxY(), "the crossing event reaches the bottom")
                  check(offset() <= -3 && offset() >= -6, "the bottom pull follows the fingers too: " + offset())
                  test.end()
              } },
            { what: "bottom release still returns promptly", until: () => Math.abs(offset()) < 0.5,
              then: () => {
                  check(Date.now() - test.released < 650, "the bottom keeps the quick rebound")
                  test.begin(scroller.minY())
                  test.wheel(80)
                  test.wheel(-2)
                  check(Math.abs(offset() - 2) < 0.1, "reversing takes the content back with the fingers: " + offset())
                  test.wheel(-60)
                  check(Math.abs(offset()) < 0.5 && view.contentY > scroller.minY(), "the rest of a reversal scrolls into the list")
                  test.end()
                  test.begin(scroller.minY())
                  test.wheel(80)
                  test.end()
              } },
            { what: "fingers can interrupt a rebound continuously", until: () => offset() > 0.5 && offset() < 3.5,
              then: () => {
                  test.before = offset()
                  test.wheel(0, Qt.ScrollBegin)
                  test.wheel(10)
                  check(offset() > test.before && offset() < test.before + 1.5,
                      "interrupting a rebound has no position jump: " + test.before + " to " + offset())
                  test.end()
              } },
            { what: "a long pull stays restrained", until: () => Math.abs(offset()) < 0.5,
              then: () => {
                  test.begin(scroller.minY())
                  test.wheel(400)
                  check(Math.abs(offset() - 20) < 0.1, "a long pull does not drag the mailbox excessively: " + offset())
                  test.end()
              } },
            { what: "the interrupted spring settles", until: () => Math.abs(offset()) < 0.5,
              then: () => { pane.visible = false; reader.visible = true } },
            { what: "an open email follows the same edge pull", until: () => view.contentHeight > view.height,
              then: () => {
                  scroller.elastic = true
                  test.begin(scroller.minY())
                  test.wheel(80)
                  check(offset() >= 3 && offset() <= 6, "the open-email edge follows the same finger distance")
                  test.end()
              } },
            { what: "the reader keeps native in-bounds movement", until: () => Math.abs(offset()) < 0.5,
              then: () => {
                  test.begin(scroller.minY() + 300)
                  test.before = view.contentY
                  test.wheel(60)
                  check(Math.abs(view.contentY - (test.before - 60 * scroller.touchpadFactor)) < 1,
                      "the reader's ordinary native distance is unchanged")
                  test.end()
                  test.begin(scroller.maxY() - 50)
                  test.wheel(-130)
                  check(offset() <= -3 && offset() >= -6, "an open email follows its bottom edge pull too")
                  test.end()
              } },
            { what: "the reader edge settles", until: () => Math.abs(offset()) < 0.5,
              then: () => Theme.motionScale = 0 }
        ]
    }
}
