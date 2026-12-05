import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: page
    required property var app
    property string editProvider: ""
    property string editId: ""
    readonly property var providers: ["claude", "codex"].filter(p => app.agents[p]?.installed)
    readonly property var routed: app.agents.opencode?.providers || {}

    function edit(provider, id, label) {
        editProvider = provider
        editId = id
        accountName.text = label
        accountName.forceActiveFocus()
    }
    function save() {
        if (!accountName.text.trim() || app.accountBusy) return
        app.manageAccount(editId ? "rename" : "add", editProvider, editId, accountName.text.trim())
        editProvider = ""
    }

    QQC.ScrollView {
        id: scroll
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(content.implicitHeight, Kirigami.Units.gridUnit * 19)
        contentWidth: availableWidth
        contentHeight: content.implicitHeight
        clip: true
        QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff

        ColumnLayout {
            id: content
            width: scroll.availableWidth
            spacing: Kirigami.Units.largeSpacing
            PC3.Label {
                visible: !page.providers.length && !Object.keys(page.routed).length
                text: i18n("No subscription or provider usage found.")
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Repeater {
                model: page.providers
                ColumnLayout {
                    id: group
                    required property string modelData
                    readonly property var rows: page.app.agents[modelData]?.accounts || []
                    readonly property string selected: page.app.selectedAccount(modelData).id || "default"
                    Layout.fillWidth: true
                    RowLayout {
                        Layout.fillWidth: true
                        PC3.Label {
                            text: group.modelData === "claude" ? "Anthropic" : "OpenAI"
                            font.bold: true
                            Layout.fillWidth: true
                        }
                        PC3.ToolButton {
                            icon.name: "list-add"
                            icon.color: Kirigami.Theme.textColor
                            text: i18n("Add account")
                            display: PC3.AbstractButton.TextBesideIcon
                            onClicked: page.edit(group.modelData, "", "")
                        }
                    }
                    Repeater {
                        model: group.rows
                        ColumnLayout {
                            id: account
                            required property var modelData
                            readonly property string label: modelData.label || i18n("Default account")
                            Layout.fillWidth: true
                            RowLayout {
                                Layout.fillWidth: true
                                PC3.RadioButton {
                                    text: account.label
                                    enabled: !account.modelData.pending
                                    checked: account.modelData.id === group.selected
                                    autoExclusive: false
                                    Layout.fillWidth: true
                                    onClicked: page.app.selectAccount(group.modelData, account.modelData.id)
                                }
                                PC3.ToolButton {
                                    visible: account.modelData.id !== "default"
                                    icon.name: "edit-rename"
                                    text: i18n("Rename account")
                                    display: PC3.AbstractButton.IconOnly
                                    PC3.ToolTip.text: text
                                    PC3.ToolTip.visible: hovered
                                    onClicked: page.edit(group.modelData, account.modelData.id, account.label)
                                }
                                PC3.ToolButton {
                                    icon.name: "im-user"
                                    icon.color: Kirigami.Theme.textColor
                                    text: i18n("Sign in")
                                    display: account.modelData.pending ? PC3.AbstractButton.TextBesideIcon : PC3.AbstractButton.IconOnly
                                    PC3.ToolTip.text: text
                                    PC3.ToolTip.visible: hovered
                                    enabled: !page.app.accountBusy
                                    onClicked: page.app.manageAccount("login", group.modelData, account.modelData.id, "")
                                }
                            }
                            PC3.Label {
                                visible: text !== ""
                                text: account.modelData.pending ? i18n("Awaiting sign-in")
                                    : [account.modelData.plan || "", account.modelData.credits
                                        ? i18n("%1 credits", account.modelData.credits) : ""].filter(Boolean).join(" · ")
                                textFormat: Text.PlainText
                                font: Kirigami.Theme.smallFont
                            }
                            PC3.ToolButton {
                                visible: account.modelData.pending === true
                                enabled: !page.app.accountBusy
                                icon.name: "dialog-cancel"
                                text: i18n("Cancel account setup")
                                display: PC3.AbstractButton.TextBesideIcon
                                onClicked: {
                                    if (page.editProvider === group.modelData && page.editId === account.modelData.id)
                                        page.editProvider = ""
                                    page.app.manageAccount("cancel", group.modelData, account.modelData.id, "")
                                }
                            }
                            PC3.Label {
                                visible: !account.modelData.pending && !(account.modelData.windows || []).length
                                text: i18n("No quota reported")
                                opacity: 0.7
                            }
                            Repeater {
                                model: account.modelData.windows || []
                                UsageMeter {
                                    required property var modelData
                                    title: page.app.windowLabel(modelData)
                                    windowData: modelData
                                    windowLength: modelData.length || 0
                                    used: page.app.currentUse(modelData)
                                    now: page.app.now
                                    resetPhrase: page.app.resetPhrase(modelData)
                                    barColor: page.app.quotaColor(used, page.app.isLimited(modelData))
                                }
                            }
                        }
                    }
                    PC3.CheckBox {
                        visible: group.rows.filter(a => !a.pending).length > 1
                        text: i18n("Switch accounts at 95% usage")
                        checked: page.app.autoSwitch(group.modelData)
                        onToggled: page.app.setAutoSwitch(group.modelData, checked)
                    }
                }
            }
            PC3.Label {
                visible: Object.keys(page.routed).length > 0
                text: i18n("Provider usage via OpenCode today")
                font.bold: true
            }
            Repeater {
                model: Object.keys(page.routed).sort()
                PC3.Label {
                    required property string modelData
                    readonly property var usage: page.routed[modelData]
                    text: usage ? i18n("%1 · %2 tokens · %3 USD", modelData,
                        Number(usage.tokens).toLocaleString(Qt.locale(), "f", 0),
                        Number(usage.cost).toLocaleString(Qt.locale(), "f", 2)) : ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
            }
        }
    }
    RowLayout {
        visible: page.editProvider !== ""
        Layout.fillWidth: true
        PC3.TextField {
            id: accountName
            placeholderText: i18n("Account name")
            maximumLength: 64
            Layout.fillWidth: true
            onAccepted: page.save()
            Keys.onEscapePressed: page.editProvider = ""
        }
        PC3.Button {
            text: page.editId ? i18n("Save") : i18n("Sign in")
            enabled: accountName.text.trim().length > 0 && !page.app.accountBusy
            onClicked: page.save()
        }
        PC3.ToolButton {
            icon.name: "dialog-cancel"
            text: i18n("Cancel")
            display: PC3.AbstractButton.IconOnly
            onClicked: page.editProvider = ""
        }
    }
    PC3.Label {
        text: page.app.accountError
        visible: text.length > 0
        wrapMode: Text.Wrap
        color: Kirigami.Theme.negativeTextColor
        Layout.fillWidth: true
    }
}
