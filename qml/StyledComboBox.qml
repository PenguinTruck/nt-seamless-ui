import QtQuick
import QtQuick.Controls.Basic

ComboBox {
    id: root
    implicitHeight: 34
    implicitWidth: Math.max(120, widestLabelWidth + leftPadding + rightPadding + 16)
    leftPadding: 9
    rightPadding: 28
    hoverEnabled: true

    font.family: Theme.sansFont
    font.pixelSize: 14

    property real widestLabelWidth: 0

    function recomputeWidestLabel() {
        var m = root.model
        if (!m || !m.length) { widestLabelWidth = 0; return }
        var maxW = 0
        for (var i = 0; i < m.length; i++) {
            var it = m[i]
            var lbl = root.textRole ? (typeof it === "object" && it !== null ? String(it[root.textRole] || "") : String(it || "")) : String(it || "")
            comboMetrics.text = lbl
            if (comboMetrics.advanceWidth > maxW) maxW = comboMetrics.advanceWidth
        }
        widestLabelWidth = Math.ceil(maxW)
    }

    onModelChanged: recomputeWidestLabel()
    onTextRoleChanged: recomputeWidestLabel()
    Component.onCompleted: recomputeWidestLabel()

    TextMetrics {
        id: comboMetrics
        font: root.font
    }

    delegate: ItemDelegate {
        width: root.width
        height: 32
        highlighted: root.highlightedIndex === index
        contentItem: Text {
            text: root.textRole ? (typeof modelData === "object" ? modelData[root.textRole] : model[root.textRole]) : modelData
            color: Theme.text
            font.family: Theme.sansFont
            font.pixelSize: 14
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: Rectangle {
            radius: 4
            color: highlighted ? Theme.select : "transparent"
        }
    }

    indicator: Icon {
        x: root.width - width - 8
        y: (root.height - height) / 2
        name: "down"
        iconSize: 16
        strokeColor: root.enabled ? Theme.muted : Theme.faint
    }

    contentItem: Text {
        leftPadding: 0
        rightPadding: 6
        text: root.displayText
        font: root.font
        color: root.enabled ? Theme.text : Theme.faint
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Rectangle {
        radius: 6
        color: root.enabled ? Theme.field : "transparent"
        border.width: 1
        border.color: root.activeFocus || root.popup.visible ? Theme.accent : (root.hovered ? Theme.edge : Theme.line)
    }

    popup: Popup {
        y: root.height + 2
        width: root.width
        implicitHeight: Math.min(contentItem.implicitHeight + 8, 280)
        padding: 4
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: root.popup.visible ? root.delegateModel : null
            currentIndex: root.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds
            boundsMovement: Flickable.StopAtBounds
            flickDeceleration: 8000
            ScrollIndicator.vertical: ScrollIndicator {}
        }
        background: Rectangle {
            color: Theme.field
            border.color: Theme.edge
            border.width: 1
            radius: 6
        }
    }
}
