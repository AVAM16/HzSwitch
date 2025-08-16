import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents

PlasmoidItem {
    id: root

    // Set custom icon
    Plasmoid.icon: Qt.resolvedUrl("../fastcharge.svg")

    property bool kscreenError: false
    property int preferredScreenId: -1
    property int refreshRate: -1
    property int screenHeight: -1
    property int screenWidth: -1
    property string currentModeId: ""
    property string fastModeId: ""
    property int fastModeRefreshRate: -1
    property string slowModeId: ""
    property int slowModeRefreshRate: -1

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []

        onNewData: (cmd, data) => {
            const stdout = data["stdout"];
            const stderr = data["stderr"];

            console.log("Exec: " + cmd);
            if (stderr)
                console.log("ERROR: " + stderr);

            disconnectSource(cmd);

            if (cmd.includes("kscreen-doctor -j")) {
                if (!stderr && stdout) {
                    try {
                        const jsonData = JSON.parse(stdout);
                        var modes = [];
                        for (var si = 0; si < jsonData.outputs.length; ++si) {
                            var screen = jsonData.outputs[si];
                            if (screen.priority === 1) {
                                root.preferredScreenId = screen.id;
                                root.currentModeId = screen.currentModeId;
                                modes = screen.modes;
                                break;
                            }
                        }
                        for (var mi = 0; mi < modes.length; ++mi) {
                            var mode = modes[mi];
                            if (mode.id === root.currentModeId) {
                                root.refreshRate = Math.round(mode.refreshRate);
                                root.screenHeight = mode.size.height;
                                root.screenWidth = mode.size.width;
                                break;
                            }
                        }
                        var slowestRefreshRate = root.refreshRate;
                        var fastestRefreshRate = root.refreshRate;
                        var slowestRefreshRateId = root.currentModeId;
                        var fastestRefreshRateId = root.currentModeId;
                        for (var mi = 0; mi < modes.length; ++mi) {
                            var mode = modes[mi];
                            if (mode.size.height === root.screenHeight && mode.size.width === root.screenWidth) {
                                if (Math.round(mode.refreshRate) < slowestRefreshRate) {
                                    slowestRefreshRate = Math.round(mode.refreshRate);
                                    slowestRefreshRateId = mode.id;
                                }
                                if (Math.round(mode.refreshRate) > fastestRefreshRate) {
                                    fastestRefreshRate = Math.round(mode.refreshRate);
                                    fastestRefreshRateId = mode.id;
                                }
                            }
                        }
                        root.fastModeRefreshRate = fastestRefreshRate;
                        root.slowModeRefreshRate = slowestRefreshRate;
                        root.fastModeId = fastestRefreshRateId;
                        root.slowModeId = slowestRefreshRateId;
                    } catch (e) {
                        console.log("Error parsing JSON: " + e);
                        root.kscreenError = true;
                    }
                } else {
                    console.log("Warning: kscreen-doctor failed");
                    root.kscreenError = true;
                }
            }
        }

        function exec(cmd) {
            connectSource(cmd);
        }
    }

    function loadScreenSpecs() {
        executable.exec("kscreen-doctor -j");
    }

    function switchRefreshRate() {
        var newMode = "0";
        if (root.currentModeId === root.fastModeId) {
            newMode = root.slowModeId;
        } else if (root.currentModeId === root.slowModeId) {
            newMode = root.fastModeId;
        } else {
            newMode = root.fastModeId;
        }

        var command = "kscreen-doctor output." + root.preferredScreenId + ".mode." + newMode;
        executable.exec(command);
        root.currentModeId = newMode;
        if (root.currentModeId === root.fastModeId) {
            root.refreshRate = root.fastModeRefreshRate;
        } else {
            root.refreshRate = root.slowModeRefreshRate;
        }
    }

    Component.onCompleted: {
        loadScreenSpecs();
    }

    fullRepresentation: Item {
        width: 300
        height: 100

        // Title at top and status centered
        Item {
            anchors.fill: parent

            Text {
                id: titleText
                text: "HzSwitch"
                font.pointSize: 16
                horizontalAlignment: Text.AlignHCenter
                color: Kirigami.Theme.textColor
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 8
            }

            Text {
                id: statusText
                text: root.kscreenError ? "Error loading screen features" : ((root.refreshRate >= 0 ? "Refresh Rate: " + root.refreshRate : "Loading...") + (root.screenWidth > 0 ? "\n With width: " + root.screenWidth + " and height: " + root.screenHeight : "") + (root.slowModeRefreshRate > 0 ? "\n Slowest Refresh Rate: " + root.slowModeRefreshRate : "") + (root.fastModeRefreshRate > 0 ? "\n Fastest Refresh Rate: " + root.fastModeRefreshRate : ""))
                font.pointSize: 12
                horizontalAlignment: Text.AlignHCenter
                color: Kirigami.Theme.textColor
                wrapMode: Text.Wrap
                width: parent.width * 0.95
                anchors.centerIn: parent
            }

            PlasmaComponents.Button {
                text: "Switch Refresh Rate"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                font.pointSize: 16
                onClicked: {
                    switchRefreshRate();
                }
            }
        }
    }
}
