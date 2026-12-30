import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ScrollView {
    id: scroll
    property var bottle: null
    property var audioStatus: ({})
    property bool busy: false
    property string gpu: "nvidia"

    property bool useShm: true
    property bool useVsockVideo: true
    property string cursorPark: "monitor"
    property string rdpTransport: "auto"

    signal switchRunnerClicked()
    signal stopWineClicked()
    signal launchAppClicked(string exe, string args)
    signal reconnectRailClicked()
    signal maxFpsApplied(int maxFps)
    signal browserWizardClicked()
    signal browserTestClicked()
    signal audioApplyClicked(string engine, int hdaSlots, string hdaBackend, string hdaTarget, string backend, string micMode, int latencyMs)
    signal audioAuthRtClicked()
    signal audioStopClicked()

    contentWidth: availableWidth
    clip: true
    Component.onCompleted: {
        if (contentItem && contentItem.hasOwnProperty("boundsBehavior")) {
            contentItem.boundsBehavior = Flickable.StopAtBounds
            contentItem.boundsMovement = Flickable.StopAtBounds
            contentItem.flickDeceleration = 8000
            contentItem.flickableDirection = Flickable.VerticalFlick
        }
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(ev) {
            var fl = scroll.contentItem
            if (!fl || fl.contentHeight <= fl.height) { ev.accepted = false; return }
            var dy = ev.pixelDelta.y !== 0 ? ev.pixelDelta.y : (ev.angleDelta.y / 120.0) * 64
            var maxY = Math.max(0, fl.contentHeight - fl.height)
            fl.contentY = Math.max(0, Math.min(maxY, fl.contentY - dy))
            ev.accepted = true
        }
    }
    function scrollToBottom() {
        if (ScrollBar.vertical) ScrollBar.vertical.position = 1.0 - ScrollBar.vertical.size
    }

    readonly property bool isRun: bottle !== null && bottle.state === "running"
    readonly property bool isWineMode: bottle !== null && bottle.runner === "wine"
    readonly property bool canLaunch: !busy && bottle !== null && (isRun || (isWineMode && bottle.state !== "hibernated"))

    readonly property var winApps: [
        { name: "檔案總管", icon: "folder", exe: "C:\\Windows\\explorer.exe", arg: "C:\\Users\\dev" },
        { name: "記事本", icon: "note", exe: "C:\\Windows\\System32\\notepad.exe", arg: "" },
        { name: "小畫家", icon: "brush", exe: "C:\\Windows\\System32\\mspaint.exe", arg: "" },
        { name: "命令提示字元", icon: "prompt", exe: "C:\\Windows\\System32\\cmd.exe", arg: "" },
        { name: "PowerShell", icon: "shell", exe: "C:\\Windows\\System32\\WindowsPowerShell\\v1.0\\powershell.exe", arg: "" }
    ]

    readonly property var gpuApps: [
        { name: "Vulkan", icon: "triangle", exe: "C:\\nt-seamless\\vk-demo.exe", arg: "" },
        { name: "Direct3D 11", icon: "cube", exe: "C:\\nt-seamless\\d3d11-demo.exe", arg: "" },
        { name: "OpenGL", icon: "globe", exe: "C:\\nt-seamless\\gl-demo.exe", arg: "" }
    ]

    property string _lastAudioPrefSig: ""
    property var hdaTargetModel: [
        { label: "跟隨系統預設（自動接系統音效 / DSP 輸出）", value: "auto" },
        { label: "直連實體硬體（繞過系統混音與 DSP・最低延遲）", value: "physical" }
    ]
    readonly property string selectedAudioEngine: (cbAudioEngine.currentIndex >= 0 && cbAudioEngine.currentIndex < cbAudioEngine.model.length)
                                                  ? cbAudioEngine.model[cbAudioEngine.currentIndex].value
                                                  : "ivshmem"

    function rebuildTargetModel(st) {
        var defSink = st.default_sink || ""
        var list = [
            { label: defSink ? ("跟隨系統預設（目前：" + defSink + "）") : "跟隨系統預設（自動接系統音效 / DSP 輸出）", value: "auto" },
            { label: "直連實體硬體（繞過系統混音與 DSP・最低延遲）", value: "physical" }
        ]
        var sinks = st.sinks || []
        for (var i = 0; i < sinks.length; i++) {
            list.push({ label: sinks[i].label || sinks[i].name, value: sinks[i].name })
        }
        return list
    }

    function syncAudioCombos() {
        var st = scroll.audioStatus || {}
        var bname = scroll.bottle ? scroll.bottle.name : ""
        var engVal = st.pref_engine || "ivshmem"
        var slotsVal = st.pref_hda_slots !== undefined ? Number(st.pref_hda_slots) : 1
        var hbkVal = st.pref_hda_backend || "pulse"
        var htgtVal = st.pref_hda_target || "auto"
        var bkVal = st.pref_backend || "auto"
        var micVal = st.pref_mic_mode || "auto"
        var latVal = st.pref_latency_ms !== undefined ? st.pref_latency_ms : 0
        var sinks = st.sinks || []
        var sinkKey = (st.default_sink || "") + ":" + sinks.length
        var sig = bname + "|" + engVal + "|" + slotsVal + "|" + hbkVal + "|" + htgtVal + "|" + bkVal + "|" + micVal + "|" + latVal + "|" + sinkKey
        if (sig === scroll._lastAudioPrefSig) return
        var prevUserTarget = (cbHdaTarget.currentIndex >= 0 && cbHdaTarget.currentIndex < scroll.hdaTargetModel.length)
                             ? scroll.hdaTargetModel[cbHdaTarget.currentIndex].value : htgtVal
        var isOnlySinkRefresh = scroll._lastAudioPrefSig.length > 0 &&
                                scroll._lastAudioPrefSig.split("|").slice(0, 8).join("|") === sig.split("|").slice(0, 8).join("|")
        scroll._lastAudioPrefSig = sig

        scroll.hdaTargetModel = rebuildTargetModel(st)
        var targetToSelect = isOnlySinkRefresh ? prevUserTarget : htgtVal
        var foundT = 0
        for (var t = 0; t < scroll.hdaTargetModel.length; t++) {
            if (scroll.hdaTargetModel[t].value === targetToSelect) { foundT = t; break }
        }
        cbHdaTarget.currentIndex = foundT
        if (isOnlySinkRefresh) return

        for (var e = 0; e < cbAudioEngine.model.length; e++) {
            if (cbAudioEngine.model[e].value === engVal) { cbAudioEngine.currentIndex = e; break }
        }
        for (var hb = 0; hb < cbHdaBackend.model.length; hb++) {
            if (cbHdaBackend.model[hb].value === hbkVal) { cbHdaBackend.currentIndex = hb; break }
        }
        for (var s = 0; s < cbHdaSlots.model.length; s++) {
            if (cbHdaSlots.model[s].value === slotsVal) { cbHdaSlots.currentIndex = s; break }
        }
        for (var i = 0; i < cbAudioBackend.model.length; i++) {
            if (cbAudioBackend.model[i].value === bkVal) { cbAudioBackend.currentIndex = i; break }
        }
        for (var j = 0; j < cbAudioMic.model.length; j++) {
            if (cbAudioMic.model[j].value === micVal) { cbAudioMic.currentIndex = j; break }
        }
        for (var k = 0; k < cbAudioLatency.model.length; k++) {
            if (cbAudioLatency.model[k].value === latVal) { cbAudioLatency.currentIndex = k; break }
        }
    }

    onAudioStatusChanged: syncAudioCombos()
    onBottleChanged: syncAudioCombos()

    Item {
        width: scroll.availableWidth
        implicitHeight: body.implicitHeight + 44

        ColumnLayout {
            id: body
            x: 24
            y: 20
            width: Math.max(0, parent.width - 48)
            spacing: 10

            // Runner switcher card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: runnerRow.implicitHeight + 24
                color: Theme.raised
                radius: 8

                RowLayout {
                    id: runnerRow
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: scroll.isWineMode ? "執行引擎：Wine（直連核心 ntfs3・零轉換）" : "執行引擎：RealNT（KVM 虛擬機・RAIL 無縫投射）"
                            font.family: Theme.sansFont
                            font.pixelSize: 14
                            font.weight: Font.Bold
                            color: Theme.text
                        }
                        Text {
                            text: scroll.isWineMode
                                  ? "直接共用 Bottle 的 Program Files 與使用者檔案；結束後登錄檔變更會排入 RealNT 開機自動重播。"
                                  : "完整 Windows 11 核心相容性，支援反作弊、IVSHMEM 零拷貝畫面與低延遲音訊。"
                            font.family: Theme.sansFont
                            font.pixelSize: 12
                            color: Theme.muted
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }
                    }

                    StyledButton {
                        visible: scroll.bottle !== null && Boolean(scroll.bottle.wine_active)
                        text: "結束 Wine"
                        enabled: !scroll.busy
                        onClicked: scroll.stopWineClicked()
                    }
                    StyledButton {
                        text: scroll.isWineMode ? "切回 RealNT" : "切換引擎 (Wine)"
                        enabled: !scroll.busy && scroll.bottle !== null && (!scroll.isRun || scroll.isWineMode)
                        onClicked: scroll.switchRunnerClicked()
                    }
                }
            }

            // Hint
            Text {
                visible: !scroll.canLaunch && scroll.bottle !== null
                text: scroll.bottle && scroll.bottle.state === "hibernated"
                      ? "這個 Bottle 正在休眠中，請先按上方「喚醒」再啟動程式。"
                      : "請先開機（或切換至 Wine 模式）才能啟動 Windows 程式。"
                font.family: Theme.sansFont
                font.pixelSize: 13
                color: Theme.muted
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            // Windows 程式
            Text {
                text: "Windows 程式"
                font.family: Theme.sansFont
                font.pixelSize: 15
                font.weight: Font.Bold
                color: Theme.text
                Layout.topMargin: 6
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: 8
                rowSpacing: 8
                Repeater {
                    model: scroll.winApps
                    StyledButton {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        kind: "tile"
                        iconName: modelData.icon
                        iconSize: 20
                        text: modelData.name
                        tip: modelData.exe
                        enabled: scroll.canLaunch
                        onClicked: scroll.launchAppClicked(modelData.exe, modelData.arg)
                    }
                }
            }

            // GPU 測試
            Text {
                text: "GPU 測試"
                font.family: Theme.sansFont
                font.pixelSize: 15
                font.weight: Font.Bold
                color: Theme.text
                Layout.topMargin: 10
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: 8
                rowSpacing: 8
                Repeater {
                    model: scroll.gpuApps
                    StyledButton {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        kind: "tile"
                        iconName: modelData.icon
                        iconSize: 20
                        text: modelData.name
                        tip: modelData.exe
                        enabled: scroll.canLaunch
                        onClicked: scroll.launchAppClicked(modelData.exe, modelData.arg)
                    }
                }
                Item {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 1
                }
            }

            // 其他程式
            Rectangle { Layout.fillWidth: true; Layout.topMargin: 10; height: 1; color: Theme.line }
            Text { text: "其他程式"; font.family: Theme.sansFont; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.text; Layout.topMargin: 4 }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                StyledTextField {
                    id: edApp
                    Layout.fillWidth: true
                    Layout.preferredWidth: 360
                    mono: true
                    text: "C:\\Windows\\explorer.exe"
                    placeholderText: "C:\\Games\\MyGame.exe"
                    enabled: scroll.canLaunch
                    onAccepted: scroll.launchAppClicked(edApp.text.trim(), edArgs.text.trim())
                }
                StyledTextField {
                    id: edArgs
                    Layout.fillWidth: true
                    Layout.preferredWidth: 220
                    placeholderText: "參數（選填）"
                    enabled: scroll.canLaunch
                    onAccepted: scroll.launchAppClicked(edApp.text.trim(), edArgs.text.trim())
                }
                StyledButton {
                    text: "啟動"
                    kind: "primary"
                    enabled: scroll.canLaunch
                    onClicked: scroll.launchAppClicked(edApp.text.trim(), edArgs.text.trim())
                }
            }

            // 畫面傳輸
            Rectangle { Layout.fillWidth: true; Layout.topMargin: 10; height: 1; color: Theme.line }
            Text { text: "畫面傳輸"; font.family: Theme.sansFont; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.text; Layout.topMargin: 4 }
            Text { text: "下次啟動程式時套用。"; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted }
            RowLayout {
                spacing: 24
                StyledCheckBox {
                    text: "使用共享記憶體 (IVSHMEM)"
                    tip: "零拷貝，對應 --shm；關閉時改用 RDPGFX"
                    checked: scroll.useShm
                    onToggled: scroll.useShm = checked
                }
                StyledCheckBox {
                    text: "允許 VSOCK 影像備援"
                    tip: "關閉時加上 --no-vsock-video"
                    checked: scroll.useVsockVideo
                    onToggled: scroll.useVsockVideo = checked
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text { text: "活躍幀率上限"; font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.muted }
                StyledComboBox {
                    id: cbMaxFps
                    Layout.fillWidth: false
                    Layout.maximumWidth: 560
                    textRole: "label"
                    readonly property var fpsModel: [
                        { label: "不限（原生・閒置自動降頻至 3 FPS）", value: 0 },
                        { label: "60 FPS（均衡）", value: 60 },
                        { label: "30 FPS（省電）", value: 30 },
                        { label: "15 FPS（強效省電）", value: 15 },
                        { label: "3 FPS（極致省電掛機・不影響鍵鼠輸入）", value: 3 }
                    ]
                    model: fpsModel
                    currentIndex: {
                        var want = (scroll.bottle && scroll.bottle.shm_max_fps !== undefined) ? Number(scroll.bottle.shm_max_fps) : 0
                        for (var i = 0; i < fpsModel.length; i++) {
                            if (fpsModel[i].value === want) return i
                        }
                        return 0
                    }
                    onActivated: {
                        if (scroll.bottle) scroll.maxFpsApplied(fpsModel[currentIndex].value)
                    }
                }
                Text {
                    text: "（即時生效，免重連）"
                    font.family: Theme.sansFont
                    font.pixelSize: 12
                    color: Theme.muted
                }
                Item { Layout.fillWidth: true }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text { text: "游標停放模式"; font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.muted }
                StyledComboBox {
                    id: cbCursorPark
                    Layout.fillWidth: false
                    Layout.maximumWidth: 560
                    textRole: "label"
                    model: [
                        { label: "虛擬停車螢幕 200×200（預設・零疊層・反作弊安全）", value: "monitor" },
                        { label: "1×1 隱形攔截窗（Windows 顯示設定無多餘螢幕）", value: "window" },
                        { label: "關閉（原生 RDP・最純淨降級）", value: "none" }
                    ]
                    onActivated: scroll.cursorPark = model[currentIndex].value
                }
                Item { Layout.fillWidth: true }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text { text: "連線模式"; font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.muted }
                StyledComboBox {
                    id: cbTransport
                    Layout.fillWidth: false
                    Layout.maximumWidth: 560
                    textRole: "label"
                    model: [
                        { label: "自動（優先 RAIL AF_VSOCK 本機轉發，無則降級 TCP RDP）", value: "auto" },
                        { label: "RAIL 模式（AF_VSOCK 共享通道轉 Win 127.0.0.1・不過網卡）", value: "vsock" },
                        { label: "RDP 模式（傳統 TCP 直連 VM IP:3389・純淨降級）", value: "tcp" }
                    ]
                    onActivated: scroll.rdpTransport = model[currentIndex].value
                }
                StyledButton {
                    text: "套用並重連"
                    tip: "以目前畫面傳輸設定無縫重連 RAIL（保留已開啟的 Windows 視窗）"
                    enabled: !scroll.busy && scroll.isRun
                    onClicked: scroll.reconnectRailClicked()
                }
                Item { Layout.fillWidth: true }
            }

            // Linux 瀏覽器整合
            Rectangle { Layout.fillWidth: true; Layout.topMargin: 10; height: 1; color: Theme.line }
            Text { text: "Linux 瀏覽器整合 (URL 轉送)"; font.family: Theme.sansFont; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.text; Layout.topMargin: 4 }
            Text {
                text: "讓 Windows 內所有 http/https/mailto 連結透過 AF_VSOCK 直接由 Linux 預設瀏覽器開啟。"
                font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted; wrapMode: Text.Wrap; Layout.fillWidth: true
            }
            RowLayout {
                spacing: 8
                StyledButton {
                    text: "一鍵設定預設瀏覽器（引導精靈）"
                    enabled: !scroll.busy && scroll.isRun
                    onClicked: scroll.browserWizardClicked()
                }
                StyledButton {
                    text: "測試開啟連結"
                    enabled: !scroll.busy && scroll.isRun
                    onClicked: scroll.browserTestClicked()
                }
            }

            // 低延遲音訊同步 (nt-hda v2 / IVSHMEM v1)
            Rectangle { Layout.fillWidth: true; Layout.topMargin: 10; height: 1; color: Theme.line }
            Text { text: "低延遲音訊同步"; font.family: Theme.sansFont; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.text; Layout.topMargin: 4 }
            Text {
                text: "支援 v2 原生虛擬 Intel HDA（Word-Clock 鎖頻・低延遲・Bit-Perfect 0 重採樣・微軟內建 hdaudio.sys 熱插拔）與 v1 IVSHMEM 環形緩衝。"
                font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted; wrapMode: Text.Wrap; Layout.fillWidth: true
            }
            Text {
                id: lblAudioStatus
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.family: Theme.sansFont
                font.pixelSize: 13
                color: {
                    var st = scroll.audioStatus || {}
                    if (st.host_alive && (st.rt_enabled || st.mode === "hda")) return Theme.accent
                    if (st.host_alive && !st.rt_enabled) return Theme.warn
                    return Theme.muted
                }
                text: {
                    var st = scroll.audioStatus || {}
                    if (!st.host_alive) {
                        var canRt = st.can_rt !== false
                        return "音訊狀態：尚未啟動" + (canRt ? "（系統已授權 SCHED_FIFO RT）" : "（未授權 RT，建議先授權以降低延遲）")
                    }
                    if (st.mode === "hda") {
                        var qf = st.quantum_frames ? (st.quantum_frames + "f / ") : ""
                        var hlat = st.est_play_latency_ms !== undefined ? (Number(st.est_play_latency_ms).toFixed(1) + " ms") : "-"
                        var hrate = st.host_rate ? (st.host_rate + " Hz") : "48000 Hz"
                        var hrt = st.rt_enabled ? ("RT FIFO " + (st.rt_prio || 50)) : "Word-Clock"
                        var hslots = (st.slots || 1) + " 通道"
                        var htgt = st.target_sink ? (" → " + st.target_sink) : ""
                        var hag = st.agent_alive ? "Windows hdaudio.sys 已就緒" : "等待 Windows 辨識"
                        return "音訊狀態：運作中 · " + (st.backend || "nt-hda") + htgt + " · " + hrate + " (" + qf + hlat + ") · " + hrt + " · " + hslots + " · " + hag
                    }
                    var rtTxt = st.rt_enabled ? ("RT FIFO " + (st.rt_prio || 50)) : "一般排程 (未啟用 RT)"
                    var lat = st.est_play_latency_ms !== undefined ? (Number(st.est_play_latency_ms).toFixed(1) + " ms") : "-"
                    var bk = st.backend || st.pref_backend || "auto"
                    var rate = st.host_rate ? (st.host_rate + " Hz") : ""
                    var ag = st.agent_alive ? "Windows 已連線" : "等待 Windows 連線"
                    return "音訊狀態：運作中 · " + bk + " " + rate + " · " + rtTxt + " · 預估延遲 " + lat + " · " + ag
                           + " (xrun: U=" + (st.underruns || 0) + " O=" + (st.overruns || 0) + ")"
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "音訊引擎"; font.family: Theme.sansFont; font.pixelSize: 14; color: Theme.text; Layout.preferredWidth: 84 }
                    StyledComboBox {
                        id: cbAudioEngine
                        Layout.fillWidth: false
                        Layout.maximumWidth: 560
                        textRole: "label"
                        model: [
                            { label: "nt-hda v2（原生 Intel HDA・低延遲・Bit-Perfect・免驅動熱插拔）", value: "hda" },
                            { label: "nt-audio v1（IVSHMEM WASAPI 環形緩衝・相容備援）", value: "ivshmem" }
                        ]
                    }
                    Item { Layout.fillWidth: true }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    visible: scroll.selectedAudioEngine === "hda"
                    Text { text: "HDA 後端"; font.family: Theme.sansFont; font.pixelSize: 14; color: Theme.text; Layout.preferredWidth: 84 }
                    StyledComboBox {
                        id: cbHdaBackend
                        Layout.fillWidth: false
                        Layout.maximumWidth: 560
                        textRole: "label"
                        model: [
                            { label: "PipeWire-Pulse（走系統混音器・自動跟隨系統音量與音效路由）", value: "pulse" },
                            { label: "PipeWire-JACK（Word-Clock 鎖頻・最低延遲・可指定輸出裝置）", value: "jack" }
                        ]
                    }
                    Item { Layout.fillWidth: true }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    visible: scroll.selectedAudioEngine === "hda"
                    Text { text: "輸出目標"; font.family: Theme.sansFont; font.pixelSize: 14; color: Theme.text; Layout.preferredWidth: 84 }
                    StyledComboBox {
                        id: cbHdaTarget
                        Layout.fillWidth: false
                        Layout.maximumWidth: 560
                        textRole: "label"
                        model: scroll.hdaTargetModel
                    }
                    Item { Layout.fillWidth: true }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    visible: scroll.selectedAudioEngine === "hda"
                    Text { text: "通道組態"; font.family: Theme.sansFont; font.pixelSize: 14; color: Theme.text; Layout.preferredWidth: 84 }
                    StyledComboBox {
                        id: cbHdaSlots
                        Layout.fillWidth: false
                        Layout.maximumWidth: 560
                        textRole: "label"
                        model: [
                            { label: "標準單卡（1 輸出 + 1 麥克風・最簡潔）", value: 1 },
                            { label: "14+1 多通道池（15 獨立輸出 + 1 麥克風・Per-App 路由）", value: 15 }
                        ]
                    }
                    Item { Layout.fillWidth: true }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    visible: scroll.selectedAudioEngine !== "hda"
                    Text { text: "輸出後端"; font.family: Theme.sansFont; font.pixelSize: 14; color: Theme.text; Layout.preferredWidth: 84 }
                    StyledComboBox {
                        id: cbAudioBackend
                        Layout.fillWidth: false
                        Layout.maximumWidth: 560
                        textRole: "label"
                        model: [
                            { label: "自動偵測（PipeWire / Pulse / JACK / ALSA）", value: "auto" },
                            { label: "JACK RT（超低延遲直連 jackd）", value: "jack" },
                            { label: "PulseAudio（走系統混音器與預設輸出）", value: "pulse" },
                            { label: "PipeWire（原生低延遲）", value: "pipewire" },
                            { label: "ALSA（直接硬體輸出）", value: "alsa" }
                        ]
                    }
                    Item { Layout.fillWidth: true }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    visible: scroll.selectedAudioEngine !== "hda"
                    Text { text: "麥克風模式"; font.family: Theme.sansFont; font.pixelSize: 14; color: Theme.text; Layout.preferredWidth: 84 }
                    StyledComboBox {
                        id: cbAudioMic
                        Layout.fillWidth: false
                        Layout.maximumWidth: 560
                        textRole: "label"
                        model: [
                            { label: "自動（有虛擬線走 IVSHMEM，否則走 RDP AUDIN）", value: "auto" },
                            { label: "IVSHMEM 虛擬線（超低延遲，需 VB-Cable）", value: "shm-vcable" },
                            { label: "RDP AUDIN（免驅動・反作弊安全降級）", value: "rdp-audin" },
                            { label: "僅播放（關閉麥克風）", value: "off" }
                        ]
                    }
                    Item { Layout.fillWidth: true }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    visible: scroll.selectedAudioEngine !== "hda"
                    Text { text: "緩衝延遲"; font.family: Theme.sansFont; font.pixelSize: 14; color: Theme.text; Layout.preferredWidth: 84 }
                    StyledComboBox {
                        id: cbAudioLatency
                        Layout.fillWidth: false
                        Layout.maximumWidth: 560
                        textRole: "label"
                        model: [
                            { label: "自動（RT 低延遲・8 ms 緩衝）", value: 0 },
                            { label: "極低延遲（4 ms 緩衝・建議開啟 RT）", value: 4 },
                            { label: "低延遲（6 ms 緩衝）", value: 6 },
                            { label: "平衡（10 ms 緩衝）", value: 10 },
                            { label: "穩定（20 ms 緩衝・抗高負載）", value: 20 }
                        ]
                    }
                    Item { Layout.fillWidth: true }
                }
            }
            RowLayout {
                spacing: 8
                Layout.topMargin: 4
                StyledButton {
                    text: scroll.selectedAudioEngine === "hda" ? "熱插拔 / 套用 nt-hda" : "啟動 / 套用音訊"
                    kind: "primary"
                    enabled: !scroll.busy && scroll.isRun
                    onClicked: scroll.audioApplyClicked(
                        cbAudioEngine.model[cbAudioEngine.currentIndex].value,
                        cbHdaSlots.model[cbHdaSlots.currentIndex].value,
                        cbHdaBackend.model[cbHdaBackend.currentIndex].value,
                        scroll.hdaTargetModel[cbHdaTarget.currentIndex >= 0 ? cbHdaTarget.currentIndex : 0].value,
                        cbAudioBackend.model[cbAudioBackend.currentIndex].value,
                        cbAudioMic.model[cbAudioMic.currentIndex].value,
                        cbAudioLatency.model[cbAudioLatency.currentIndex].value
                    )
                }
                StyledButton {
                    text: (scroll.audioStatus && scroll.audioStatus.rt_enabled) ? "RT 已授權" : "授權 RT 即時排程"
                    kind: (scroll.audioStatus && !scroll.audioStatus.can_rt && !scroll.audioStatus.rt_enabled) ? "danger" : "normal"
                    tip: "透過系統授權 (pkexec) 設定 /etc/security/limits.d 與 CAP_SYS_NICE，啟用 SCHED_FIFO 即時音訊排程"
                    enabled: !scroll.busy
                    onClicked: scroll.audioAuthRtClicked()
                }
                StyledButton {
                    text: (scroll.audioStatus && scroll.audioStatus.mode === "hda" && scroll.audioStatus.host_alive) ? "熱拔除 / 停止音訊" : "停止音訊"
                    enabled: !scroll.busy && scroll.audioStatus && Boolean(scroll.audioStatus.host_alive)
                    onClicked: scroll.audioStopClicked()
                }
            }
        }
    }
}
