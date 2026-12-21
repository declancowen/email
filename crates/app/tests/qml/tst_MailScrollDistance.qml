import QtQuick
import QtQuick.Layouts
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// Native Mac finger and momentum deltas must be consumed once at their supplied distance,
// consistently in the mailbox, full reader and peeks. A lift must not invent a second glide.
Item {
    id: test
    readonly property bool busy: driver.busy
    property string surface: "mailbox"
    property real start: 0
    property real stopped: 0
    ListModel { id: threads }
    ListPane { id: pane; anchors.fill: parent; model: threads; showCurrentThread: false; visible: test.surface === "mailbox" }
    ReaderPane {
        id: reader
        anchors.fill: parent
        visible: test.surface !== "mailbox"
        Rectangle { Layout.fillWidth: true; implicitHeight: 5000; color: Theme.island }
    }
    readonly property var view: surface === "mailbox" ? pane.listView : reader.flickable
    function wheel(pixels, phase) {
        const p = view.mapToItem(null, view.width / 2, view.height / 2)
        WheelInput.send(p.x, p.y, pixels, pixels * 8, phase, true)
    }
    function check(ok, why) { if (!ok) throw new Error(test.surface + ": " + why) }
    function steps(surface) {
        return [
            { what: surface + " opens", then: () => test.surface = surface },
            { what: surface + " has room to scroll", until: () => view.contentHeight > view.height * 2,
              then: () => {
                  Theme.motionScale = 1
                  view.contentY = view.originY + 600
                  test.start = view.contentY
                  test.wheel(0, Qt.ScrollBegin)
                  test.wheel(-20, Qt.ScrollUpdate)
              } },
            { what: surface + " follows a short continuous swipe", then: () => test.wheel(-20, Qt.ScrollUpdate) },
            { what: surface + " finishes the direct travel", then: () => {
                  test.wheel(-20, Qt.ScrollUpdate)
                  const expected = Qt.platform.os === "osx" ? 60 : 150
                  check(Math.abs(view.contentY - test.start - expected) < 1,
                      "60 px of direct input moves " + (view.contentY - test.start) + " px; expected " + expected)
                  test.wheel(0, Qt.ScrollEnd)
                  test.stopped = view.contentY
              } },
            { what: surface + " does not add a glide after the native lift", until: () => driver.waited >= 180,
              then: () => {
                  if (Qt.platform.os === "osx") check(Math.abs(view.contentY - test.stopped) < 1,
                      "the native lift adds no unsupplied motion")
                  test.wheel(0, Qt.ScrollBegin)
                  test.start = view.contentY
                  test.wheel(-15, Qt.ScrollMomentum)
                  test.wheel(-15, Qt.ScrollMomentum)
              } },
            { what: surface + " consumes native momentum once", then: () => {
                  test.wheel(-15, Qt.ScrollMomentum)
                  test.wheel(-15, Qt.ScrollMomentum)
                  if (Qt.platform.os === "osx") check(Math.abs(view.contentY - test.start - 60) < 1,
                      "60 px of native momentum is not amplified")
                  test.wheel(0, Qt.ScrollEnd)
                  test.stopped = view.contentY
              } },
            { what: surface + " stops when native momentum stops", until: () => driver.waited >= 180,
              then: () => {
                  if (Qt.platform.os === "osx") check(Math.abs(view.contentY - test.stopped) < 1,
                      "native momentum has no second synthetic tail")
                  test.wheel(0, Qt.ScrollBegin)
                  test.start = view.contentY
                  test.wheel(-80, Qt.ScrollUpdate)
              } },
            { what: surface + " continues a long swipe", then: () => test.wheel(-80, Qt.ScrollUpdate) },
            { what: surface + " keeps long-swipe distance", then: () => test.wheel(-80, Qt.ScrollUpdate) },
            { what: surface + " finishes a long swipe", then: () => {
                  test.wheel(-80, Qt.ScrollUpdate)
                  const expected = Qt.platform.os === "osx" ? 320 : 800
                  check(Math.abs(view.contentY - test.start - expected) < 1,
                      "320 px of direct input is not amplified")
                  test.wheel(0, Qt.ScrollEnd)
                  test.stopped = view.contentY
              } },
            { what: surface + " stops after the long swipe", until: () => driver.waited >= 180,
              then: () => {
                  if (Qt.platform.os === "osx") check(Math.abs(view.contentY - test.stopped) < 1,
                      "a long native swipe adds no unsupplied tail")
                  Theme.motionScale = 0
              } }
        ]
    }
    Component.onCompleted: {
        for (let i = 0; i < 160; i++) threads.append({threadId:i, from:"Sender " + i, subject:"Subject " + i})
    }
    StepDriver {
        id: driver
        interval: 20
        steps: test.steps("mailbox").concat(test.steps("full"), test.steps("peek"))
    }
}
