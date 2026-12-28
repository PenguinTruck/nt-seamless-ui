import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Window

Window {
    id: win
    property string bottleName: ""
    property string gpu: "nvidia"
    property bool useShm: true
    property bool useVsockVideo: true
    property string cursorPark: "monitor"
    property string rdpTransport: "auto"

    property string step1Text: "⏳ 1. 註冊 NTSeamlessBrowser 與 DISM 預設關聯..."
    property string step2Text: "○  2. 將 Windows 設定頁嵌入右側區域"
    property string step3Text: "○  3. 在右側最上方點一下「設為預設值 (Set default)」"
    property string curText: ""
    property bool finished: false
    property int bindAttempts: 0
    property int reqOpenId: -1
    property int reqPollId: -1

    title: "設定 Linux 預設瀏覽器 — " + bottleName
    width: 1100
    height: 620
    minimumWidth: 960
    minimumHeight: 540
    color: Theme.ground

    function startWizard() {
        finished = false
        bindAttempts = 0
        step1Text = "⏳ 1. 註冊 NTSeamlessBrowser 與 DISM 預設關聯..."
        step2Text = "○  2. 將 Windows 設定頁嵌入右側區域"
        step3Text = "○  3. 在右側最上方點一下「設為預設值 (Set default)」"
        curText = ""
        RailEmbed.attach(win, win.bottleName, "nt-win-systemsettings|Settings|設定")
        syncEmbedArea()
        reqOpenId = Backend.call("open_default_browser_settings", {
            name: win.bottleName,
            gpu: win.gpu,
            use_shm: win.useShm,
            use_vsock_video: win.useVsockVideo,
            cursor_park: win.cursorPark,
            rdp_transport: win.rdpTransport
        })
    }

    function syncEmbedArea() {
        var pt = embedRect.mapToItem(null, 0, 0)
        RailEmbed.setArea(Math.round(pt.x), Math.round(pt.y), Math.round(embedRect.width), Math.round(embedRect.height))
    }

    onClosing: {
        bindTimer.stop()
        pollTimer.stop()
        RailEmbed.release()
    }

    Connections {
        target: Backend
        function onRpcFinished(id, result, error) {
            if (id === win.reqOpenId) {
                win.reqOpenId = -1
                if (error && error.length > 0) {
                    win.step1Text = "✗  1. 失敗：" + error
                    return
                }
                if (result && result.is_default) {
                    win.step1Text = "✓  1. NTSeamlessBrowser 已是預設瀏覽器"
                    win.step2Text = "✓  2. 無需重新設定"
                    win.step3Text = "✓  3. http/https 已導向 Linux 預設瀏覽器"
                    win.finished = true
                    RailEmbed.release()
                    return
                }
                win.step1Text = "✓  1. 已註冊 NTSeamlessBrowser"
                bindTimer.start()
                pollTimer.start()
            } else if (id === win.reqPollId) {
                win.reqPollId = -1
                if (error || !result) return
                win.curText = "目前：http=" + (result.http_progid || "未設") + " · https=" + (result.https_progid || "未設")
                if (result.is_default) {
                    pollTimer.stop()
                    bindTimer.stop()
                    win.finished = true
                    win.step3Text = "✓  3. 已偵測完成！所有網頁連結將由 Linux 瀏覽器開啟"
                    RailEmbed.release()
                    Backend.call("close_default_browser_settings", { name: win.bottleName })
                }
            }
        }
    }

    Connections {
        target: RailEmbed
        function onBindSucceeded() {
            bindTimer.stop()
            win.step2Text = "✓  2. 已將 Windows 設定頁直接嵌入右側區域"
        }
    }

    Timer {
        id: bindTimer
        interval: 250
        repeat: true
        onTriggered: {
            win.bindAttempts++
            win.syncEmbedArea()
            RailEmbed.tryBind()
            if (win.bindAttempts >= 32) stop()
        }
    }

    Timer {
        id: pollTimer
        interval: 1000
        repeat: true
        onTriggered: {
            if (win.reqPollId < 0) {
                win.reqPollId = Backend.call("get_default_browser_status", { name: win.bottleName })
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        ColumnLayout {
            Layout.preferredWidth: 370
            Layout.fillHeight: true
            spacing: 12

            Text {
                text: "將 Windows 網頁連結全部交給 Linux 瀏覽器開啟"
                font.family: Theme.sansFont
                font.pixelSize: 16
                font.weight: Font.Bold
                color: Theme.text
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Text {
                text: "右側直接嵌入了 Windows 的「NTSeamlessBrowser」預設應用程式頁面。\n請在右側最上方點一下「設為預設值 (Set default)」，精靈偵測生效後會自動完成收尾。"
                font.family: Theme.sansFont
                font.pixelSize: 13
                color: Theme.muted
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: stepCol.implicitHeight + 28
                color: Theme.raised
                radius: 8
                ColumnLayout {
                    id: stepCol
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10
                    Text { text: win.step1Text; font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.text; wrapMode: Text.Wrap; Layout.fillWidth: true }
                    Text { text: win.step2Text; font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.text; wrapMode: Text.Wrap; Layout.fillWidth: true }
                    Text { text: win.step3Text; font.family: Theme.sansFont; font.pixelSize: 13; color: win.finished ? Theme.accent : Theme.text; wrapMode: Text.Wrap; Layout.fillWidth: true }
                    Text { text: win.curText; font.family: Theme.monoFont; font.pixelSize: 12; color: Theme.muted; wrapMode: Text.Wrap; Layout.fillWidth: true }
                }
            }
            Item { Layout.fillHeight: true }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                StyledButton { text: "重新嵌入"; onClicked: win.startWizard() }
                StyledButton {
                    text: "測試開啟網頁"
                    enabled: win.finished
                    onClicked: Backend.call("test_browser_handoff", {
                        name: win.bottleName, url: "https://github.com/PenguinTruck",
                        gpu: win.gpu, use_shm: win.useShm, use_vsock_video: win.useVsockVideo,
                        cursor_park: win.cursorPark, rdp_transport: win.rdpTransport
                    })
                }
                StyledButton { text: "關閉"; kind: "primary"; onClicked: win.close() }
            }
        }

        Rectangle {
            id: embedRect
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "#16181a"
            border.color: Theme.edge
            border.width: 1
            radius: 6
            onXChanged: win.syncEmbedArea()
            onYChanged: win.syncEmbedArea()
            onWidthChanged: win.syncEmbedArea()
            onHeightChanged: win.syncEmbedArea()
            Text {
                anchors.centerIn: parent
                visible: !RailEmbed.bound
                text: "正在載入 Windows 預設應用程式設定頁…"
                font.family: Theme.sansFont
                font.pixelSize: 14
                color: Theme.muted
            }
        }
    }
}
