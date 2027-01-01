import QtQuick
import QtQuick.Templates as T
import Hyperbox.Ui

// A new message (C): the ComposeForm in a modal sheet, centred or in the bottom-right corner.
//     ComposeSheet {
//         accounts: [{ name: "Gmail", address: "sam@example.com", tone: 1 }]
//         fromAddress: "sam@example.com"
//         onFromChanged: address => …
//         recipients: [{ name: "Lina Haddad" }]
//         subject: draft.subject
//         body: draft.html
//         onRecipientTextChanged: suggestions = people.match(recipientText)
//         onSuggestionAccepted: index => …
//         onSendClicked: …
//     }
// It has the form's properties, functions and signals. Esc closes the suggestions first, then the
// sheet (the draft stays). Ctrl Shift Enter pops it out (`popOutClicked`).
// The send's own motion can take the sheet's place: `arriveQuietly()` and `leaveQuietly()` open and
// close it with no motion of its own, and its dim comes and goes at once.
T.Popup {
    id: control

    property string placement: "center"
    property bool expanded: false
    readonly property bool inCorner: placement === "bottomRight" && !expanded
    readonly property int edgeInset: expanded || inCorner ? Theme.space4 : 0
    readonly property real windowWidth: parent ? parent.width : 640
    readonly property real windowHeight: parent ? parent.height : 800

    property alias title: form.title
    property alias modes: form.modes
    property alias snippets: form.snippets
    readonly property alias snippetPicker: form.snippetPicker
    property alias mode: form.mode
    property alias statusError: form.statusError
    property alias status: form.status
    property alias accounts: form.accounts
    readonly property alias fromSelect: form.fromSelect
    property alias fromAddress: form.fromAddress
    readonly property alias recipientEditor: form.recipientEditor
    property alias recipients: form.recipients
    property alias selectedRecipient: form.selectedRecipient
    property alias recipientText: form.recipientText
    property alias suggestions: form.suggestions
    property alias activeSuggestion: form.activeSuggestion
    property alias subject: form.subject
    property alias body: form.body
    property alias plainText: form.plainText
    property alias formatBarShown: form.formatBarShown
    property alias cleanHtml: form.cleanHtml
    property alias spelling: form.spelling
    readonly property alias spellCheck: form.spellCheck
    property alias attachments: form.attachments
    property alias sending: form.sending
    property alias canAttach: form.canAttach
    property alias pasteAttachment: form.pasteAttachment
    readonly property alias attachmentDropActive: form.attachmentDropActive
    property alias canSend: form.canSend
    property alias canSendLater: form.canSendLater
    property alias canSendAndArchive: form.canSendAndArchive
    property alias canPopOut: form.canPopOut
    property alias canAddCc: form.canAddCc
    property alias quoteFolded: form.quoteFolded
    property alias quoteLabel: form.quoteLabel
    property alias signatureBlock: form.signatureBlock
    property alias signatureBelow: form.signatureBelow
    readonly property alias signatureItem: form.signatureItem
    readonly property alias toInput: form.toInput
    readonly property alias bodyEditor: form.bodyEditor
    readonly property alias invalidRecipient: form.invalidRecipient
    readonly property alias suggesting: form.suggesting
    property alias canMore: form.canMore
    readonly property alias sendButton: form.sendButton
    readonly property alias moreButton: form.moreButton
    property alias canUseEditor: form.canUseEditor
    property alias notice: form.notice
    property alias noticeTone: form.noticeTone
    property alias noticeIcon: form.noticeIcon
    property alias noticeAction: form.noticeAction
    readonly property alias noticeBanner: form.noticeBanner
    property alias bodyLocked: form.bodyLocked
    property alias sendReason: form.sendReason
    property alias inert: form.inert

    signal modeChosen(string mode)
    signal snippetChosen(int index, int from, int to)
    signal filesDropped(var urls)
    signal imagesDropped(var urls, int position)
    signal quoteOpened()
    signal attachmentOpened(int index)
    signal attachmentOpenExternal(int index)
    signal sendClicked()
    signal sendLaterChosen(date when)
    signal sendAndArchiveClicked()
    signal discardClicked()
    signal moreClicked(Item anchor)
    signal attachClicked()
    signal popOutClicked()
    signal fromChanged(string address)
    signal ccClicked()
    signal bccClicked()
    signal recipientRemoved(int index)
    signal recipientEntered(string text, string field)
    signal suggestionAccepted(int index, string field)
    signal attachmentRemoved(int index)
    signal editorRequested()
    signal noticeActionClicked()
    Component.onCompleted: {
        for (const name of ["modeChosen", "snippetChosen", "filesDropped", "imagesDropped", "quoteOpened", "attachmentOpened", "attachmentOpenExternal", "sendClicked", "sendLaterChosen", "sendAndArchiveClicked", "discardClicked", "moreClicked", "attachClicked", "popOutClicked", "fromChanged", "ccClicked", "bccClicked", "recipientRemoved", "recipientEntered", "suggestionAccepted", "attachmentRemoved", "editorRequested", "noticeActionClicked"])
            form[name].connect(control[name])
    }

    function send(at, archive) { form.send(at, archive) }
    function openSendMenu() { form.openSendMenu() }
    function insertText(text) { form.insertText(text) }
    function replaceText(start, end, text) { form.replaceText(start, end, text) }
    function caret() { return form.caret() }
    function attachmentChipAt(index) { return form.attachmentChipAt(index) }

    onAboutToShow: form.focusFirst()

    // Opens and closes with no enter or exit motion, the dim at once. The form shows whole: the last
    // exit left it faded out.
    property bool quiet: false
    function arriveQuietly() {
        form.opacity = 1
        form.scale = 1
        form.y = 0
        quiet = true
        open()
        quiet = false
    }
    function leaveQuietly() {
        quiet = true
        close()
        quiet = false
    }

    // A regular centred sheet keeps its header room. The corner and expanded sheet keep an
    // inset from the window edges. Resizing keeps the same form and the editor's focus.
    parent: T.Overlay.overlay
    width: Math.min(expanded ? 840 : 640, Math.max(0, windowWidth - 2 * edgeInset))
    x: Math.round(inCorner ? windowWidth - width - edgeInset : (windowWidth - width) / 2)
    y: Math.round(Math.max(0, inCorner ? windowHeight - height - edgeInset
        : expanded ? (windowHeight - height) / 2 : Math.min(96, windowHeight - height - Theme.space4)))
    implicitHeight: implicitContentHeight
    padding: 0
    modal: true
    focus: true
    // While the send waits for the app, the sheet stays: no Esc, no press outside closes it.
    closePolicy: form.inert ? T.Popup.NoAutoClose : T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside
    T.Overlay.modal: Scrim { instant: control.quiet }

    contentItem: ComposeForm {
        id: form
        roomHeight: control.windowHeight
        canExpand: true
        expanded: control.expanded
        onExpandClicked: control.expanded = !control.expanded
        onCloseClicked: control.close()
    }

    // In: opacity, translateY 8 → 0 and scale 0.985 → 1 over duration-slow (ease-enter).
    enter: quiet ? null : popIn
    exit: quiet ? null : popOut
    readonly property Transition popIn: Transition { PopIn { target: form; fromY: 8; fromScale: 0.985; duration: Theme.duration.slow } }
    readonly property Transition popOut: Transition { PopOut { target: form } }
}
