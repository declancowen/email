import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Hyperbox.Ui

// One result of the CommandPalette: an action, a folder (the account's dot), a person (their
// avatar) or a thread. The part of the label that matches `query` is marked. `current` (the folder a
// thread is in, in the Move picker) shows a check; such an item is disabled. The palette makes these
// from its groups; the keyboard focus stays in the palette's input.
T.ItemDelegate {
    id: control

    property string hint
    // An icon name, shown when the item has no account and is not a person.
    property string iconName: "command"
    // An account tone 1 … 4: a folder of that account.
    property int account: 0
    property bool person: false
    property string kbd
    property bool current: false
    property string query
    // The palette's active item: the raised selected fill.
    property bool active: false
    // Draws a state without input, for the gallery: hover | pressed.
    property string forceState: ""

    readonly property bool showHover: enabled && (hovered || forceState === "hover")
    readonly property bool showPressed: enabled && (down || forceState === "pressed")

    // The label split around the matches of `query`, ignoring case: [{ text, match }].
    function parts(label, query) {
        if (query === "")
            return [{ text: label, match: false }]
        const escaped = query.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
        return label.split(new RegExp("(" + escaped + ")", "i")).map((text, i) => ({ text: text, match: i % 2 === 1 }))
            .filter(part => part.text !== "")
    }

    implicitWidth: Math.round(Math.max(implicitBackgroundWidth + leftInset + rightInset, implicitContentWidth + leftPadding + rightPadding))
    implicitHeight: Math.round(Math.max(implicitBackgroundHeight + topInset + bottomInset, implicitContentHeight + topPadding + bottomPadding))
    leftPadding: 12
    rightPadding: 12
    topPadding: 6
    bottomPadding: 6
    // Give adjacent active and hovered fills 4 px between them. The hit targets still meet.
    topInset: 2
    bottomInset: 2
    spacing: 12
    hoverEnabled: true
    focusPolicy: Qt.NoFocus
    enabled: !current
    Accessible.role: Accessible.ListItem
    Accessible.name: hint !== "" ? text + ", " + hint : text
    Accessible.description: KeyLabel.text(kbd)
    Accessible.selected: active

    contentItem: RowLayout {
        spacing: control.spacing

        // The mark: a 20 px box, its mark centered; 0.6 opacity when disabled.
        Item {
            implicitWidth: 20
            implicitHeight: 20
            opacity: control.enabled ? 1 : 0.6
            AccountMark {
                visible: control.account > 0
                anchors.centerIn: parent
                tone: control.account
            }
            Avatar {
                visible: control.account === 0 && control.person
                anchors.centerIn: parent
                size: 20
                name: control.text
                // .hb-pop sets --surface-pressed to surface-raised-selected.
                color: Theme.surfaceRaisedSelected
            }
            Icon {
                visible: control.account === 0 && !control.person
                anchors.centerIn: parent
                name: control.iconName
                size: 16
            }
        }

        // The label on one line, cut at the end; the hint in muted caption text under it.
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Item {
                Layout.fillWidth: true
                implicitWidth: labelRow.implicitWidth
                implicitHeight: 20
                clip: labelRow.implicitWidth > width

                Row {
                    id: labelRow
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: control.parts(control.text, control.query)
                        // mark.hb-mark: the highlight fill, radius 2px, padding 0 1px. A disabled item
                        // shows no mark.
                        delegate: T.Control {
                            id: part
                            required property var modelData
                            readonly property bool marked: modelData.match && control.enabled
                            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                            implicitWidth: implicitContentWidth + leftPadding + rightPadding
                            implicitHeight: implicitContentHeight
                            leftPadding: marked ? 1 : 0
                            rightPadding: marked ? 1 : 0
                            background: Rectangle {
                                visible: part.marked
                                radius: 2
                                color: Theme.highlight
                            }
                            contentItem: Label {
                                style: Theme.text.body
                                font.weight: 500
                                color: control.enabled ? Theme.fg : Theme.fgSubtle
                                text: part.modelData.text
                            }
                        }
                    }
                }
            }
            Label {
                visible: control.hint !== ""
                Layout.fillWidth: true
                style: Theme.text.caption
                color: Theme.fgSubtle
                elide: Text.ElideRight
                text: control.hint
            }
        }

        Icon {
            visible: control.current
            name: "check"
            size: 15
            color: Theme.fgSubtle
        }
        Kbd {
            visible: !control.current && control.kbd !== ""
            keys: control.kbd
            keyColor: Theme.surfaceRaisedHover
        }
    }

    background: Rectangle {
        implicitHeight: 32
        radius: Theme.radiusSm
        color: control.active || control.showPressed ? Theme.surfaceRaisedSelected
             : control.showHover ? Theme.surfaceRaisedHover : "transparent"
    }
}
