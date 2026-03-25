import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Widgets
import qs.Services.UI

Item {
    id: root

    property var pluginApi: null
    readonly property var geometryPlaceholder: panelContainer
    property real contentPreferredWidth: 380 * Style.uiScaleRatio
    property real contentPreferredHeight: 300 * Style.uiScaleRatio

    readonly property var main: pluginApi?.mainInstance ?? null

    property string urlInput: main?.icsUrl ?? ""
    property bool isSaving: false

    Rectangle {
        id: panelContainer
        anchors.fill: parent
        color: "transparent"

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Style.marginL
            spacing: Style.marginM

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: Style.marginS

                NIcon {
                    icon: "calendar"
                    color: Color.mPrimary
                    pointSize: Style.fontSizeL
                }
                NText {
                    Layout.fillWidth: true
                    text: "Connect Google Calendar"
                    pointSize: Style.fontSizeL
                    font.weight: Style.fontWeightBold
                    color: Color.mOnSurface
                }
            }

            // Instructions box
            NBox {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(instructionsColumn.implicitHeight + Style.marginM * 2)

                ColumnLayout {
                    id: instructionsColumn
                    anchors.fill: parent
                    anchors.margins: Style.marginM
                    spacing: Style.marginS

                    NText {
                        Layout.fillWidth: true
                        text: "How to find your iCal URL:"
                        font.weight: Style.fontWeightBold
                        pointSize: Style.fontSizeS
                        color: Color.mOnSurface
                    }
                    NText {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: "1. Open Google Calendar in your browser\n2. Settings ⚙ → Settings\n3. Click your calendar name on the left\n4. Scroll to 'Secret address in iCal format'\n5. Copy the URL and paste it below"
                        pointSize: Style.fontSizeXS
                        color: Color.mOnSurfaceVariant
                        lineHeight: 1.4
                    }
                }
            }

            // URL input
            NTextInput {
                id: urlField
                Layout.fillWidth: true
                label: "iCal URL"
                placeholderText: "https://calendar.google.com/calendar/ical/..."
                text: root.urlInput
                onTextChanged: root.urlInput = text
            }

            Item { Layout.fillHeight: true }

            // Buttons row
            RowLayout {
                Layout.fillWidth: true
                spacing: Style.marginS

                NButton {
                    text: "Open Google Calendar"
                    icon: "external-link"
                    onClicked: Qt.openUrlExternally("https://calendar.google.com/calendar/r/settings")
                }

                Item { Layout.fillWidth: true }

                NButton {
                    text: "Save"
                    icon: "check"
                    enabled: root.urlInput.trim().length > 0 && !root.isSaving
                    onClicked: {
                        var url = root.urlInput.trim()
                        if (!url.startsWith("https://calendar.google.com/")) {
                            ToastService.showError("Invalid URL", "Must be a Google Calendar iCal URL")
                            return
                        }
                        root.isSaving = true
                        pluginApi.pluginSettings.icsUrl = url
                        pluginApi.saveSettings()
                        if (root.main) root.main.onUrlSaved()
                        ToastService.showNotice("Calendar connected!")
                        pluginApi.closePanel()
                    }
                }
            }
        }
    }
}
