import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Hyperbox.Ui

// The toolbar above an open thread (cowen): Back (`back`), the previous and next thread, then Star
// · Move · Archive · Delete and More at the far end.
// `place` names where the thread is: outside the Inbox, Archive reads "Move to Inbox" (E still
// sends `archiveClicked()`, which the screen runs as a move to the Inbox); in Trash, Delete reads
// "Delete forever" (the screen asks first).
T.ToolBar {
    id: root

    property bool back: false
    readonly property alias moreButton: moreButton
    property bool deleteAvailable: true
    // Other buttons in place of the thread's (the Outbox: Edit draft, Delete draft), with no More.
    property Component actions: null
    readonly property bool threadActions: actions === null
    readonly property bool cramped: availableWidth < 304
    property bool starred: false
    // inbox | folder | trash
    property string place: "inbox"
    // The thread's subject, shown after the actions while `subjectShown` (the thread header has
    // scrolled under the toolbar; artboard ReadHtmlScrolled). It keeps its words while it fades out.
    property string subject
    property bool subjectShown: false
    readonly property bool outside: place === "folder" || place === "trash"
    signal backClicked()
    signal previousClicked()
    signal nextClicked()
    signal archiveClicked()
    signal moveClicked()
    signal starClicked()
    signal deleteClicked()
    signal moreClicked()

    implicitWidth: Math.round(Math.max(implicitBackgroundWidth + leftInset + rightInset, implicitContentWidth + leftPadding + rightPadding))
    implicitHeight: 54
    leftPadding: Theme.space4
    rightPadding: Math.max(Theme.space4, WindowFrame.buttonsRoom + 8)
    topPadding: 14
    bottomPadding: Theme.space2
    Accessible.name: qsTr("Thread actions")

    contentItem: RowLayout {
        spacing: 4
        // The cowen reader header: Back, the previous and next thread, the subject once the
        // header has scrolled under it, then Star, Move, Archive, Delete and More.
        IconButton {
            id: backButton
            visible: root.back
            size: "md"
            iconSize: 18
            icon.name: "chevron-left"
            text: qsTr("Back to list")
            kbd: "Esc"
            onClicked: root.backClicked()
        }
        IconButton {
            visible: root.threadActions && !root.cramped
            size: "md"
            iconSize: 18
            icon.name: "arrow-up"
            text: qsTr("Previous thread")
            kbd: Keymap.hint("workspace.previous")
            onClicked: root.previousClicked()
        }
        IconButton {
            visible: root.threadActions && !root.cramped
            size: "md"
            iconSize: 18
            icon.name: "arrow-down"
            text: qsTr("Next thread")
            kbd: Keymap.hint("workspace.next")
            onClicked: root.nextClicked()
        }
        Loader {
            active: !root.threadActions
            visible: active
            sourceComponent: root.actions
        }
        // .hb-readerbar__subject: one line of 13/600. At rest it is the space that keeps the
        // actions at the far end.
        Label {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            style: Theme.text.label
            font.weight: 600
            elide: Text.ElideRight
            text: root.subject
            opacity: root.subjectShown && root.subject !== "" ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.fade(Theme.duration.fast)
                    easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing.standard
                }
            }
            Accessible.ignored: !root.subjectShown
        }
        IconButton {
            id: starButton
            visible: root.threadActions && !root.cramped
            size: "md"
            iconSize: 18
            icon.name: root.starred ? "star-fill" : "star"
            text: root.starred ? qsTr("Unstar") : qsTr("Star")
            kbd: Keymap.hint("mail.star")
            active: root.starred
            onClicked: root.starClicked()
        }
        IconButton {
            visible: root.threadActions && !root.cramped
            size: "md"
            iconSize: 18
            icon.name: "move"
            text: qsTr("Move to folder")
            kbd: Keymap.hint("mail.move")
            onClicked: root.moveClicked()
        }
        IconButton {
            visible: root.threadActions
            size: "md"
            iconSize: 18
            icon.name: root.outside ? "inbox" : "archive"
            text: root.outside ? qsTr("Move to Inbox") : qsTr("Archive")
            kbd: Keymap.hint("mail.archive")
            onClicked: root.archiveClicked()
        }
        IconButton {
            id: deleteButton
            size: "md"
            iconSize: 18
            visible: root.threadActions && root.deleteAvailable
            icon.name: "trash"
            text: root.place === "trash" ? qsTr("Delete forever") : qsTr("Delete")
            kbd: Keymap.hint("mail.delete")
            onClicked: root.deleteClicked()
        }
        IconButton {
            size: "md"
            iconSize: 18
            id: moreButton
            visible: root.threadActions
            icon.name: "more"
            text: qsTr("More actions")
            onClicked: root.moreClicked()
        }
    }
}
