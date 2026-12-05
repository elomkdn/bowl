import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: popup
    required property var app
    property bool showingSubscriptions: false
    readonly property int popupWidth: Kirigami.Units.gridUnit * 20
    Layout.minimumWidth: popupWidth
    Layout.preferredWidth: popupWidth
    Layout.maximumWidth: popupWidth
    Layout.minimumHeight: implicitHeight
    Layout.preferredHeight: implicitHeight
    Layout.maximumHeight: implicitHeight

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: popup.app.installedAgents
            PC3.ToolButton {
                required property string modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: popup.app.agentNames[modelData]
                checked: !popup.showingSubscriptions && popup.app.agent === modelData
                onClicked: {
                    popup.app.setAgent(modelData)
                    popup.showingSubscriptions = false
                }
            }
        }
        Item {
            visible: !popup.app.installedAgents.length
            Layout.fillWidth: true
        }
        PC3.ToolButton {
            icon.name: "im-user"
            icon.color: Kirigami.Theme.textColor
            text: i18n("Subscriptions")
            display: PC3.AbstractButton.IconOnly
            checked: popup.showingSubscriptions
            PC3.ToolTip.text: text
            PC3.ToolTip.visible: hovered
            PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
            onClicked: popup.showingSubscriptions = !popup.showingSubscriptions
        }
    }
    FullView {
        visible: !popup.showingSubscriptions
        app: popup.app
        Layout.fillWidth: true
        Layout.maximumWidth: popup.popupWidth
    }
    Subscriptions {
        visible: popup.showingSubscriptions
        app: popup.app
        Layout.fillWidth: true
    }
}
