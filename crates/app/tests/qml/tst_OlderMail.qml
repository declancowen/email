// env: HYPERBOX_DEMO_STATE=older
import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// Run by crates/app/tests/qml.rs. Older mail at the list's end (old-mail.md O2–O6),
// with real input: wheel notches through Qt's platform path (WheelInput) scroll the Unified
// Inbox to its end; the older pages load with skeleton rows; the first server page of each
// account fails once ("Older Work mail did not load." · Try again) and the rows that came
// stay; a click on "Try again" loads it; exhaustion has no message or reserved line.
Item {
    id: test
    width: 1280
    height: 800
    readonly property bool busy: driver.busy

    AppShell { id: shell; anchors.fill: parent }
    TestEvent { id: events }

    readonly property var list: shell.listPane.listView
    function check(ok, what) { if (!ok) console.error("FAIL: " + what) }
    function find(item, match) {
        for (const c of item.children) {
            if (match(c)) return c
            const found = find(c, match)
            if (found) return found
        }
        return null
    }
    function named(name) { return find(list, c => c.objectName === name) }
    function lineText() { return named("listEndLine")?.Accessible.name ?? "" }
    // Mouse wheel notches over the list, as the platform sends them: towards the end.
    function scrollDown() {
        const p = list.mapToItem(null, list.width / 2, list.height / 2)
        for (let i = 0; i < 10; i++) WheelInput.send(p.x, p.y, 0, -120, Qt.NoScrollPhase, false)
    }
    function state() { return shell.listEnd.state ?? "" }

    property int rowsAtError: 0
    property bool sawSkeleton: false
    property bool sawError: false
    property int prefetchedCount: 0
    property real anchorThread: -1
    property real anchorOffset: 0
    property int cursor: -1

    // The skeleton rows show only while a page loads: look for them on each tick.
    Timer {
        interval: 50
        repeat: true
        running: test.busy
        onTriggered: if (test.named("listEndSkeleton")?.shown) test.sawSkeleton = true
    }

    // Each step waits until `until` holds, then runs `then`; a step that waits too long fails.
    StepDriver {
        id: driver
        interval: 50
        timeout: 20000
        steps: [
            { what: "the first rows settle", until: () => list.count > 20 && shell.localRead && !shell.threads.folderLoading,
              then: () => {
                  list.forceLayout()
                  // Isolate the explicit paging lead from ListView's own delegate-cache reads.
                  list.cacheBuffer = 0
                  test.prefetchedCount = list.count
                  shell.workspaceActive = false
                  // Beyond the old 100 px trigger, but inside the new one-screen lead.
                  list.contentY = list.originY + list.contentHeight - list.height * 1.75
              } },
            { what: "an inactive mailbox does not prefetch", until: () => driver.waited >= 150,
              then: () => {
                  check(list.count === test.prefetchedCount, "inactive rows stay unchanged")
                  check(!Object.values(JSON.parse(shell.threads.folderRequestsJson)).some(Boolean), "inactive mail starts no provider request")
                  for (let y = 1; y < list.height; y += 4) {
                      const index = list.indexAt(list.width / 2, list.contentY + y)
                      const row = list.itemAtIndex(index)
                      if (!row) continue
                      test.anchorThread = shell.threads.threadId(index)
                      test.anchorOffset = row.mapToItem(list, 0, 0).y
                      break
                  }
                  test.cursor = list.currentIndex
                  shell.workspaceActive = true
              } },
            { what: "older mail arrives before the swipe reaches the end", until: () => list.count > test.prefetchedCount,
              then: () => {
                  const remaining = list.contentHeight - (list.contentY - list.originY + list.height)
                  check(remaining > 100, "the next batch arrives with rows still ahead: " + remaining)
                  const anchor = list.itemAtIndex(shell.threads.rowOf(test.anchorThread))
                  check(anchor && Math.abs(anchor.mapToItem(list, 0, 0).y - test.anchorOffset) < 1, "loading ahead preserves the visible row's position")
                  check(list.currentIndex === test.cursor, "loading ahead does not move the selection")
                  scrollDown()
              } },
            { what: "an older server page fails", until: () => { if (test.state() !== "error") scrollDown(); return test.state() === "error" && lineText() !== "" },
              then: () => {
                  test.sawError = true
                  test.rowsAtError = list.count
                  check(test.sawSkeleton, "skeleton rows showed while older mail loaded")
                  check(/^Older .+ mail did not load\.$/.test(lineText()), "the line names the account: " + lineText())
                  check(list.count > 50, "the rows that came stay: " + list.count)
                  const link = test.named("listEndAction")
                  check(link && link.visible && link.text === "Try again", "the line offers Try again")
                  list.positionViewAtEnd()
              } },
            { what: "Try again on screen", until: () => { const l = named("listEndAction"); return l && l.visible && l.width > 0 },
              then: () => {
                  const link = named("listEndAction")
                  events.mouseClick(link, link.width / 2, link.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
              } },
            { what: "the end of the mail", until: () => {
                  if (test.state() === "error") {
                      const link = named("listEndAction")
                      if (link?.visible) {
                          list.positionViewAtEnd()
                          events.mouseClick(link, link.width / 2, link.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
                      }
                  } else if (test.state() !== "end") scrollDown()
                  const line = named("listEndLine")
                  return test.state() === "end" && line && !line.visible
              },
              then: () => {
                  check(lineText() === "", "exhausted mail has no announcement")
                  check(named("listEndLine").parent.implicitHeight === 0, "exhausted mail reserves no footer space")
                  check(list.count > test.rowsAtError, "Try again loaded older rows: " + test.rowsAtError + " → " + list.count)
              } },
        ]
    }
}
