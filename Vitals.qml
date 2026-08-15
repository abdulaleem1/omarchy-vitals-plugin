import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

Item {
    id: root

    property var bar
    property bool panelOpen: false
    property string scriptPath: Qt.resolvedUrl("vitals-data.sh").toString().replace("file://", "")

    property string cpuModel: "Loading system information…"
    property int cpuPercent: 0
    property string cpuTemperature: "--"
    property string cpuFrequency: "--"
    property int memoryPercent: 0
    property string memoryUsed: "--"
    property string memoryTotal: "--"
    property string swapUsed: "--"
    property string swapTotal: "--"
    property string networkDown: "--"
    property string networkUp: "--"
    property string networkInterface: "--"
    property string networkIp: "--"
    property string diskRead: "--"
    property string diskWrite: "--"
    property string diskDevice: "--"
    property int gpuPercent: 0
    property string gpuName: "Detecting graphics…"
    property int storagePercent: 0
    property string storageUsed: "--"
    property string storageTotal: "--"
    property string rootSource: "/"
    property string uptimeText: "--"
    property string updatedText: "waiting"

    readonly property bool opened: panelOpen
    readonly property color foreground: bar && bar.foreground ? bar.foreground : Color.foreground
    readonly property string fontFamily: bar && bar.fontFamily ? bar.fontFamily : Style.font.family
    readonly property real openPanelIndicatorWidth: implicitWidth
    readonly property real openPanelIndicatorHeight: implicitHeight

    implicitWidth: vitalsRow.implicitWidth + Style.space(14)
    implicitHeight: bar ? bar.barSize : Style.bar.sizeHorizontal

    function open() {
        panelOpen = true
    }

    function close() {
        panelOpen = false
    }

    function toggle() {
        panelOpen = !panelOpen
    }

    function closeForPopoutSwitch() {
        close()
    }

    function updateVitals(payload) {
        try {
            var v = JSON.parse(payload)
            cpuModel = v.cpuModel
            cpuPercent = v.cpuPercent
            cpuTemperature = v.cpuTemperature
            cpuFrequency = v.cpuFrequency
            memoryPercent = v.memoryPercent
            memoryUsed = v.memoryUsed
            memoryTotal = v.memoryTotal
            swapUsed = v.swapUsed
            swapTotal = v.swapTotal
            networkDown = v.networkDown
            networkUp = v.networkUp
            networkInterface = v.networkInterface
            networkIp = v.networkIp
            diskRead = v.diskRead
            diskWrite = v.diskWrite
            diskDevice = v.diskDevice
            gpuPercent = v.gpuPercent
            gpuName = v.gpuName
            storagePercent = v.storagePercent
            storageUsed = v.storageUsed
            storageTotal = v.storageTotal
            rootSource = v.rootSource
            uptimeText = v.uptime
            updatedText = "now"
        } catch (error) {
            updatedText = "unavailable"
        }
    }

    Process {
        id: sampler
        command: ["bash", root.scriptPath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.updateVitals(text)
        }
        onExited: restartTimer.start()
    }

    Timer {
        id: restartTimer
        interval: 2000
        repeat: false
        onTriggered: sampler.running = true
    }

    Row {
        id: vitalsRow
        anchors.centerIn: parent
        spacing: Style.space(8)

        Text {
            text: " " + root.cpuPercent + "%"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
        }

        Text {
            text: " " + root.memoryPercent + "%"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
        }

        Text {
            text: " " + root.storagePercent + "%"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggle()
    }

    PopupCard {
        id: popup
        anchorItem: root
        bar: root.bar
        owner: root
        open: root.panelOpen
        centerOnBar: false
        contentWidth: Style.space(620)
        contentHeight: Style.space(456)

        Column {
            anchors.fill: parent
            spacing: Style.space(10)

            Row {
                width: parent.width
                height: Style.space(54)

                Column {
                    width: parent.width - liveStatus.width
                    spacing: Style.space(3)

                    Text {
                        width: parent.width
                        text: root.cpuModel
                        color: Color.popups.text
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.title
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        text: "Up " + root.uptimeText + "  ·  Updated " + root.updatedText
                        color: Util.alpha(Color.popups.text, 0.52)
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.bodySmall
                    }
                }

                Text {
                    id: liveStatus
                    text: "●  LIVE · 2s"
                    color: Color.accent
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Grid {
                id: dashboard
                width: parent.width
                columns: 2
                spacing: Style.space(6)

                Repeater {
                    model: [
                        {
                            title: "CPU",
                            icon: "",
                            value: root.cpuPercent + "%",
                            detail: root.cpuTemperature + "  ·  " + root.cpuFrequency,
                            percent: root.cpuPercent
                        },
                        {
                            title: "MEMORY",
                            icon: "",
                            value: root.memoryPercent + "%",
                            detail: root.memoryUsed + " / " + root.memoryTotal + "  ·  SWP " + root.swapUsed + " / " + root.swapTotal,
                            percent: root.memoryPercent
                        },
                        {
                            title: "NETWORK",
                            icon: "󰖩",
                            value: "↓ " + root.networkDown + "    ↑ " + root.networkUp,
                            detail: root.networkInterface.toUpperCase() + "  ·  " + root.networkIp,
                            percent: 0
                        },
                        {
                            title: "DISK I/O",
                            icon: "󰋊",
                            value: "R " + root.diskRead + "  ·  W " + root.diskWrite,
                            detail: "Physical disk  ·  " + root.diskDevice,
                            percent: 0
                        },
                        {
                            title: "GPU",
                            icon: "󰢮",
                            value: root.gpuPercent + "% active",
                            detail: root.gpuName,
                            percent: root.gpuPercent
                        },
                        {
                            title: "STORAGE",
                            icon: "",
                            value: root.storagePercent + "% used",
                            detail: root.storageUsed + " / " + root.storageTotal + "  ·  " + root.rootSource,
                            percent: root.storagePercent
                        }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        width: (dashboard.width - dashboard.spacing) / 2
                        height: Style.space(112)
                        radius: Style.cornerRadius
                        color: Util.alpha(Color.popups.text, 0.055)
                        border.width: 1
                        border.color: Util.alpha(Color.popups.text, 0.08)

                        Column {
                            anchors.fill: parent
                            anchors.margins: Style.space(10)
                            spacing: Style.space(5)

                            Text {
                                text: modelData.icon + "  " + modelData.title
                                color: Color.accent
                                font.family: root.fontFamily
                                font.pixelSize: Style.font.bodySmall
                                font.weight: Font.DemiBold
                            }

                            Item { width: 1; height: Style.space(2) }

                            Text {
                                width: parent.width
                                text: modelData.value
                                color: Color.popups.text
                                font.family: root.fontFamily
                                font.pixelSize: Style.font.title
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: modelData.detail
                                color: Util.alpha(Color.popups.text, 0.46)
                                font.family: root.fontFamily
                                font.pixelSize: Style.font.caption
                                elide: Text.ElideRight
                            }

                            Item {
                                width: parent.width
                                height: Style.space(4)

                                Rectangle {
                                    anchors.fill: parent
                                    radius: height / 2
                                    color: Util.alpha(Color.popups.text, 0.12)
                                }

                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(100, modelData.percent)) / 100
                                    height: parent.height
                                    radius: height / 2
                                    color: Color.accent
                                    visible: modelData.percent > 0

                                    Behavior on width {
                                        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Text {
                width: parent.width
                text: "Click outside to close  ·  Live system data from procfs and sysfs"
                horizontalAlignment: Text.AlignHCenter
                color: Util.alpha(Color.popups.text, 0.36)
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
            }
        }
    }
}
