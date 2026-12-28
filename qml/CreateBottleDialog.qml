import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Dialog {
    id: root
    property var parentCandidates: []
    signal createSubmitted(var payload)

    modal: true
    anchors.centerIn: parent
    width: 560
    padding: 22

    background: Rectangle {
        color: Theme.raised
        border.color: Theme.edge
        border.width: 1
        radius: 8
    }

    contentItem: ColumnLayout {
        spacing: 10

        Text {
            text: "新建 Bottle"
            font.family: Theme.sansFont
            font.pixelSize: 18
            font.weight: Font.Bold
            color: Theme.text
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 16
            rowSpacing: 8

            Text { text: "名稱"; font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.text }
            StyledTextField {
                id: edName
                Layout.fillWidth: true
                placeholderText: "例如 game1、office"
            }

            Text { text: "建立在"; font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.text }
            StyledComboBox {
                id: cbParent
                Layout.fillWidth: true
                textRole: "label"
                model: root.parentCandidates
            }
        }

        Text {
            text: "父層本身不會被改動。以 dev1 為父層時，裡面裝好的 agent 會一併繼承。"
            font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted; wrapMode: Text.Wrap; Layout.fillWidth: true
        }

        Rectangle { Layout.fillWidth: true; Layout.topMargin: 4; height: 1; color: Theme.line }
        Text { text: "資源"; font.family: Theme.sansFont; font.pixelSize: 14; font.weight: Font.Bold; color: Theme.text }
        GridLayout {
            columns: 2
            columnSpacing: 16
            rowSpacing: 8

            Text { text: "vCPU"; font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.text }
            StyledSpinBox { id: spVcpu; from: 1; to: 32; stepSize: 1; value: 4 }

            Text { text: "記憶體上限"; font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.text }
            StyledSpinBox { id: spMaxRam; from: 2048; to: 32768; stepSize: 1024; value: 8192; suffix: " MB" }

            Text { text: "開機時記憶體"; font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.text }
            StyledSpinBox { id: spCurRam; from: 1280; to: 32768; stepSize: 512; value: 2048; suffix: " MB"; enabled: chkBalloon.checked }
        }

        Rectangle { Layout.fillWidth: true; Layout.topMargin: 4; height: 1; color: Theme.line }
        Text { text: "整合功能"; font.family: Theme.sansFont; font.pixelSize: 14; font.weight: Font.Bold; color: Theme.text }
        RowLayout {
            Layout.fillWidth: true
            StyledCheckBox { id: chkShmem; text: "共享記憶體畫面 (IVSHMEM)"; tip: "畫面、游標和輸入法零拷貝傳輸"; checked: true; Layout.fillWidth: true }
            StyledSpinBox { id: spShmem; from: 64; to: 512; stepSize: 64; value: 128; suffix: " MB"; enabled: chkShmem.checked }
        }
        StyledCheckBox { id: chkVsock; text: "VSOCK 通道"; tip: "Vulkan GPU、執行中掛載 C:\\ 和影像傳輸都需要它"; checked: true }
        StyledCheckBox { id: chkBalloon; text: "彈性記憶體 (Auto-Balloon)"; tip: "依 Windows 實際用量調整，使用 memfd shared"; checked: true }
        StyledCheckBox { id: chkNet; text: "網路 (VirtIO NAT)"; checked: true }
        StyledCheckBox { id: chkGatefs; text: "舊版 VirtIO-FS (nt_gatefs)，通常不需要"; checked: false }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 8
            spacing: 8
            Item { Layout.fillWidth: true }
            StyledButton { text: "取消"; onClicked: root.close() }
            StyledButton {
                text: "建立"
                kind: "primary"
                onClicked: {
                    var parentPath = (cbParent.model && cbParent.currentIndex >= 0 && cbParent.model[cbParent.currentIndex])
                                     ? cbParent.model[cbParent.currentIndex].path : ""
                    var payload = {
                        name: edName.text.trim(),
                        backing_path: parentPath,
                        vcpus: spVcpu.value,
                        max_ram_mb: spMaxRam.value,
                        cur_ram_mb: spCurRam.value,
                        enable_shmem: chkShmem.checked,
                        shmem_mb: spShmem.value,
                        enable_vsock: chkVsock.checked,
                        enable_balloon: chkBalloon.checked,
                        enable_net: chkNet.checked,
                        enable_gatefs: chkGatefs.checked
                    }
                    root.close()
                    root.createSubmitted(payload)
                }
            }
        }
    }
}
