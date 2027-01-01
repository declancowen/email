// env: HYPERBOX_DEMO_STATE=older
import QtQuick
import QtTest
import Hyperbox
import "../../../ui/tests/support"

// Hold a real refresh result for the first page, then check an older loaded thread. Releasing
// that stale result must revalidate the new check, retain its ID, and keep destination changes
// explicit. The store-backed Rust test independently checks arrivals and gap-free paging.
Item {
    id: test
    readonly property bool busy: driver.busy
    property real selected: -1
    property int loadedBefore: 0
    ThreadListModel { id: threads }
    SignalSpy { id: loaded; target: threads; signalName: "loaded" }
    function check(ok, why) { if (!ok) throw new Error(why) }
    function ids() { return JSON.parse(threads.selectionJson).ids }
    StepDriver {
        id: driver
        timeout: 12000
        steps: [
            { what: "the first folder page arrives", until: () => threads.threadId(49) >= 0 && !threads.folderLoading,
              then: () => threads.loadMore() },
            { what: "older local rows are loaded", until: () => {
                  if (threads.threadId(99) < 0) threads.loadMore()
                  return threads.threadId(99) >= 0
              }, then: () => {
                  test.selected = threads.threadId(99)
                  threads.hold = true
                  threads.setView(-1, "inbox", "")
              } },
            { what: "a first-page reload waits while the person checks an older row", until: () => driver.waited >= 350,
              then: () => {
                  check(threads.rowOf(test.selected) >= 0, "held rows remain available")
                  threads.toggleChecked(threads.rowOf(test.selected))
                  check(threads.checkedCount === 1 && ids()[0] === test.selected, "the older thread is checked")
                  test.loadedBefore = loaded.count
                  threads.hold = false
              } },
            { what: "the refreshed list retains that check", until: () => loaded.count > test.loadedBefore,
              then: () => {
                  check(threads.checkedCount === 1 && ids()[0] === test.selected, "the stale read cannot discard a newer check")
                  check(threads.rowOf(test.selected) >= 0, "the checked thread stays represented")
                  threads.hold = true
                  threads.setView(-1, "inbox", "")
              } },
            { what: "unchecking during a read cannot restore retained rows", until: () => driver.waited >= 350,
              then: () => {
                  threads.clearChecked()
                  test.loadedBefore = loaded.count
                  threads.hold = false
              } },
            { what: "the unchecked outlier leaves the first-page result", until: () => loaded.count > test.loadedBefore,
              then: () => {
                  check(threads.checkedCount === 0 && ids().length === 0, "cleared checks stay cleared")
                  check(threads.rowOf(test.selected) < 0, "an unchecked old outlier is not resurrected")
                  threads.toggleChecked(0)
                  const account = JSON.parse(MailService.accountsJson)[0].id
                  threads.setView(account, "inbox", "")
                  check(threads.checkedCount === 0, "changing account clears selection intentionally")
              } },
            { what: "an account result arrives", until: () => threads.threadId(0) >= 0 && !threads.folderLoading,
              then: () => {
                  threads.toggleChecked(0)
                  threads.setQuery("flight")
                  check(threads.checkedCount === 0, "changing query clears selection intentionally")
              } }
        ]
    }
}
