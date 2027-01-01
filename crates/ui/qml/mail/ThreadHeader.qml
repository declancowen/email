import QtQuick
import QtQuick.Layouts
import Hyperbox.Ui

// The subject of an open thread, its summary when available, its account and counts, and
// its labels on their own line.
// ThreadHeader { subject: "Flight change for Friday"; tone: 1; account: "Gmail"; folders: ["Travel"]; messageCount: 3 }
// `starred`: a filled star after the subject, on its first line. `noReply`: a "No reply yet"
// badge in warning shows when a "Remind me if no reply" reminder brought the thread back.
ColumnLayout {
    id: root

    property string subject
    property int tone: 1
    // The account's icon (path data), first letter, or avatar: its mark before its name.
    property string accountIconPath
    property string accountLetter
    property url accountAvatar
    property string account
    property string address
    property var folders: []
    property bool starred: false
    property bool noReply: false
    property int messageCount: 0
    property int attachmentCount: 0
    property string summary
    // The subject line: ReaderPane shows the subject in its toolbar once this has scrolled away.
    readonly property alias title: subjectLine

    spacing: Theme.space3
    Layout.bottomMargin: Theme.space2

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        // cowen's h1: text-2xl (24/32), weight 600.
        Label {
            id: subjectLine
            Layout.fillWidth: true
            Layout.maximumWidth: Math.ceil(implicitWidth)
            style: Theme.text.title
            font.pixelSize: Theme.px(24)
            lineHeight: Theme.px(32)
            wrapMode: Text.Wrap
            text: root.subject
            Accessible.role: Accessible.Heading
        }
        Icon {
            objectName: "headerStar"
            visible: root.starred
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: (subjectLine.lineHeight - size) / 2
            name: "star-fill"
            size: 16
        }
        Item { Layout.fillWidth: true }
    }
    Label {
        visible: text !== ""
        Layout.fillWidth: true
        style: Theme.text.body
        color: Theme.fgMuted
        wrapMode: Text.Wrap
        text: root.summary.trim()
    }
    Flow {
        objectName: "threadAccountMetadata"
        visible: root.account !== "" || root.address !== "" || root.noReply
        Layout.fillWidth: true
        spacing: Theme.space2
        Meta {
            visible: root.account !== "" || root.address !== ""
            AccountName {
                anchors.verticalCenter: parent.verticalCenter
                style: Theme.text.body
                tone: root.tone
                iconPath: root.accountIconPath
                letter: root.accountLetter
                avatar: root.accountAvatar
                name: root.account
                address: root.address
            }
        }
        Meta {
            visible: root.noReply
            Badge {
                objectName: "noReplyBadge"
                anchors.verticalCenter: parent.verticalCenter
                tone: "warning"
                icon: "bell"
                text: qsTr("No reply yet")
            }
        }
    }

    // Labels and message counts share a line below the account details, wrapping when needed.
    Flow {
        objectName: "threadLabelMetadata"
        visible: root.folders.length > 0 || root.messageCount > 0 || root.attachmentCount > 0
        Layout.fillWidth: true
        spacing: Theme.space2
        Repeater {
            model: root.folders
            delegate: LabelPill {
                required property string modelData
                name: modelData
            }
        }
        Meta {
            objectName: "threadMessageCount"
            visible: root.messageCount > 0
            Label {
                anchors.verticalCenter: parent.verticalCenter
                style: Theme.text.body
                color: Theme.fgMuted
                text: root.messageCount === 1 ? qsTr("1 message") : qsTr("%1 messages").arg(root.messageCount)
            }
        }
        Meta {
            objectName: "threadAttachmentCount"
            visible: root.attachmentCount > 0
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "paperclip"
                    size: 15
                    color: Theme.fgMuted
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    style: Theme.text.body
                    color: Theme.fgMuted
                    text: root.attachmentCount === 1 ? qsTr("1 attachment") : qsTr("%1 attachments").arg(root.attachmentCount)
                }
            }
        }
    }

    // One cell of the meta line: 24 px tall, its content on the middle line.
    component Meta: Item {
        default property alias content: box.data
        implicitWidth: box.childrenRect.width
        implicitHeight: 24
        Item { id: box; anchors.fill: parent }
    }

    // cowen's compact chip: 20 px, 12 px icon, semibold 12 px name, tinted with the label's color.
    // At most 160 px wide (max-w-[160px]); a longer name is cut.
    component LabelPill: Item {
        id: pill
        objectName: "threadLabelPill"
        property string name
        readonly property var labelTheme: Format.labelTheme(name)
        readonly property bool dark: Theme.island.hslLightness < 0.5
        // cowen's .label-tone: a darker shade on a light tint; in dark, a light ink on a deep tint.
        readonly property color ink: dark ? Qt.tint(Theme.fg, Qt.alpha(labelTheme.color, 0.14)) : Qt.darker(labelTheme.color, 1.47)
        implicitWidth: chipRow.implicitWidth + 12
        implicitHeight: 24
        Accessible.role: Accessible.StaticText
        Accessible.name: name
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 20
            radius: Theme.radiusXs
            color: Qt.tint(Theme.island, Qt.alpha(pill.labelTheme.color, pill.dark ? 0.58 : 0.16))
            Row {
                id: chipRow
                anchors.left: parent.left
                anchors.leftMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: pill.labelTheme.icon
                    size: 12
                    color: pill.ink
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 160 - 12 - 12 - 4)
                    style: Theme.text.labelSm
                    font.weight: 600
                    color: pill.ink
                    elide: Text.ElideRight
                    text: pill.name
                }
            }
        }
    }
}
