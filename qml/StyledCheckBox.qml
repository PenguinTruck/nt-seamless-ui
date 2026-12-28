import QtQuick
import QtQuick.Controls.Basic

CheckBox {
    id: root
    property string tip: ""
    property bool mutedLabel: false
    spacing: 8
    hoverEnabled: true
    implicitHeight: 26

    ToolTip.visible: hovered && tip.length > 0
    ToolTip.text: tip
    ToolTip.delay: 400

    indicator: Rectangle {
        implicitWidth: 16
        implicitHeight: 16
        x: root.leftPadding
        y: (root.height - height) / 2
        radius: 4
        color: !root.enabled ? "transparent" : (root.checked ? Theme.accent : Theme.field)
        border.width: 1
        border.color: !root.enabled
                      ? Theme.line
                      : (root.checked ? Theme.accent : (root.hovered || root.activeFocus ? Theme.accent : Theme.edge))
        Icon {
            visible: root.checked
            name: "check"
            iconSize: 13
            strokeColor: Theme.onAccent
            anchors.centerIn: parent
        }
    }

    contentItem: Text {
        text: root.text
        font.family: Theme.sansFont
        font.pixelSize: 13
        color: !root.enabled ? Theme.faint : (root.mutedLabel ? Theme.muted : Theme.text)
        verticalAlignment: Text.AlignVCenter
        leftPadding: root.indicator.width + root.spacing
    }
}
