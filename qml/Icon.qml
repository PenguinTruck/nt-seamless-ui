import QtQuick

Canvas {
    id: root
    property string name: ""
    property color strokeColor: Theme.text
    property int iconSize: 16

    width: iconSize
    height: iconSize
    implicitWidth: iconSize
    implicitHeight: iconSize

    onNameChanged: requestPaint()
    onStrokeColorChanged: requestPaint()
    onIconSizeChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var s = Math.min(width, height) / 16.0
        ctx.scale(s, s)
        ctx.strokeStyle = strokeColor
        ctx.lineWidth = 1.45
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        ctx.beginPath()

        switch (name) {
        case "refresh":
            ctx.arc(8, 8, 5.2, -0.85, Math.PI * 1.45, false)
            ctx.moveTo(11.8, 1.8); ctx.lineTo(11.8, 4.8); ctx.lineTo(8.8, 4.8)
            break
        case "plus":
            ctx.moveTo(8, 3); ctx.lineTo(8, 13)
            ctx.moveTo(3, 8); ctx.lineTo(13, 8)
            break
        case "down":
            ctx.moveTo(4, 6); ctx.lineTo(8, 10); ctx.lineTo(12, 6)
            break
        case "up":
            ctx.moveTo(4, 10); ctx.lineTo(8, 6); ctx.lineTo(12, 10)
            break
        case "check":
            ctx.moveTo(3.5, 8.5); ctx.lineTo(6.5, 11.5); ctx.lineTo(12.5, 5)
            break
        case "folder":
            ctx.moveTo(2, 4); ctx.lineTo(6.4, 4); ctx.lineTo(8, 5.8); ctx.lineTo(14, 5.8)
            ctx.lineTo(14, 12.8); ctx.lineTo(2, 12.8); ctx.closePath()
            break
        case "note":
            ctx.moveTo(3.5, 2); ctx.lineTo(12.5, 2); ctx.lineTo(12.5, 14); ctx.lineTo(3.5, 14); ctx.closePath()
            ctx.moveTo(6, 5.5); ctx.lineTo(10, 5.5)
            ctx.moveTo(6, 8); ctx.lineTo(10, 8)
            ctx.moveTo(6, 10.5); ctx.lineTo(8.5, 10.5)
            break
        case "brush":
            ctx.moveTo(13.5, 2.5); ctx.lineTo(7.5, 8.5)
            ctx.lineTo(5, 8.8); ctx.lineTo(3.8, 11); ctx.lineTo(2.5, 13)
            ctx.lineTo(6, 12.8); ctx.lineTo(8, 11.2); ctx.lineTo(7.5, 8.5)
            break
        case "prompt":
            ctx.moveTo(2, 3); ctx.lineTo(14, 3); ctx.lineTo(14, 13); ctx.lineTo(2, 13); ctx.closePath()
            ctx.moveTo(4.5, 6); ctx.lineTo(6.8, 8); ctx.lineTo(4.5, 10)
            ctx.moveTo(8.5, 10.3); ctx.lineTo(11.5, 10.3)
            break
        case "shell":
            ctx.moveTo(4.5, 3); ctx.lineTo(9.5, 8); ctx.lineTo(3.5, 13)
            ctx.moveTo(9, 13); ctx.lineTo(13, 13)
            break
        case "triangle":
            ctx.moveTo(8, 2.5); ctx.lineTo(14, 13); ctx.lineTo(2, 13); ctx.closePath()
            break
        case "cube":
            ctx.moveTo(8, 1.8); ctx.lineTo(13.5, 4.8); ctx.lineTo(13.5, 11.2)
            ctx.lineTo(8, 14.2); ctx.lineTo(2.5, 11.2); ctx.lineTo(2.5, 4.8); ctx.closePath()
            ctx.moveTo(2.5, 4.8); ctx.lineTo(8, 7.8); ctx.lineTo(13.5, 4.8)
            ctx.moveTo(8, 7.8); ctx.lineTo(8, 14.2)
            break
        case "globe":
            ctx.arc(8, 8, 6, 0, Math.PI * 2)
            ctx.moveTo(2, 8); ctx.lineTo(14, 8)
            ctx.moveTo(8, 2); ctx.lineTo(5.5, 5); ctx.lineTo(5.5, 11); ctx.lineTo(8, 14)
            ctx.moveTo(8, 2); ctx.lineTo(10.5, 5); ctx.lineTo(10.5, 11); ctx.lineTo(8, 14)
            break
        }
        ctx.stroke()
    }
}
