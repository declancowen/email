import QtQuick
import QtTest
import Hyperbox.Ui
import "support"

// Compact messages never show avatars: collapsed rows have preview columns, and open headers
// align sender/recipients with the body. Comfortable keeps its avatar and its original geometry.
Item {
    id: test
    width: 780
    height: 680
    readonly property bool busy: driver.busy
    property int bodiesCreated: 0
    property int contextRequests: 0
    property bool keyboardContext: false
    property int detailRequests: 0
    readonly property string preview: "The revised schedule is attached. Please check the arrival times before we confirm the final reservation for the entire group."

    TestEvent { id: events }
    Component.onCompleted: Theme.motionScale = 0

    MessageCard {
        id: card
        x: 20; y: 20
        width: 720
        height: implicitHeight
        density: "compact"
        from: "Fedanni"
        email: "to you"
        time: "22 Nov"
        snippet: test.preview
        collapsed: true
        onExpandClicked: collapsed = false
        onCollapseClicked: collapsed = true
        onDetailsClicked: test.detailRequests++
        onContextRequested: (anchor, x, y, keyboard) => {
            test.contextRequests++
            test.keyboardContext = keyboard
        }
        bodyComponent: Component {
            Item {
                implicitHeight: 100
                Component.onCompleted: test.bodiesCreated++
            }
        }
    }
    MessageCard {
        id: other
        x: card.x; y: card.y + card.height + 12
        width: card.width
        height: implicitHeight
        density: "compact"
        from: "A much longer sender name"
        time: "Yesterday"
        snippet: test.preview
        collapsed: true
    }
    MessageCard {
        id: comfortable
        x: card.x; y: other.y + other.height + 12
        width: card.width
        height: implicitHeight
        density: "comfortable"
        from: card.from
        email: card.email
        time: card.time
        snippet: card.snippet
        collapsed: true
        bodyComponent: Component { Item { implicitHeight: 100 } }
    }

    function check(ok, why) { if (!ok) throw new Error(why) }
    function find(item, predicate) {
        if (predicate(item)) return item
        for (const child of item.children) {
            const result = find(child, predicate)
            if (result) return result
        }
        return null
    }
    function named(item, name) { return find(item, child => child.objectName === name) }
    function shown(item, owner) {
        let opacity = 1
        for (let part = item; part && part !== owner; part = part.parent)
            opacity *= part.visible ? part.opacity : 0
        return opacity > 0
    }
    function text(owner, value) { return find(owner, item => item instanceof Label && item.text === value && shown(item, owner)) }
    function point(owner, item) { return item.mapToItem(owner, 0, 0) }
    function centerY(owner, item) { return point(owner, item).y + item.height / 2 }
    function disclosure(owner) { return named(owner, "messageDisclosure") }
    function timestamp(owner) { return find(owner, item => item instanceof MailTimestamp) }
    function checkCompact(owner) {
        const sender = named(owner, "compactMessageSender")
        const preview = named(owner, "compactMessagePreview")
        const stamp = timestamp(owner)
        check(owner.height === 48, "Compact is a 48 px collapsed row, got " + owner.height)
        check(!shown(named(owner, "messageAvatar"), owner), "Compact has no visible avatar")
        check(shown(sender, owner) && shown(preview, owner) && preview.width > 0, "Compact shows sender and preview")
        check(point(owner, sender).x === owner.inset, "the sender starts at the card's content inset")
        check(Math.abs(centerY(owner, sender) - centerY(owner, preview)) <= 1
              && Math.abs(centerY(owner, sender) - centerY(owner, stamp)) <= 1, "sender, preview and date share one row")
        check(point(owner, preview).x >= point(owner, sender).x + sender.width + 10,
              "the preview has its own column after the sender")
        check(point(owner, preview).x + preview.width <= point(owner, stamp).x, "the preview leaves the date its own trailing space")
        check(preview.truncated, "long previews elide within their column")
        check(disclosure(owner).Accessible.name === qsTr("Expand message from %1").arg(owner.from), "the disclosure still names the message")
    }
    function checkSameHeader() {
        const parts = owner => [named(owner, "messageAvatar"), text(owner, owner.from), timestamp(owner), disclosure(owner)]
        const actual = parts(card), reference = parts(comfortable)
        check(card.height === comfortable.height, "expanded density does not change message height")
        for (let index = 0; index < actual.length; index++) {
            check(actual[index] && reference[index] && shown(actual[index], card), "the expanded header keeps its parts")
            const a = point(card, actual[index]), b = point(comfortable, reference[index])
            check(Math.abs(a.x - b.x) <= 1 && Math.abs(a.y - b.y) <= 1, "the expanded header keeps its original positions")
        }
    }
    function checkCompactHeader() {
        check(!shown(named(card, "messageAvatar"), card), "an expanded Compact message has no avatar")
        const sender = text(card, card.from), recipients = text(card, card.email)
        check(sender && recipients, "Compact keeps the sender and recipient line")
        check(Math.abs(point(card, sender).x - card.inset) <= 1
              && Math.abs(point(card, recipients).x - card.inset) <= 1,
              "the sender and recipients align with the message body")
    }

    StepDriver {
        id: driver
        steps: [
            { what: "both collapsed densities are laid out", until: () => card.height > 0 && comfortable.height > 0,
              then: () => {
                  checkCompact(card)
                  checkCompact(other)
                  check(point(card, named(card, "compactMessagePreview")).x === point(other, named(other, "compactMessagePreview")).x,
                        "different sender names and dates keep the preview column aligned")
                  check(shown(named(comfortable, "messageAvatar"), comfortable), "Comfortable keeps its avatar")
                  const sender = text(comfortable, comfortable.from), preview = text(comfortable, comfortable.snippet)
                  check(point(comfortable, preview).y >= point(comfortable, sender).y + sender.height,
                        "Comfortable keeps the preview below the sender")
                  check(test.bodiesCreated === 0, "a compact collapsed row does not construct its body")
                  events.mouseClick(card, card.width / 2, card.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
                  comfortable.collapsed = false
              } },
            { what: "a click opens the avatar-free Compact header", until: () => !card.collapsed && card.openness === 1 && comfortable.openness === 1,
              then: () => {
                  checkCompactHeader()
                  check(!shown(named(card, "compactMessageSummary"), card), "the compact preview yields to the open header")
                  check(test.bodiesCreated === 1, "opening constructs the body once")
                  const dropdown = find(card, item => item.clicked !== undefined && item.Accessible.description === qsTr("Show details"))
                  check(dropdown && shown(dropdown, card), "the recipient dropdown remains available")
                  events.mouseClick(dropdown, dropdown.width / 2, dropdown.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
                  check(test.detailRequests === 1, "the recipient dropdown still requests message details")
                  card.keepBody = true
                  comfortable.collapsed = true
                  disclosure(card).forceActiveFocus(Qt.TabFocusReason)
                  events.keyClick(Qt.Key_Space, Qt.NoModifier, -1)
              } },
            { what: "keyboard collapse restores the compact row", until: () => card.collapsed && card.openness === 0,
              then: () => {
                  checkCompact(card)
                  check(disclosure(card).activeFocus, "keyboard focus stays on the same disclosure")
                  card.density = "comfortable"
              } },
            { what: "Comfortable restores its two-line header", until: () => card.height === comfortable.height && shown(named(card, "messageAvatar"), card),
              then: () => {
                  checkSameHeader()
                  check(!shown(named(card, "compactMessageSummary"), card), "Comfortable hides the single-row summary")
                  check(test.bodiesCreated === 1, "density changes keep the prepared body")
                  card.density = "compact"
                  card.width = 380
              } },
            { what: "compact columns also fit a narrow reader", until: () => card.height === 48 && card.width === 380,
              then: () => {
                  checkCompact(card)
                  checkCompact(other)
                  events.mouseClick(card, card.width / 2, card.height / 2, Qt.RightButton, Qt.NoModifier, -1)
              } },
            { what: "right click keeps its existing message context", until: () => test.contextRequests === 1,
              then: () => {
                  check(!test.keyboardContext && card.collapsed, "right click requests context without expanding the message")
                  disclosure(card).forceActiveFocus(Qt.TabFocusReason)
                  events.keyClick(Qt.Key_Menu, Qt.NoModifier, -1)
              } },
            { what: "keyboard context still targets the compact message", until: () => test.contextRequests === 2,
              then: () => {
                  check(test.keyboardContext && card.collapsed, "the keyboard context action keeps the collapsed message")
                  Theme.motionScale = 1
                  card.collapsed = false
              } },
            { what: "compact also expands with motion", until: () => card.openness === 1 && card.headerOpenness === 1 && card.height === card.finalHeight,
              then: () => {
                  checkCompactHeader()
                  check(!shown(named(card, "compactMessageSummary"), card), "the compact summary finishes its handover")
                  card.collapsed = true
              } },
            { what: "animated collapse returns to the same compact row", until: () => card.openness === 0 && card.headerOpenness === 0 && card.height === 48,
              then: () => checkCompact(card) }
        ]
    }
}
