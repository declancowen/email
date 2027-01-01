import QtQuick
import QtQuick.Layouts
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// A swipe with momentum, as Qt's Cocoa plugin sends it (qnsview_mouse.mm): no ScrollEnd when the
// fingers lift into momentum, the first momentum event is a ScrollUpdate, then ScrollMomentum
// until it dies out, and only then the ScrollEnd. AppKit's scroll views let go of the edge at the
// lift, bounce once where momentum meets an end and drop the rest of it; the momentum stays with
// the view the fingers scrolled, and with the content they scrolled.
Item {
    id: test
    readonly property bool busy: driver.busy
    readonly property bool mac: Qt.platform.os === "osx"
    property string surface: "mailbox"
    property bool atBottom: false
    readonly property real direction: atBottom ? -1 : 1
    property real before: 0
    property real peak: 0
    property int back: -1
    ListModel { id: threads }
    RowLayout {
        anchors.fill: parent
        spacing: 0
        ListPane { id: pane; Layout.fillHeight: true; Layout.preferredWidth: 400; model: threads; showCurrentThread: false }
        ReaderPane {
            id: reader
            Layout.fillWidth: true
            Layout.fillHeight: true
            Rectangle { Layout.fillWidth: true; implicitHeight: 5000; color: Theme.island }
        }
    }
    // The recognizer that keeps a gesture's momentum in place is made with the first Gestures item.
    Item { Gestures.swipe: Qt.Horizontal }
    // The desktop's own pointer: when it crosses the window during a run, it ends a stretch by design.
    HoverHandler { id: pointer }
    property point fingers: Qt.point(0, 0)
    function crossed() {
        const at = pointer.point.scenePosition
        return Math.hypot(at.x - fingers.x, at.y - fingers.y) > 4
    }
    readonly property var view: surface === "mailbox" ? pane.listView : reader.flickable
    readonly property var scroller: find(view)
    function find(item) {
        if (item instanceof WheelScroller) return item
        for (const child of item.children) {
            const found = find(child)
            if (found) return found
        }
        return null
    }
    function check(ok, why) { if (!ok) throw new Error(surface + (atBottom ? " bottom: " : " top: ") + why) }
    function edge() { return atBottom ? scroller.maxY() : scroller.minY() }
    // The stretch on screen, positive past the edge under test.
    function offset() { return direction * (view.contentItem.mapToItem(view, 0, 0).y + view.contentY) }
    function wheel(pixels, phase, over = view) {
        const p = over.mapToItem(null, over.width / 2, over.height / 2)
        // The pointer is where the fingers scroll, not where the desktop's is: a pointer that is
        // somewhere else ends a stretch.
        if (phase === Qt.ScrollBegin) {
            fingers = Qt.point(p.x, p.y)
            WheelInput.movePointer(p.x, p.y)
        }
        WheelInput.send(p.x, p.y, pixels, pixels * 2, phase, true)
    }
    function pull() {
        wheel(0, Qt.ScrollBegin)
        for (let i = 0; i < 5; i++) wheel(direction * 40, Qt.ScrollUpdate)
        check(Math.abs(offset() - 10) < 0.1, "fingers hold the stretch: " + offset())
    }
    function watch() { peak = 0; back = -1 }
    // One momentum event per step: a second or so of a fading swipe.
    function momentum(what, count) {
        const out = []
        for (let i = 0; i < count; i++) out.push({ what: what + ", momentum event " + i, layout: false, then: () => {
            test.wheel(test.direction * Math.round(48 * Math.exp(-i / 20)), Qt.ScrollMomentum)
            test.peak = Math.max(test.peak, test.offset())
            if (test.peak > 1 && test.offset() < 0.5 && test.back < 0) test.back = i
        } })
        return out
    }
    function edgeSteps(surface, bottom) {
        return [
            { what: surface + " flicks to an end", then: () => {
                  test.surface = surface
                  test.atBottom = bottom
              } },
            { what: "a flick that reaches the end in its momentum", until: () => view.contentHeight > view.height * 2, then: () => {
                  scroller.elastic = true
                  view.contentY = test.edge() + test.direction * 260
                  test.wheel(0, Qt.ScrollBegin)
                  test.wheel(test.direction * 30, Qt.ScrollUpdate)
              } },
            { what: "the fingers move on", layout: false, then: () => test.wheel(test.direction * 40, Qt.ScrollUpdate) },
            { what: "the lift, with no ScrollEnd", layout: false, then: () => { test.watch(); test.wheel(test.direction * 48, Qt.ScrollUpdate) } },
        ].concat(momentum("the flick", 45), [
            { what: "the flick bounced once", then: () => {
                  check(Math.abs(view.contentY - test.edge()) < 1, "the content rests at its end")
                  check(test.peak > 4, "momentum bounces at the end, peak " + test.peak.toFixed(1))
                  check(test.peak <= 32.1, "the bounce stays within its limit, peak " + test.peak.toFixed(1))
                  check(test.back >= 0, "the bounce ends while momentum still runs, now at " + test.offset().toFixed(1))
                  test.wheel(0, Qt.ScrollEnd)
                  check(test.offset() < 0.5, "the end of the momentum moves nothing")
              } },
            { what: "a pull held at the end", then: () => test.pull() },
            { what: "fingers that rest keep it", until: () => driver.waited >= 200 && (test.offset() === 0 || test.offset() > 9.9), then: () => {
                  if (test.offset() === 0 && test.crossed()) test.pull()
                  check(Math.abs(test.offset() - 10) < 0.1, "resting fingers keep the stretch: " + test.offset())
                  test.watch()
                  test.wheel(test.direction * 20, Qt.ScrollUpdate)
              } },
        ], momentum("the pull", 45), [
            { what: "the pull went back at the lift", then: () => {
                  check(test.peak <= 11.1, "momentum does not pull further: " + test.peak.toFixed(1))
                  check(test.back >= 0, "the stretch ends at the lift, now at " + test.offset().toFixed(1))
                  test.wheel(0, Qt.ScrollEnd)
              } },
            { what: "fingers turn back from a stretch", then: () => {
                  test.wheel(0, Qt.ScrollBegin)
                  test.wheel(test.direction * 400, Qt.ScrollUpdate)
                  check(Math.abs(test.offset() - 20) < 0.1, "a 20 px stretch: " + test.offset())
                  test.wheel(-test.direction * 8, Qt.ScrollUpdate)
                  check(Math.abs(test.offset() - 12) < 0.1, "the content follows the fingers back: " + test.offset())
                  test.wheel(-test.direction * 30, Qt.ScrollUpdate)
                  check(test.offset() < 0.1, "the stretch is over")
                  check(Math.abs(Math.abs(view.contentY - test.edge()) - 18) < 1, "the rest scrolls: " + (view.contentY - test.edge()))
                  test.wheel(0, Qt.ScrollEnd)
              } },
        ])
    }
    Component.onCompleted: {
        for (let i = 0; i < 160; i++) threads.append({threadId:i, from:"Sender " + i, subject:"Subject " + i})
    }
    StepDriver {
        id: driver
        interval: 16
        steps: [{ what: "full motion, on a Mac", then: () => Theme.motionScale = 1 }].concat(!test.mac ? [] : [].concat(
            edgeSteps("mailbox", false), edgeSteps("mailbox", true), edgeSteps("reader", false), edgeSteps("reader", true),
            [{ what: "momentum from the mailbox, the pointer now over the email", then: () => {
                  test.surface = "mailbox"
                  test.atBottom = true
                  pane.listView.contentY = pane.listView.originY + 300
                  reader.flickable.contentY = 300
                  test.wheel(0, Qt.ScrollBegin)
                  test.wheel(-40, Qt.ScrollUpdate)
                  test.before = pane.listView.contentY
                  for (let i = 0; i < 5; i++) test.wheel(-20, Qt.ScrollMomentum, reader.flickable)
                  check(reader.flickable.contentY === 300, "the email does not take the mailbox's momentum: " + reader.flickable.contentY)
                  check(Math.abs(pane.listView.contentY - test.before - 100) < 1, "the mailbox keeps it: " + (pane.listView.contentY - test.before))
                  test.wheel(0, Qt.ScrollEnd, reader.flickable)
                  test.wheel(0, Qt.ScrollBegin, reader.flickable)
                  test.wheel(-20, Qt.ScrollUpdate, reader.flickable)
                  check(Math.abs(reader.flickable.contentY - 320) < 1, "the next swipe is the email's: " + reader.flickable.contentY)
                  test.wheel(0, Qt.ScrollEnd, reader.flickable)
              } },
              { what: "another email opens during momentum", then: () => {
                  test.surface = "reader"
                  test.wheel(0, Qt.ScrollBegin)
                  test.wheel(-40, Qt.ScrollUpdate)
                  test.wheel(-30, Qt.ScrollMomentum)
                  reader.follow()
                  test.wheel(-30, Qt.ScrollMomentum)
                  check(reader.flickable.contentY === reader.flickable.originY, "the last email's momentum does not move it: " + reader.flickable.contentY)
                  check(reader.following, "nor end its place")
                  test.wheel(0, Qt.ScrollEnd)
                  test.wheel(0, Qt.ScrollBegin)
                  test.wheel(-40, Qt.ScrollUpdate)
                  test.wheel(-30, Qt.ScrollMomentum)
                  check(Math.abs(reader.flickable.contentY - reader.flickable.originY - 70) < 1, "the next swipe has its momentum")
                  // A reading key during the momentum takes over, as it does from a glide.
                  test.before = reader.flickable.contentY
                  scroller.key({ key: Qt.Key_Space, modifiers: Qt.NoModifier, accepted: false })
                  test.wheel(-30, Qt.ScrollMomentum)
              } },
              { what: "the key's page", until: () => driver.waited >= 250, then: () => {
                  check(Math.abs(reader.flickable.contentY - test.before - (reader.flickable.height - 64)) < 1,
                        "momentum does not cut the key's step short: " + (reader.flickable.contentY - test.before))
                  test.wheel(0, Qt.ScrollEnd)
                  // So does a press.
                  test.wheel(0, Qt.ScrollBegin)
                  test.wheel(40, Qt.ScrollUpdate)
                  test.before = reader.flickable.contentY
                  const p = view.mapToItem(null, view.width / 2, view.height / 2)
                  WheelInput.click(p.x, p.y, Qt.LeftButton)
                  test.wheel(30, Qt.ScrollMomentum)
                  check(reader.flickable.contentY === test.before, "a press ends the momentum: " + (reader.flickable.contentY - test.before))
                  test.wheel(0, Qt.ScrollEnd)
                  Theme.motionScale = 0
              } }]))
    }
}
