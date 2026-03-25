import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Modules.Bar.Extras
import qs.Services.UI
import qs.Widgets

Item {
    id: root

    property var pluginApi: null
    property ShellScreen screen
    property string widgetId: ""
    property string section: ""

    readonly property string screenName: screen ? screen.name : ""
    readonly property string barPosition: Settings.getBarPositionForScreen(screenName)
    readonly property bool isBarVertical: barPosition === "left" || barPosition === "right"
    readonly property real capsuleHeight: Style.getCapsuleHeightForScreen(screenName)
    readonly property real barFontSize: Style.getBarFontSizeForScreen(screenName)

    readonly property var cfg: pluginApi?.pluginSettings ?? ({})
    readonly property var defaults: pluginApi?.manifest?.metadata?.defaultSettings ?? ({})
    readonly property string displayMode: cfg.displayMode ?? defaults.displayMode ?? "alwaysShow"

    readonly property var main: pluginApi?.mainInstance ?? null
    readonly property bool isConfigured: main?.isConfigured ?? false
    readonly property bool isFetching: main?.isFetching ?? false
    readonly property bool hasMeeting: main?.hasMeeting ?? false
    readonly property string meetingTitle: main?.meetingTitle ?? ""
    readonly property string meetingTimeLabel: main?.meetingTimeLabel ?? ""
    readonly property string meetingUrl: main?.meetingUrl ?? ""
    readonly property string fetchError: main?.fetchError ?? ""

    readonly property string pillIcon: {
        if (!isConfigured) return "calendar-off"
        if (fetchError) return "alert-circle"
        return "calendar"
    }

    readonly property string pillText: {
        if (!isConfigured) return "Set up"
        if (isFetching && !hasMeeting) return "..."
        if (fetchError) return "Calendar error"
        if (!hasMeeting) return "No meetings"
        if (meetingTimeLabel) return meetingTitle + " · " + meetingTimeLabel
        return meetingTitle
    }

    readonly property string tooltipText: {
        if (!isConfigured) return "Click to connect Google Calendar"
        if (fetchError) return "Error: " + fetchError + "\nRight-click → Refresh"
        if (!hasMeeting) return "No upcoming meetings today"
        if (meetingTimeLabel) return meetingTitle + "\n" + meetingTimeLabel
        return meetingTitle
    }

    readonly property color pillIconColor: {
        if (!isConfigured || fetchError) return Color.mOnSurfaceVariant
        if (hasMeeting) return Color.mPrimary
        return Color.mOnSurfaceVariant
    }

    implicitWidth: pill.width
    implicitHeight: pill.height

    NPopupContextMenu {
        id: contextMenu
        model: {
            var items = []
            if (root.isConfigured) {
                items.push({ "label": "Refresh", "action": "refresh", "icon": "refresh" })
                items.push({ "label": "Open Google Calendar", "action": "open-calendar", "icon": "external-link" })
                items.push({ "label": "Change calendar URL", "action": "setup", "icon": "settings" })
            } else {
                items.push({ "label": "Connect Google Calendar", "action": "setup", "icon": "calendar" })
            }
            items.push({ "label": I18n.tr("actions.widget-settings"), "action": "widget-settings", "icon": "settings" })
            return items
        }
        onTriggered: action => {
            contextMenu.close()
            PanelService.closeContextMenu(screen)
            if (action === "refresh") root.main?.refreshNow()
            else if (action === "open-calendar") Qt.openUrlExternally("https://calendar.google.com")
            else if (action === "setup") pluginApi?.openPanel(root.screen, root)
            else if (action === "widget-settings") BarService.openPluginSettings(screen, pluginApi.manifest)
        }
    }

    BarPill {
        id: pill
        screen: root.screen
        oppositeDirection: BarService.getPillDirection(root)
        icon: root.pillIcon
        text: root.pillText
        tooltipText: root.tooltipText
        customIconColor: root.pillIconColor
        forceOpen: root.displayMode === "alwaysShow"
        forceClose: root.displayMode === "alwaysHide"
        autoHide: root.displayMode === "onHover"

        onClicked: {
            if (!root.isConfigured) {
                pluginApi?.openPanel(root.screen, root)
            } else if (root.meetingUrl) {
                Qt.openUrlExternally(root.meetingUrl)
            } else {
                Qt.openUrlExternally("https://calendar.google.com")
            }
        }
        onRightClicked: PanelService.showContextMenu(contextMenu, pill, screen)
    }

    Component.onCompleted: Logger.i("NextMeeting", "Bar widget loaded, configured:", root.isConfigured)
}
