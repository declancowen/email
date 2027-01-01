import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

Item {
    id: test
    readonly property bool busy: driver.busy
    property var opened: []
    readonly property string mid: "draft-example@example.invalid"
    function check(ok, why) { if (!ok) console.error("FAIL: " + why) }
    function server(id, account, remote, updated) {
        return {id, account, messageId: mid, remote, updated, subject: "Reply " + id, to:["Lina"], snippet:""}
    }
    TestEvent { id: events }
    ThreadListModel { id: threads }
    DraftListModel {
        id: drafts
        active: true
        local: [{id: "example", account: 1, thread: 9, kind:"reply", updated: 11, to: [], subject:"", snippet:"local"}]
        owned: [{account:1, messageId: test.mid, location:"copy-1"}, {account:2, messageId: null, location:"imported"}]
        server: [test.server(5,1,"copy-1",15), test.server(6,1,"other-copy",14), test.server(7,2,"copy-1",10), test.server(8,2,"imported",20)]
    }
    ListPane {
        id: list
        width: 380
        height: 240
        plainRows: true
        model: drafts
        onRowActivated: i => test.opened = test.opened.concat([drafts.get(i).entryKey])
    }
    StepDriver {
        id: driver
        interval: 50
        steps: [
            { what: "the first draft row shows", until: () => list.listView.itemAtIndex(0) !== null,
              then: () => {
                  const row = list.listView.itemAtIndex(0)
                  check(drafts.count === 3, "hide only the proven server mirror")
                  check(!row.checkAvailable && !row.checkVisible, "draft rows keep their sender column without an inactive selection box")
                  check(drafts.get(0).serverMessage === 6 && drafts.get(2).accountId === 2,
                        "keep the foreign revision and the matching id from the other account")
                  check(drafts.replyThreads[9] === true && row.status === "draft", "draft status on the list and reply thread")
                  check(drafts.get(1).from === "No recipients" && drafts.get(1).subject === "No subject", "empty fields")
                  check(test.opened.length === 0, "an initial selection did not open a draft")
                  events.mouseClick(row, row.width / 2, row.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
                  list.currentIndex = 1
                  list.listView.forceActiveFocus()
                  events.keyClick(Qt.Key_Return, Qt.NoModifier, -1)
                  check(test.opened.join() === "server/1/6,local/1/example", "click and Enter open the intended drafts")
                  drafts.scope = 2
                  check(drafts.count === 1 && drafts.get(0).serverMessage === 7, "scope of the Drafts mailbox")
                  check(test.opened.length === 2, "reloading did not open the selected item")
                  drafts.owned = []
                  check(drafts.count === 2 && drafts.get(0).serverMessage === 8, "discarding the local edit reveals the foreign original")
                  drafts.scope = 1
                  drafts.server = [test.server(6,1,"other-copy",14)]
                  drafts.hasOlderServerDrafts = true
                  check(drafts.count === 1, "wait for the rest of the server page before displaying older local drafts")
                  drafts.hasOlderServerDrafts = false
                  check(drafts.count === 2 && drafts.get(1).draftId === "example", "the local draft follows its newer server draft")
                  Format.now = Date.UTC(2026, 10, 12, 12)
                  const starts = Format.mailDayStarts
                  drafts.scope = -1
                  drafts.local = [{id: "today", account: 1, thread: -1, kind: "new", updated: starts[0] + 1,
                                   to: [], subject: "Today's draft", snippet: ""}]
                  drafts.server = [test.server(6, 1, "yesterday", starts[1] + 1), test.server(7, 2, "earlier", starts[3] - 1)]
                  check(drafts.entries.map(row => row.group).join() === "today,yesterday,earlier", "local and server drafts use the mail date boundaries")
                  check(drafts.groups.map(group => group.key + ":" + group.count).join() === "today:1,yesterday:1,earlier:1", "draft group counts follow the merged rows")
              } },
            { what: "switch to regular mail", then: () => {
                list.plainRows = false
                list.model = threads
            } },
            { what: "pool regular mail rows", until: () => threads.threadCount >= 16 && list.listView.itemAtIndex(0) !== null,
              then: () => list.listView.positionViewAtEnd() },
            { what: "the last mail row shows", until: () => list.listView.itemAtIndex(threads.threadCount - 1) !== null,
              then: () => {
                  list.plainRows = true
                  list.model = drafts
                  list.listView.positionViewAtBeginning()
              } },
            { what: "draft previews replace pooled mail roles", until: () => list.listView.itemAtIndex(0) !== null,
              then: () => {
                  const row = list.listView.itemAtIndex(0)
                  check(row.subject === drafts.get(0).subject && row.from === drafts.get(0).from,
                        "switching to Drafts replaces the pooled mailbox text")
                  list.plainRows = false
                  list.model = threads
                  list.listView.positionViewAtBeginning()
              } },
            { what: "regular mail replaces draft roles", until: () => list.listView.itemAtIndex(0) !== null,
              then: () => {
                  const row = list.listView.itemAtIndex(0)
                  check(row.from === "Lina Haddad" && row.subject === "Flight change for Friday",
                        "switching back from Drafts restores the mailbox text")
              } },
        ]
    }
}
