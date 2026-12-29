import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ScrollView {
    id: scroll
    property var bottle: null
    property bool busy: false
    property bool autoMountLive: true

    signal openFolderClicked(string path)
    signal unmountClicked()
    signal mountLiveClicked(string accessMode)
    signal mountOfflineClicked(string backend, bool readonly, bool no2c)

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

    readonly property bool isMounted: bottle !== null && Boolean(bottle.mountpoint)
    readonly property bool isRun: bottle !== null && bottle.state === "running"
    readonly property bool isOff: bottle !== null && (bottle.state === "shut off" || bottle.state === "no-vm")

    Item {
        width: scroll.availableWidth
        implicitHeight: body.implicitHeight + 44

        ColumnLayout {
            id: body
            x: 24
            y: 20
            width: Math.min(parent.width - 48, 900)
            spacing: 12

            // Mount status card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: cardRow.implicitHeight + 28
                color: Theme.raised
                radius: 8

                RowLayout {
                    id: cardRow
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Text {
                            text: {
                                if (!scroll.isMounted) return "C:\\ 尚未掛載"
                                if (scroll.bottle.mount_kind === "live") return "已掛載 (Live nt-fs)"
                                return "已掛載 (離線 " + scroll.bottle.mount_kind + ")"
                            }
                            font.family: Theme.sansFont
                            font.pixelSize: 14
                            font.weight: Font.Bold
                            color: scroll.isMounted ? Theme.accent : Theme.text
                        }
                        Text {
                            text: scroll.isMounted ? scroll.bottle.mountpoint : "掛載後可直接從 Dolphin 或終端機讀寫 Windows 的 C:\\"
                            font.family: scroll.isMounted ? Theme.monoFont : Theme.sansFont
                            font.pixelSize: 12
                            color: Theme.muted
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                        Text {
                            visible: scroll.bottle !== null && Boolean(scroll.bottle.live_fs_status)
                            text: scroll.bottle ? scroll.bottle.live_fs_status : ""
                            font.family: Theme.sansFont
                            font.pixelSize: 12
                            color: Theme.muted
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }
                    }

                    StyledButton {
                        text: "開啟資料夾"
                        kind: "primary"
                        enabled: scroll.isMounted
                        onClicked: scroll.openFolderClicked(scroll.bottle.mountpoint)
                    }
                    StyledButton {
                        text: "卸載"
                        enabled: !scroll.busy && scroll.isMounted
                        onClicked: scroll.unmountClicked()
                    }
                }
            }

            // Live section
            Text { text: "Windows 執行中"; font.family: Theme.sansFont; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.text; Layout.topMargin: 8 }
            Text {
                text: "透過 VSOCK 讀寫執行中的 C:\\。休眠後仍可寫入，變更會排入佇列。"
                font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted; wrapMode: Text.Wrap; Layout.fillWidth: true
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                Text { text: "存取權限"; font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.muted }
                StyledComboBox {
                    id: cbAccess
                    Layout.preferredWidth: 320
                    textRole: "label"
                    model: [
                        { label: "一般使用者，遵守 UAC 和 ACL", value: "user" },
                        { label: "系統管理員，保留 TrustedInstaller 保護", value: "admin" },
                        { label: "SYSTEM，最高權限", value: "system" }
                    ]
                }
                StyledCheckBox {
                    text: "開機後自動掛載"
                    checked: scroll.autoMountLive
                    onToggled: scroll.autoMountLive = checked
                }
            }
            RowLayout {
                spacing: 12
                StyledButton {
                    text: scroll.isMounted && scroll.bottle.mount_kind === "live" ? "重新掛載 C:\\" : "掛載 C:\\"
                    tip: "同時更新並重新啟動 nt-fs-agent"
                    enabled: !scroll.busy && scroll.isRun
                    onClicked: scroll.mountLiveClicked(cbAccess.model[cbAccess.currentIndex].value)
                }
                Text {
                    visible: !scroll.isRun
                    text: "Windows 執行中才可使用 Live 掛載。"
                    font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted
                }
            }

            // Offline section
            Rectangle { Layout.fillWidth: true; Layout.topMargin: 10; height: 1; color: Theme.line }
            Text { text: "Windows 關機時"; font.family: Theme.sansFont; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.text; Layout.topMargin: 4 }
            Text {
                text: "直接掛載磁碟映像，速度最快，可以給 Wine 讀寫。"
                font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted; wrapMode: Text.Wrap; Layout.fillWidth: true
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                Text { text: "掛載方式"; font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.muted }
                StyledComboBox {
                    id: cbOffBackend
                    Layout.preferredWidth: 230
                    textRole: "label"
                    model: [
                        { label: "自動，優先使用 ntfs3", value: "auto" },
                        { label: "ntfs3，核心驅動", value: "ntfs3" },
                        { label: "FUSE，不需要提權", value: "disk" }
                    ]
                }
                StyledCheckBox { id: chkOffRo; text: "唯讀" }
                StyledCheckBox { id: chkOffNo2c; text: "跳過 C:\\Windows 變更審核"; tip: "對應 --no-2c" }
            }
            RowLayout {
                spacing: 12
                StyledButton {
                    text: "離線掛載 C:\\"
                    enabled: !scroll.busy && scroll.isOff && !scroll.isMounted
                    onClicked: scroll.mountOfflineClicked(cbOffBackend.model[cbOffBackend.currentIndex].value, chkOffRo.checked, chkOffNo2c.checked)
                }
                Text {
                    visible: !scroll.isOff
                    text: "請先完全關機再進行離線掛載。"
                    font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted
                }
            }
        }
    }
}
