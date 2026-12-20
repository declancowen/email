import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Hyperbox.Ui

// Both mail and loading rows place their content in these same cells.
T.ItemDelegate {
    id: row
    property string density: "compact"
    property bool previews: true
    readonly property bool comfortable: density === "comfortable"
    readonly property int rowHeight: comfortable ? Theme.rowComfortable : Theme.rowCompact
    property alias leadItems: leadCell.data
    property Component avatarComponent
    property alias senderItems: senderCell.data
    property alias subjectItems: line.data
    property alias previewItems: previewCell.data
    property alias metaItems: metaCell.data
    readonly property alias subjectCellWidth: line.width

    // Compact columns use the list width so each row starts its preview at the same position.
    // .hb-thread--comfortable: 14px 32px minmax(0, 1fr) auto; column-gap 10px.
    readonly property int leadWidth: 14
    readonly property int senderWidth: Math.max(112, Math.min(160, Math.round(width * 0.16)))
    readonly property int subjectWidth: Math.max(152, Math.min(320, Math.round(width * 0.27)))
    readonly property bool separatePreview: previews && width >= 640
    readonly property int avatarSize: comfortable ? 32 : 20
    readonly property int timeWidth: 38

    implicitWidth: Math.round(Math.max(implicitBackgroundWidth + leftInset + rightInset, implicitContentWidth + leftPadding + rightPadding))
    implicitHeight: Math.round(Math.max(rowHeight, implicitContentHeight + topPadding + bottomPadding))
    // .hb-thread: margin 0 12px, padding 0 8px 0 10px (owner, 2026-11-12: the checkbox needs room).
    leftInset: 12
    rightInset: 12
    leftPadding: leftInset + 10
    rightPadding: rightInset + 8
    topPadding: 0
    bottomPadding: 0
    spacing: comfortable ? 10 : 12
    contentItem: RowLayout {
        spacing: row.spacing

        // Lead: the unread dot, or the checkbox in multi-select.
        Item {
            id: leadCell
            Layout.preferredWidth: row.leadWidth
            Layout.minimumWidth: row.leadWidth
            Layout.maximumWidth: row.leadWidth
            Layout.fillHeight: true
        }

        // The avatar and its skeleton: Comfortable only (the cowen compact row has none).
        Loader {
            active: row.comfortable
            visible: active
            Layout.preferredWidth: row.avatarSize
            Layout.minimumWidth: row.avatarSize
            Layout.maximumWidth: row.avatarSize
            sourceComponent: row.avatarComponent
        }

        // Compact rows use columns. Comfortable rows stack the sender over the subject line.
        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.minimumWidth: 0
            columns: row.comfortable ? (row.separatePreview ? 2 : 1) : row.separatePreview ? 3 : 2
            columnSpacing: row.spacing
            rowSpacing: 2

            // The name (cut with an ellipsis) and the message count, 6 px apart.
            RowLayout {
                id: senderCell
                Layout.columnSpan: row.comfortable && row.separatePreview ? 2 : 1
                Layout.fillWidth: row.comfortable
                Layout.preferredWidth: row.comfortable ? -1 : row.senderWidth
                Layout.minimumWidth: row.comfortable ? 0 : row.senderWidth
                Layout.maximumWidth: row.comfortable ? Number.POSITIVE_INFINITY : row.senderWidth
                Layout.fillHeight: false
                // 6 px between name and count as a margin, so the trailing filler adds no spacing.
                spacing: 0
            }

            // Status, subject and count share this column. It fills the remaining space in a
            // narrow list, where there is no preview column.
            RowLayout {
                id: line

                Layout.fillWidth: !row.separatePreview
                Layout.fillHeight: false
                Layout.minimumWidth: row.separatePreview ? row.subjectWidth : 0
                Layout.preferredWidth: row.separatePreview ? row.subjectWidth : -1
                Layout.maximumWidth: row.separatePreview ? row.subjectWidth : Number.POSITIVE_INFINITY
                spacing: 0
            }

            RowLayout {
                id: previewCell
                visible: row.separatePreview
                Layout.fillWidth: true
                Layout.minimumWidth: 0
            }
        }

        // Meta: attachment, account dot (compact only) and time, 8 px apart. Comfortable: at the
        // top, 11 px down (.hb-thread--comfortable .hb-thread__meta).
        RowLayout {
            id: metaCell
            Layout.fillWidth: false
            Layout.fillHeight: false
            Layout.minimumWidth: implicitWidth // an `auto` grid column never shrinks
            Layout.alignment: row.comfortable ? Qt.AlignTop : Qt.AlignVCenter
            Layout.topMargin: row.comfortable ? 11 : 0
            spacing: 8
        }
    }
}
