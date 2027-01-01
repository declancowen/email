import QtQuick
import QtTest
import Hyperbox.Ui
import "support"

// Deliberate direct finger travel beyond the top uses the toolbar's guarded refresh action.
// It works without an elastic animation and in a mailbox too short to scroll.
Item {
    id: test
    readonly property bool busy: driver.busy
    property int refreshes: 0
    property int before: 0
    readonly property var scroller: find(pane.listView, item => item instanceof WheelScroller)
    readonly property var button: find(pane, item => item.objectName === "refreshMailButton")
    ListModel { id: threads }
    ListPane {
        id: pane
        anchors.fill: parent
        model: threads
        pullToRefresh: true
        refreshAvailable: true
        onRefreshClicked: test.refreshes++
    }
    TestCase { id: input; when: false }
    function find(item, match) {
        if (!item) return null
        if (match(item)) return item
        for (const child of item.children) {
            const found = find(child, match)
            if (found) return found
        }
        return null
    }
    function check(ok, why) { if (!ok) throw new Error(why) }
    function wheel(y, phase = Qt.ScrollUpdate, x = 0, fingers = true, modifiers = Qt.NoModifier) {
        scroller.handle({angleDelta:Qt.point(x * 8, y * 8), pixelDelta:fingers ? Qt.point(x, y) : Qt.point(0, 0),
            phase, modifiers, accepted:true, x:20, y:20}, fingers)
    }
    function begin() {
        pane.listView.contentY = scroller.minY()
        wheel(0, Qt.ScrollBegin)
    }
    function end() { wheel(0, Qt.ScrollEnd) }
    StepDriver {
        id: driver
        steps: [
            { what: "a short mailbox with reduced motion", until: () => !!scroller && !!button && pane.listView.height > 0,
              then: () => {
                  Theme.motionScale = 0
                  scroller.elastic = false
                  // Exercise the GTK distance path here; native distance is covered below.
                  scroller.nativeTouchpad = false
                  check(pane.listView.contentHeight < pane.listView.height, "the mailbox fits without scrolling")
                  test.begin()
                  test.wheel(35); test.wheel(44)
                  check(test.refreshes === 0 && scroller.startPull === 79, "short pulls do not refresh")
                  test.wheel(2)
                  check(test.refreshes === 1, "a deliberate pull refreshes immediately")
                  test.wheel(200)
                  test.wheel(-5); test.wheel(100)
                  check(test.refreshes === 1, "a long pull or reversal does not request twice")
                  scroller.halt()
                  test.wheel(100)
                  check(test.refreshes === 1, "a model/motion halt does not rearm the same fingers")
                  test.end()
              } },
            { what: "busy is consumed for the whole gesture", then: () => {
                  pane.refreshing = true
                  test.begin(); test.wheel(100)
                  check(test.refreshes === 1, "busy refresh is not repeated")
                  pane.refreshing = false
                  test.wheel(100)
                  check(test.refreshes === 1, "finishing while still pulling does not restart")
                  test.end(); test.begin(); test.wheel(81); test.end()
                  check(test.refreshes === 2, "the next gesture can refresh")
              } },
            { what: "momentum, mouse, lateral and modified input do not refresh", then: () => {
                  test.begin(); test.wheel(200, Qt.ScrollMomentum); test.end()
                  test.begin(); test.wheel(120, Qt.NoScrollPhase, 0, false); test.end()
                  test.begin(); test.wheel(20, Qt.ScrollUpdate, 200)
                  test.wheel(60)
                  check(scroller.startPull === 60, "lateral distance does not carry into a vertical pull")
                  test.end()
                  test.begin(); test.wheel(40); test.wheel(120, Qt.ScrollUpdate, 0, true, Qt.ControlModifier)
                  test.wheel(45)
                  check(scroller.startPull === 45 && test.refreshes === 2, "Ctrl cancels accumulated distance")
                  test.end()
                  for (const modifier of [Qt.ShiftModifier, Qt.AltModifier, Qt.MetaModifier]) {
                      test.begin(); test.wheel(60); test.wheel(120, Qt.ScrollUpdate, 0, true, modifier)
                      check(scroller.startPull === 0, "modified input cancels accumulated distance")
                      test.wheel(50); test.end()
                  }
                  check(test.refreshes === 2, "modified input never requests refresh")
              } },
            { what: "a phase-less stream expires", then: () => {
                  test.begin(); test.wheel(50, Qt.NoScrollPhase)
                  check(scroller.startPull === 50, "phase-less direct input accumulates")
              } },
            { what: "the pause ends the phase-less pull", until: () => scroller.startPull === 0,
              then: () => {
                  test.wheel(40, Qt.NoScrollPhase)
                  check(test.refreshes === 2, "a later stream starts from zero")
                  test.wheel(45, Qt.NoScrollPhase); test.end()
                  check(test.refreshes === 3, "the new phase-less pull can refresh")
                  for (let i = 0; i < 100; i++) threads.append({threadId:i, from:"Sender " + i,
                      subject:"Subject " + i, snippet:"Preview", time:"1 hr ago", unread:false})
              } },
            { what: "ordinary travel does not count until past the top", until: () => pane.listView.contentHeight > pane.listView.height,
              then: () => {
                  test.begin()
                  pane.listView.contentY = scroller.minY() + 200
                  test.wheel(40)
                  check(scroller.startPull === 0, "in-bounds movement does not count")
                  test.wheel(50)
                  check(Math.abs(scroller.startPull - 10) < 0.1, "only travel beyond the edge counts")
                  test.wheel(69)
                  check(test.refreshes === 3, "reaching the edge is not a request")
                  test.wheel(2); test.end()
                  check(test.refreshes === 4, "a deliberate pull after reaching the edge refreshes")
              } },
            { what: "pressing and disabling cancel a pull", then: () => {
                  test.begin(); test.wheel(60)
                  input.mousePress(pane.listView, 20, 20)
                  input.mouseRelease(pane.listView, 20, 20)
                  check(scroller.startPull === 0, "a press cancels distance")
                  test.wheel(30); test.end()
                  check(test.refreshes === 4, "the next partial pull has no old distance")
                  test.begin(); test.wheel(60); pane.enabled = false
                  check(scroller.startPull === 0, "disabled panes cancel the gesture")
                  test.wheel(100); test.end()
                  pane.enabled = true
                  pane.pullToRefresh = false
                  test.begin(); test.wheel(100); test.end()
                  check(test.refreshes === 4, "disabled or opted-out panes do not refresh")
                  pane.pullToRefresh = true
              } },
            { what: "native distance and full-motion feedback share the button guard", then: () => {
                  scroller.nativeTouchpad = true
                  Theme.motionScale = 1
                  test.begin(); test.wheel(79)
                  check(test.refreshes === 4 && scroller.startPull === 79, "native distance is in finger pixels")
                  test.wheel(2)
                  check(test.refreshes === 5 && button.turning && !button.enabled, "the pull starts the toolbar's feedback")
                  test.end(); test.begin(); test.wheel(100); test.end()
                  check(test.refreshes === 5, "the current icon turn prevents a repeated request")
                  Theme.motionScale = 0
              } },
            { what: "a phase-less reversal is still the same gesture", then: () => {
                  test.begin(); test.wheel(81, Qt.NoScrollPhase); test.wheel(-1, Qt.NoScrollPhase)
                  check(test.refreshes === 6, "one phase-less pull starts one request")
              } },
            { what: "continued finger movement keeps that gesture alive", until: () => driver.waited >= 100,
              then: () => test.wheel(-1, Qt.NoScrollPhase) },
            { what: "returning to the edge does not repeat the request", until: () => driver.waited >= 100,
              then: () => {
                  test.wheel(100, Qt.NoScrollPhase); test.end()
                  check(test.refreshes === 6, "continuous phase-less input never rearms mid-gesture")
              } },
            { what: "elastic reversal preserves the pause that ends a phase-less gesture", then: () => {
                  scroller.elastic = true
                  Theme.motionScale = 1
                  test.begin(); test.wheel(81, Qt.NoScrollPhase)
                  check(test.refreshes === 7 && scroller.stretch > 0, "the pull refreshes with elastic feedback")
                  test.wheel(-100, Qt.NoScrollPhase)
                  check(scroller.stretch === 0 && pane.listView.contentY > scroller.minY(), "reversing crosses the stretch into the mailbox")
              } },
            { what: "a new pull after the pause can refresh again", until: () => driver.waited > 150 && !button.turning,
              then: () => {
                  // The reversal left the mailbox about 96 px down; the pull counts from its top.
                  test.wheel(200, Qt.NoScrollPhase)
                  check(test.refreshes === 8, "the pause rearms refresh without a scroll-end event")
                  test.end()
                  Theme.motionScale = 0
              } }
        ]
    }
}
