import QtQuick
import QtQuick.Layouts
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// Measure held input, not just the settled frame: repeated events must never drag the page
// out of its pane. Use native platform input through the same owner as the real mail views.
Item {
    id: test
    readonly property bool busy: driver.busy
    property string surface: "mailbox"
    property bool atBottom: false
    property double released: 0
    ListModel { id: threads }
    ListPane { id: pane; anchors.fill: parent; model: threads; showCurrentThread: false; visible: test.surface === "mailbox" }
    ReaderPane {
        id: reader
        anchors.fill: parent
        visible: test.surface !== "mailbox"
        Rectangle { Layout.fillWidth: true; implicitHeight: 5000; color: Theme.island }
    }
    readonly property var view: surface === "mailbox" ? pane.listView : reader.flickable
    readonly property var scroller: find(view)
    readonly property real direction: atBottom ? -1 : 1
    function find(item) {
        if (item instanceof WheelScroller) return item
        for (const child of item.children) {
            const found = find(child)
            if (found) return found
        }
        return null
    }
    function check(ok, why) { if (!ok) throw new Error(surface + (atBottom ? " bottom: " : " top: ") + why) }
    function offset() { return view.contentItem.mapToItem(view, 0, 0).y + view.contentY }
    function wheel(pixels, phase = Qt.ScrollUpdate) {
        const p = view.mapToItem(null, view.width / 2, view.height / 2)
        WheelInput.send(p.x, p.y, pixels, pixels * 8, phase, true)
    }
    function begin() {
        view.contentY = atBottom ? scroller.maxY() : scroller.minY()
        wheel(0, Qt.ScrollBegin)
    }
    function end() { wheel(0, Qt.ScrollEnd); released = Date.now() }
    function bounded() {
        const limit = 32
        check(Math.abs(offset()) <= limit + 0.1, "held stretch exceeds " + limit + " px: " + offset())
        check(view.contentY === (atBottom ? scroller.maxY() : scroller.minY()), "content stays at its real edge")
    }
    function steps(surface, bottom) {
        const out = [
            { what: surface + " opens", then: () => { test.surface = surface; test.atBottom = bottom } },
            { what: "the edge is ready", until: () => scroller && view.contentHeight > view.height && view.height > 400,
              then: () => { Theme.motionScale = 1; scroller.elastic = true; test.begin() } }
        ]
        for (let i = 0; i < 40; i++) out.push({
            what: "held pull event " + i,
            then: () => { test.wheel(test.direction * 160); test.bounded() }
        })
        return out.concat([
            { what: "reversal responds without unwinding hidden distance", then: () => {
                  const before = Math.abs(offset())
                  test.wheel(-test.direction * 40)
                  check(Math.abs(offset()) < before - 1, "reverse input reduces the visible stretch immediately")
                  test.end()
              } },
            { what: "release settles promptly", until: () => Math.abs(offset()) < 0.5,
              then: () => {
                  check(Date.now() - test.released < 650, "release returns promptly")
                  test.begin()
                  test.wheel(test.direction * 400)
                  check(Math.abs(Math.abs(offset()) - 20) < 0.1, "400 px uses upstream's 20 px stretch: " + offset())
                  test.wheel(test.direction * 6000, Qt.ScrollMomentum)
                  test.bounded()
                  test.end()
              } },
            { what: "momentum also settles", until: () => Math.abs(offset()) < 0.5,
              then: () => Theme.motionScale = 0 }
        ])
    }
    Component.onCompleted: {
        for (let i = 0; i < 160; i++) threads.append({threadId:i, from:"Sender " + i, subject:"Subject " + i})
    }
    StepDriver {
        id: driver
        interval: 20
        timeout: 1500
        steps: test.steps("mailbox", false).concat(test.steps("mailbox", true), test.steps("reader", false), test.steps("reader", true))
    }
}
