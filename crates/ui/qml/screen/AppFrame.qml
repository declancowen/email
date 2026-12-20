import QtQuick
import QtQuick.Layouts
import Hyperbox.Ui

// The window frame of a screen: its panes side by side, left to right, on the canvas. Each pane
// states its own width rule (Rail: rail-width; ListPane: list-width; ReaderPane: fills the rest).
//
//     AppFrame {
//         Rail {}
//         ListPane { … }
//         ReaderPane { … }
//     }
//
// Islands (cowen's floating surface): the frame is chrome, and the work panes from `cardStart`
// (the list) to `island` (the reader) share one card on it, `islandGap` from its edges, with a
// line round it. A pane without a ground of its own names itself in `island`.
Rectangle {
    id: frame

    default property alias panes: row.data
    // The narrowest width that fits every pane's minimum: the window's minimum width.
    readonly property real minimumWidth: row.Layout.minimumWidth
    property bool islands: false
    readonly property int islandGap: islands ? 8 : 0
    property Item island: null
    property Item cardStart: null

    color: islands ? Theme.navGround : Theme.canvas

    Rectangle {
        id: card
        readonly property Item first: frame.cardStart?.visible ? frame.cardStart : frame.island
        visible: frame.islands && card.first !== null && (frame.island?.visible ?? false)
        x: card.first?.x ?? 0
        y: frame.island?.y ?? 0
        width: (frame.island?.x ?? 0) + (frame.island?.width ?? 0) - x
        height: frame.island?.height ?? 0
        radius: Theme.radiusLg
        color: Theme.island
    }

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 0
    }

    // The card's line, over the panes so their own grounds never cover it.
    Rectangle {
        visible: card.visible
        x: card.x
        y: card.y
        width: card.width
        height: card.height
        radius: card.radius
        color: "transparent"
        border.color: Theme.line
    }
}
