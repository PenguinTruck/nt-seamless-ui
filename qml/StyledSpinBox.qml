import QtQuick
import QtQuick.Controls.Basic

SpinBox {
    id: root
    property string suffix: ""
    implicitHeight: 34
    implicitWidth: 140
    editable: true

    textFromValue: function(value, locale) {
        return value.toString() + root.suffix
    }
    valueFromText: function(text, locale) {
        var cleaned = text.replace(root.suffix, "").trim()
        var n = parseInt(cleaned, 10)
        return isNaN(n) ? root.value : n
    }

    contentItem: TextInput {
        z: 2
        text: root.textFromValue(root.value, root.locale)
        font.family: Theme.sansFont
        font.pixelSize: 13
        color: root.enabled ? Theme.text : Theme.faint
        selectionColor: Theme.select
        selectedTextColor: Theme.text
        horizontalAlignment: Qt.AlignLeft
        verticalAlignment: Qt.AlignVCenter
        leftPadding: 10
        rightPadding: 26
        readOnly: !root.editable
        enabled: root.enabled
    }

    up.indicator: Rectangle {
        x: root.width - 24
        y: 1
        width: 23
        height: root.height / 2 - 1
        color: "transparent"
        Icon {
            name: "up"
            iconSize: 11
            strokeColor: root.enabled ? Theme.muted : Theme.faint
            anchors.centerIn: parent
        }
    }

    down.indicator: Rectangle {
        x: root.width - 24
        y: root.height / 2
        width: 23
        height: root.height / 2 - 1
        color: "transparent"
        Icon {
            name: "down"
            iconSize: 11
            strokeColor: root.enabled ? Theme.muted : Theme.faint
            anchors.centerIn: parent
        }
    }

    background: Rectangle {
        radius: 6
        color: root.enabled ? Theme.field : "transparent"
        border.width: 1
        border.color: root.activeFocus ? Theme.accent : (root.hovered ? Theme.edge : Theme.line)
    }
}
