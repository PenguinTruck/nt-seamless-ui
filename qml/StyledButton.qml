import QtQuick
import QtQuick.Controls.Basic

Button {
    id: root
    property string kind: "normal" // normal | primary | danger | quiet | tile
    property string iconName: ""
    property int iconSize: 16
    property string tip: ""
    property bool isActive: false

    padding: kind === "quiet" ? 6 : (kind === "tile" ? 12 : 12)
    leftPadding: kind === "quiet" ? 8 : 13
    rightPadding: kind === "quiet" ? 8 : 13
    topPadding: kind === "tile" ? 11 : 6
    bottomPadding: kind === "tile" ? 11 : 6
    implicitHeight: kind === "tile" ? 46 : 32
    hoverEnabled: true

    ToolTip.visible: hovered && tip.length > 0
    ToolTip.text: tip
    ToolTip.delay: 400

    contentItem: Item {
        implicitWidth: btnRow.implicitWidth
        implicitHeight: btnRow.implicitHeight
        Row {
            id: btnRow
            spacing: (root.iconName.length > 0 && root.text.length > 0) ? 8 : 0
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: root.kind === "tile" ? parent.left : undefined
            anchors.horizontalCenter: root.kind === "tile" ? undefined : parent.horizontalCenter
            Icon {
                visible: root.iconName.length > 0
                name: root.iconName
                iconSize: root.iconSize
                strokeColor: !root.enabled
                             ? Theme.faint
                             : (root.kind === "primary"
                                ? Theme.onAccent
                                : (root.kind === "danger"
                                   ? Theme.danger
                                   : (root.kind === "quiet" ? (root.hovered || root.checked ? Theme.text : Theme.muted) : Theme.text)))
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                visible: root.text.length > 0
                text: root.text
                font.family: Theme.sansFont
                font.pixelSize: 13
                font.weight: (root.kind === "primary" || root.kind === "danger") ? Font.DemiBold : Font.Normal
                color: !root.enabled
                       ? Theme.faint
                       : (root.kind === "primary"
                          ? Theme.onAccent
                          : (root.kind === "danger"
                             ? Theme.danger
                             : (root.kind === "quiet"
                                ? ((root.hovered || root.checked || root.isActive) ? Theme.text : Theme.muted)
                                : Theme.text)))
                horizontalAlignment: root.kind === "tile" ? Text.AlignLeft : Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    background: Rectangle {
        radius: 6
        color: {
            if (!root.enabled) return "transparent"
            if (root.kind === "primary") {
                if (root.down) return Qt.darker(Theme.accent, 1.1)
                return root.hovered ? Theme.accentHi : Theme.accent
            }
            if (root.kind === "danger") {
                return root.down ? Qt.darker(Theme.dangerBg, 1.15) : Theme.dangerBg
            }
            if (root.kind === "quiet") {
                if (root.checked || root.isActive) return Theme.select
                return root.hovered ? Theme.raised : "transparent"
            }
            if (root.down) return Theme.select
            return root.hovered ? Qt.lighter(Theme.raised, Theme.dark ? 1.08 : 0.98) : Theme.raised
        }
        border.width: (root.kind === "quiet" && !root.activeFocus) ? 0 : 1
        border.color: {
            if (!root.enabled) return root.kind === "primary" ? Theme.line : "transparent"
            if (root.activeFocus) return root.kind === "primary" ? Theme.text : Theme.accent
            if (root.kind === "primary") return root.hovered ? Theme.accentHi : Theme.accent
            if (root.kind === "danger") return Theme.danger
            return root.hovered ? Theme.edge : Theme.line
        }
    }
}
