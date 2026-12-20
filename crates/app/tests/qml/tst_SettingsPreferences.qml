import QtCore
import QtQuick
import QtQuick.Templates as T
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"
import "../../../ui/tests/support/reveal.js" as Scroll

// Settings choices reach the mail list, reader and fresh composers. The qmltest wrapper gives
// this test its own profile, so it can check the defaults without changing the person's settings.
Item {
    id: test
    readonly property bool busy: driver.busy
    // Native title-bar placement is outside this test; the real window still lays out the pages.
    Main { id: main; width: 1280; height: 800; x: 40; y: 40; flags: Qt.Window | Qt.FramelessWindowHint }
    Item { parent: main.contentItem; TestEvent { id: events } }
    Settings { id: composeFile; location: AppInfo.settingsFile; category: "compose" }

    readonly property var shell: main.contentItem.children[0].children.find(c => c.item && c.item.compose)?.item ?? null
    readonly property var settings: main.contentItem.children[0].children.find(c => c.item && c.item.removeDialog)?.item ?? null
    readonly property var pages: settings?.pages ?? null
    readonly property var sheet: shell?.compose.sheet ?? null
    readonly property var fontChoice: named("fontChoice")
    readonly property var sizeChoice: find(pages, item => item instanceof Segmented && item.label === qsTr("Size"))

    function check(ok, why) { if (!ok) throw new Error(why) }
    function find(item, match) {
        if (!item || !item.visible) return null
        if (match(item)) return item
        for (const child of item.children) {
            const result = find(child, match)
            if (result) return result
        }
        return null
    }
    function named(name) { return find(pages, item => item.objectName === name) }
    function button(item, text) { return find(item, child => child instanceof T.AbstractButton && child.text === text) }
    function click(item) {
        if (!item) throw new Error("The requested control is missing")
        Scroll.reveal(item)
        events.mouseClick(item, item.width / 2, item.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
    }
    function choose(control, text) { click(button(control, text)) }
    function appearance() { main.openSettingsSection(qsTr("Appearance")) }
    function ready(section) { return !!pages && settings.section === section && !pages.stack.busy }
    function styleIs(value) {
        return settings.appearance.accountStyle === value && shell.accountStyle === value
            && shell.listPane.listView.itemAtIndex(0)?.accountStyle === value
    }
    function sizeIs(value, scale) {
        return settings.appearance.textSize === value && Theme.textScale === scale
    }
    function preparedIs(count) {
        return settings.advanced.preparedPages === count && shell.preparedPages === count
            && shell.messageStack.preparedPages === count
    }

    StepDriver {
        id: driver
        windows: [main]
        timeout: 5000
        steps: [
            { what: "the inbox is ready", until: () => !!shell && main.visible && shell.listPane.listView.itemAtIndex(0),
              then: appearance },
            { what: "the current preference defaults are shown", until: () => ready(qsTr("Appearance")) && !!pages.accountStyleControl,
              then: () => {
                  check(styleIs("bar"), "the default account style reaches a real mail row")
                  check(sizeIs("default", 1) && settings.appearance.font === "" && Theme.uiFont === "",
                        "the default font and text size reach the theme")
                  check(preparedIs(2), "two prepared messages is the default in the reader")
                  check(!settings.compose.markExternal && !shell.markExternal && shell.compose.internalDomains.length === 0,
                        "external-domain checks start off")
                  check(!named("composePlainTextSwitch").checked && !shell.compose.plainByDefault(),
                        "new compositions start with formatting")
                  click(pages.accountStyleControl.cards.itemAt(1))
              } },
            { what: "Dot reaches the mail row", until: () => styleIs("dot"),
              then: () => click(pages.accountStyleControl.cards.itemAt(2)) },
            { what: "Icon reaches the mail row", until: () => styleIs("icon"),
              then: () => click(pages.accountStyleControl.cards.itemAt(3)) },
            { what: "Avatar reaches the mail row", until: () => styleIs("avatar"),
              then: () => click(pages.accountStyleControl.cards.itemAt(0)) },
            { what: "Bar is restored", until: () => styleIs("bar"),
              then: () => choose(sizeChoice, qsTr("Larger")) },
            { what: "Larger scales the interface", until: () => sizeIs("larger", 1.125),
              then: () => choose(sizeChoice, qsTr("Smaller")) },
            { what: "Smaller scales the interface", until: () => sizeIs("smaller", 0.92),
              then: () => choose(sizeChoice, qsTr("Default")) },
            { what: "Default restores the interface size", until: () => sizeIs("default", 1),
              then: () => click(fontChoice.trigger) },
            { what: "the font picker opens", until: () => fontChoice?.list?.opened && FontCatalog.ready,
              then: () => choose(fontChoice.list.contentItem, qsTr("System font")) },
            { what: "System font reaches text styles", until: () => !fontChoice.list.visible && settings.appearance.font === "system"
                  && Theme.uiFont === FontCatalog.systemFamily && Theme.text.body.font.family === FontCatalog.systemFamily,
              then: () => click(fontChoice.trigger) },
            { what: "restore the default font through the picker", until: () => fontChoice.list.opened,
              then: () => choose(fontChoice.list.contentItem, fontChoice.defaultFamily) },
            { what: "the default font is restored", until: () => !fontChoice.list.visible && settings.appearance.font === "" && Theme.uiFont === "",
              then: () => click(named("markExternalSwitch")) },
            { what: "external-domain checks reveal My domains", until: () => settings.compose.markExternal && shell.markExternal
                  && !!named("internalDomainsField"),
              then: () => click(named("internalDomainsField").input) },
            { what: "the domain input has keyboard focus", until: () => named("internalDomainsField").input.activeFocus,
              then: () => {
                  check(WheelInput.focusWindow(main), "the domain input's window has Qt keyboard focus")
                  const input = named("internalDomainsField").input
                  input.selectAll()
                  for (const character of "example.org, mail.example") events.keyClickChar(character, Qt.NoModifier, -1)
                  events.keyClick(Qt.Key_Return, Qt.NoModifier, -1)
              } },
            { what: "accepted domains reach recipient checks", until: () => settings.compose.internalDomains === "example.org, mail.example"
                  && shell.internalDomainsText === "example.org, mail.example"
                  && shell.compose.internalDomains.includes("example.org") && shell.compose.internalDomains.includes("mail.example"),
              then: () => click(named("markExternalSwitch")) },
            { what: "turning checks off preserves the saved domains", until: () => !shell.markExternal && shell.compose.internalDomains.length === 0,
              then: () => {
                  check(!settings.compose.markExternal && !named("internalDomainsField"), "My domains hides when checks are off")
                  check(settings.compose.internalDomains === "example.org, mail.example", "turning checks off keeps the domain preference")
                  click(named("composePlainTextSwitch"))
              } },
            { what: "plain text is written for the next composer", until: () => named("composePlainTextSwitch").checked && shell.compose.plainByDefault(),
              then: () => {
                  composeFile.sync()
                  check(String(composeFile.value("plainText", false)) === "true", "the plain-text preference is stored immediately")
                  main.closeSettings()
              } },
            { what: "open a message with the saved preference", until: () => !main.settingsOpen && shell.visible,
              then: () => shell.compose.newMessage() },
            { what: "the new message uses plain text", until: () => sheet.opened,
              then: () => {
                  check(sheet.plainText && sheet.bodyEditor.plainText, "the actual message editor opens in plain text")
                  sheet.close()
              } },
            { what: "the plain-text message closes", until: () => !sheet.visible,
              then: () => { shell.compose.toast.close(); appearance() } },
            { what: "the retained page shows the saved plain-text preference", until: () => ready(qsTr("Appearance")) && !!named("composePlainTextSwitch"),
              then: () => {
                  check(named("composePlainTextSwitch").checked, "reopening Settings retains plain text")
                  click(named("composePlainTextSwitch"))
              } },
            { what: "formatting is restored for the next composer", until: () => !named("composePlainTextSwitch").checked && !shell.compose.plainByDefault(),
              then: () => {
                  composeFile.sync()
                  check(String(composeFile.value("plainText", true)) === "false", "turning plain text off is stored immediately")
                  main.closeSettings()
              } },
            { what: "open a message with formatting restored", until: () => !main.settingsOpen && shell.visible,
              then: () => shell.compose.newMessage() },
            { what: "the next message uses formatting", until: () => sheet.opened,
              then: () => {
                  check(!sheet.plainText && !sheet.bodyEditor.plainText, "turning the setting off restores the actual editor's formatting")
                  sheet.close()
              } },
            { what: "the formatted message closes", until: () => !sheet.visible,
              then: () => { shell.compose.toast.close(); main.openSettingsSection(qsTr("Privacy")) } },
            { what: "company logos start off", until: () => ready(qsTr("Privacy")) && !!named("companyLogosSwitch"),
              then: () => {
                  check(!named("companyLogosSwitch").checked && !settings.privacy.companyLogos && !shell.messageStack.companyLogos,
                        "company-logo lookups start off")
                  click(named("companyLogosSwitch"))
              } },
            { what: "company logos reach the reader", until: () => settings.privacy.companyLogos && shell.companyLogos && shell.messageStack.companyLogos,
              then: () => click(named("companyLogosSwitch")) },
            { what: "company logos can be disabled again", until: () => !settings.privacy.companyLogos && !shell.companyLogos && !shell.messageStack.companyLogos,
              then: () => main.openSettingsSection(qsTr("Advanced")) },
            { what: "the prepared-message preference is shown", until: () => ready(qsTr("Advanced")) && !!named("preparedPagesControl"),
              then: () => {
                  check(named("preparedPagesControl").value === 2, "the prepared-message control shows the current value")
                  choose(named("preparedPagesControl"), qsTr("Off"))
              } },
            { what: "Off disables preparing messages", until: () => preparedIs(0),
              then: () => choose(named("preparedPagesControl"), qsTr("4 messages")) },
            { what: "four prepared messages reaches the reader", until: () => preparedIs(4),
              then: () => choose(named("preparedPagesControl"), qsTr("2 messages")) },
            { what: "two prepared messages is restored", until: () => preparedIs(2), then: () => main.closeSettings() },
            { what: "the inbox is visible again", until: () => !main.settingsOpen && shell.visible && !shell.compose.toast.visible }
        ]
    }
}
