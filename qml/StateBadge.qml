import QtQuick

Canvas {
    id: root
    property string state: "shut off"
    property color behindColor: Theme.side

    width: 18
    height: 18
    implicitWidth: 18
    implicitHeight: 18

    onStateChanged: requestPaint()
    onBehindColorChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var cx = width / 2.0
        var cy = height / 2.0

        // Backing disc
        ctx.beginPath()
        ctx.arc(cx, cy, 8.5, 0, Math.PI * 2)
        ctx.fillStyle = behindColor
        ctx.fill()

        if (state === "running") {
            ctx.beginPath()
            ctx.arc(cx, cy, 7.8, 0, Math.PI * 2)
            ctx.fillStyle = Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24)
            ctx.fill()
            ctx.beginPath()
            ctx.arc(cx, cy, 4.5, 0, Math.PI * 2)
            ctx.fillStyle = Theme.accent
            ctx.fill()
        } else if (state === "hibernated") {
            ctx.beginPath()
            ctx.arc(cx, cy, 5.8, 0, Math.PI * 2)
            ctx.fillStyle = Theme.sleep
            ctx.fill()
            ctx.beginPath()
            ctx.arc(cx + 3.0, cy - 2.0, 4.8, 0, Math.PI * 2)
            ctx.fillStyle = behindColor
            ctx.fill()
        } else if (state === "paused") {
            ctx.fillStyle = Theme.warn
            ctx.fillRect(cx - 3.8, cy - 4.8, 2.8, 9.6)
            ctx.fillRect(cx + 1.0, cy - 4.8, 2.8, 9.6)
        } else {
            ctx.beginPath()
            if (state === "no-vm") ctx.setLineDash([2.0, 1.8])
            ctx.arc(cx, cy, 4.5, 0, Math.PI * 2)
            ctx.strokeStyle = Theme.muted
            ctx.lineWidth = 1.6
            ctx.stroke()
        }
    }
}
