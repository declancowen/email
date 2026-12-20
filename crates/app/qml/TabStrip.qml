import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Hyperbox.Ui

// Workspace tabs above the floating card. Mail tabs each keep their own mailbox,
// search and open thread. Calendar and Settings can open their own destinations too.
Item {
    id: root

    property string kind: "mail"
    property string title
    property string icon: "inbox"
    property var location: null
    readonly property alias count: tabs.count
    property int current: 0
    readonly property int minimumTabWidth: 96
    readonly property real widthBesideNewTab: Math.max(0, width - addTab.implicitWidth - strip.spacing)
    readonly property bool tabsOverflow: count * minimumTabWidth + Math.max(0, count - 1) * tabRow.spacing
        > widthBesideNewTab
    readonly property real availableTabWidth: Math.max(0, widthBesideNewTab
        - (tabsOverflow ? overflowArrows.implicitWidth + strip.spacing : 0))

    signal placeRequested(string kind, var location)

    implicitHeight: 28

    // `used` orders the tabs by their last visit: an app opened from the sidebar goes to its last tab.
    ListModel { id: tabs }
    property int stamp: 0
    function place() { return location ? JSON.stringify(location) : "" }
    function use(index) {
        current = index
        tabs.setProperty(index, "used", ++stamp)
    }
    function track() {
        if (current < 0 || current >= tabs.count || tabs.get(current).kind !== kind) return
        tabs.setProperty(current, "title", title)
        tabs.setProperty(current, "glyph", icon)
        tabs.setProperty(current, "mailbox", place())
    }
    // The app changed without a tab (the sidebar, a shortcut, Back to mail), or refused a tab's
    // change: the strip goes to the app's last tab, or opens one for it.
    function follow() {
        if (tabs.count === 0) return
        if (tabs.get(current).kind !== kind) {
            let best = -1
            for (let i = 0; i < tabs.count; i++)
                if (tabs.get(i).kind === kind && (best < 0 || tabs.get(i).used > tabs.get(best).used)) best = i
            if (best < 0) {
                tabs.append({ kind, title, glyph: icon, mailbox: place(), used: 0 })
                best = tabs.count - 1
            }
            use(best)
        }
        track()
    }
    onKindChanged: Qt.callLater(follow)
    onTitleChanged: Qt.callLater(track)
    onIconChanged: Qt.callLater(track)
    onLocationChanged: Qt.callLater(track)
    Component.onCompleted: {
        tabs.append({ kind, title, glyph: icon, mailbox: place(), used: 0 })
        use(0)
    }

    function show(index) {
        if (index === current) return
        use(index)
        const tab = tabs.get(index)
        placeRequested(tab.kind, tab.mailbox ? JSON.parse(tab.mailbox) : null)
        Qt.callLater(follow)
    }
    function openInBackground(kind, target, title, icon) {
        tabs.append({ kind, title, glyph: icon, mailbox: target ? JSON.stringify(target) : "", used: 0 })
    }
    function newTab() {
        tabs.append({ kind: "mail", title: qsTr("Inbox"), glyph: "inbox", used: 0,
                      mailbox: JSON.stringify({ account: -1, key: "inbox", folder: "", thread: -1, page: 1, text: "", chips: [] }) })
        show(tabs.count - 1)
    }
    function close(index) {
        if (tabs.count < 2) return
        if (index !== current) {
            tabs.remove(index)
            if (index < current) current--
            return
        }
        tabs.remove(index)
        current = -1
        show(Math.min(index, tabs.count - 1))
    }

    function revealCurrent() {
        tabRow.forceLayout()
        const activeTab = tabItems.itemAt(current)
        if (!activeTab) return
        const end = activeTab.x + activeTab.width - tabViewport.width
        tabViewport.scrollTo(Math.min(activeTab.x, Math.max(end, tabViewport.contentX)))
    }
    onCurrentChanged: Qt.callLater(revealCurrent)

    Row {
        id: strip
        anchors.fill: parent
        spacing: 4
        Accessible.role: Accessible.PageTabList
        Accessible.name: qsTr("Open tabs")

        Flickable {
            id: tabViewport
            objectName: "tabViewport"
            width: Math.min(tabRow.width, root.availableTabWidth)
            height: parent.height
            contentWidth: tabRow.width
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.HorizontalFlick
            readonly property real endX: Math.max(0, contentWidth - width)

            function scrollTo(position) {
                const next = Math.max(0, Math.min(position, endX))
                if (next === contentX) return
                cancelFlick()
                contentX = next
            }
            function scrollBy(direction) {
                scrollTo(contentX + direction * Math.max(1, Math.round(width * 0.8)))
            }
            onEndXChanged: if (contentX > endX) scrollTo(endX)
            onWidthChanged: Qt.callLater(root.revealCurrent)

            Row {
                id: tabRow
                spacing: 4
                height: tabViewport.height

                Repeater {
                    id: tabItems
                    model: tabs
                    delegate: T.AbstractButton {
                        id: tab
                        required property int index
                        required property string title
                        required property string glyph
                        readonly property bool shown: index === root.current
                        width: Math.max(root.minimumTabWidth, Math.min(208, Math.floor(
                            (root.availableTabWidth - (root.count - 1) * tabRow.spacing) / root.count)))
                        height: tabRow.height
                        hoverEnabled: true
                        focusPolicy: Qt.TabFocus
                        Accessible.role: Accessible.PageTab
                        Accessible.name: title
                        Accessible.selected: shown
                        onClicked: root.show(index)
                        TapHandler {
                            acceptedButtons: Qt.MiddleButton
                            onTapped: root.close(tab.index)
                        }
                        background: Rectangle {
                            radius: Theme.radiusMd
                            color: tab.shown ? Theme.navSelected : tab.hovered ? Theme.navHover : "transparent"
                            border.width: tab.visualFocus ? 1 : 0
                            border.color: Theme.accentSolid
                        }
                        contentItem: RowLayout {
                            spacing: 8
                            Icon {
                                Layout.leftMargin: 10
                                name: tab.glyph
                                size: 14
                                color: tab.shown || tab.hovered ? Theme.fg : Theme.fgMuted
                            }
                            Label {
                                Layout.fillWidth: true
                                style: tab.shown ? Theme.text.label : Theme.text.row
                                color: tab.shown || tab.hovered ? Theme.fg : Theme.fgMuted
                                text: tab.title
                                elide: Text.ElideRight
                            }
                            IconButton {
                                visible: tabs.count > 1
                                enabled: tab.shown || tab.hovered || tab.visualFocus || activeFocus
                                opacity: enabled ? 1 : 0
                                Layout.rightMargin: 4
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20
                                size: "sm"
                                onNav: true
                                icon.name: "x"
                                text: qsTr("Close %1").arg(tab.title)
                                onClicked: root.close(tab.index)
                            }
                        }
                    }
                }
            }
        }
        IconButton {
            id: addTab
            objectName: "newTab"
            anchors.verticalCenter: parent.verticalCenter
            size: "sm"
            onNav: true
            icon.name: "plus"
            text: qsTr("New tab")
            onClicked: root.newTab()
        }
        Row {
            id: overflowArrows
            anchors.verticalCenter: parent.verticalCenter
            visible: root.tabsOverflow
            spacing: strip.spacing

            IconButton {
                objectName: "scrollTabsLeft"
                size: "sm"
                onNav: true
                icon.name: "chevron-left"
                text: qsTr("Scroll to earlier tabs")
                enabled: tabViewport.contentX > 0
                onClicked: tabViewport.scrollBy(-1)
            }
            IconButton {
                objectName: "scrollTabsRight"
                size: "sm"
                onNav: true
                icon.name: "chevron-right"
                text: qsTr("Scroll to later tabs")
                enabled: tabViewport.contentX < tabViewport.endX
                onClicked: tabViewport.scrollBy(1)
            }
        }
    }
}
