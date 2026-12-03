import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: popup
    required property var app
    readonly property int popupWidth: Kirigami.Units.gridUnit * 20
    Layout.minimumWidth: popupWidth
    Layout.preferredWidth: popupWidth
    Layout.maximumWidth: popupWidth
    Layout.minimumHeight: implicitHeight
    Layout.preferredHeight: implicitHeight
    Layout.maximumHeight: implicitHeight

    PC3.TabBar {
        id: pages
        Layout.fillWidth: true
        PC3.TabButton { text: i18n("Agents") }
        PC3.TabButton { text: i18n("Subscriptions") }
    }
    FullView {
        visible: pages.currentIndex === 0
        app: popup.app
        Layout.fillWidth: true
        Layout.maximumWidth: popup.popupWidth
    }
    Subscriptions {
        visible: pages.currentIndex === 1
        app: popup.app
        Layout.fillWidth: true
    }
}
