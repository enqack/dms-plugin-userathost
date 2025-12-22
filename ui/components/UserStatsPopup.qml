import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import qs.Widgets
import qs.Common

DankPopout {
    id: root

    layerNamespace: "dms:user-stats-popout"

    property string userName
    property string realName
    property string uid
    property string gid
    property string primaryGroup
    property string groups
    property string homeStats
    
    // V20: Activity stats
    property string procCount
    property string serviceStats
    
    property string activeSessions
    property int sshKeyCount
    property string sshKeyNames
    property string lastLogin

    // Dynamic width based on content (no constraints)
    popupWidth: (contentLoader.item && contentLoader.item.implicitWidth > 0) ? contentLoader.item.implicitWidth : 500
    // Dynamic height based on content to prevent overrun
    popupHeight: (contentLoader.item && contentLoader.item.implicitHeight > 0) ? contentLoader.item.implicitHeight : 650

    onBackgroundClicked: close()

    content: Component {
        Item {
            id: contentLayoutWrapper
            width: root.popupWidth
            implicitWidth: Math.max(500, contentColumn.implicitWidth + (Theme.spacingL * 2))
            implicitHeight: contentColumn.implicitHeight + (Theme.spacingL * 2)
            
            focus: true
            
            Component.onCompleted: {
                if (root.shouldBeVisible) {
                    forceActiveFocus();
                }
            }
            
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    root.close();
                    event.accepted = true;
                }
            }
            
            Connections {
                function onShouldBeVisibleChanged() {
                    if (root.shouldBeVisible) {
                        Qt.callLater(() => {
                            contentLayoutWrapper.forceActiveFocus();
                        });
                    }
                }

                target: root
            }
            
            ColumnLayout {
                id: contentColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spacingL
                spacing: Theme.spacingM
                width: parent.width
                Layout.preferredWidth: 500

                // Header Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: headerRow.implicitHeight + Theme.spacingM * 2
                    radius: Theme.cornerRadius
                    color: Theme.withAlpha(Theme.surfaceContainerHigh, Theme.popupTransparency)
                    
                    RowLayout {
                        id: headerRow
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: Theme.spacingM
                        spacing: Theme.spacingM
                        
                        ColumnLayout {
                            spacing: 2
                            Text {
                                text: root.realName || "User"
                                font.bold: true
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.primary
                                Layout.alignment: Qt.AlignLeft
                            }
                            Text {
                                text: root.userName + (root.activeSessions !== "" ? " (" + root.activeSessions + " active)" : "")
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceText
                                opacity: 0.7
                                Layout.alignment: Qt.AlignLeft
                            }
                            // Last Login
                            Text {
                                visible: root.lastLogin !== "" && root.lastLogin !== "..."
                                text: "Last Login: " + root.lastLogin
                                font.pixelSize: Theme.fontSizeSmall * 0.9
                                color: Theme.surfaceVariantText
                                Layout.alignment: Qt.AlignLeft
                            }
                        }
                    }
                }

                // Stats Grid Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: statsGrid.implicitHeight + (Theme.spacingM * 2)
                    radius: Theme.cornerRadius
                    color: Theme.withAlpha(Theme.surfaceContainerHigh, Theme.popupTransparency)
                    
                    GridLayout {
                        id: statsGrid
                        anchors.fill: parent
                        anchors.margins: Theme.spacingM
                        columns: 2
                        rowSpacing: Theme.spacingS
                        columnSpacing: Theme.spacingM

                        Text { text: "UID"; color: Theme.secondary; font.pixelSize: Theme.fontSizeSmall; font.bold: true }
                        Text { text: root.uid; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; Layout.fillWidth: true }

                        Text { text: "GID"; color: Theme.secondary; font.pixelSize: Theme.fontSizeSmall; font.bold: true }
                        Text { text: root.gid + " (" + root.primaryGroup + ")" ; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; Layout.fillWidth: true }
                        
                        Text { text: "Groups"; color: Theme.secondary; font.pixelSize: Theme.fontSizeSmall; font.bold: true; Layout.alignment: Qt.AlignTop }
                        Text { 
                            text: root.groups; 
                            color: Theme.surfaceText; 
                            font.pixelSize: Theme.fontSizeSmall; 
                            Layout.fillWidth: true; 
                            wrapMode: Text.Wrap;
                            textFormat: Text.RichText
                        }
                    }
                }

                // SSH Keys Card
                Rectangle {
                    visible: root.sshKeyCount > 0
                    Layout.fillWidth: true
                    implicitHeight: sshColumn.implicitHeight + (Theme.spacingM * 2)
                    radius: Theme.cornerRadius
                    color: Theme.withAlpha(Theme.surfaceContainerHigh, Theme.popupTransparency)
                    
                    ColumnLayout {
                        id: sshColumn
                        anchors.fill: parent
                        anchors.margins: Theme.spacingM
                        spacing: Theme.spacingS

                        Text { 
                            text: "SSH Access"
                            font.bold: true
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.secondary
                            Layout.alignment: Qt.AlignLeft
                        }
                        
                        Text {
                            text: root.sshKeyCount + " Key" + (root.sshKeyCount > 1 ? "s" : "") + ": " + root.sshKeyNames
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeSmall
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignLeft
                        }
                    }
                }

                // File System Card
                Rectangle {
                    visible: root.homeStats !== ""
                    Layout.fillWidth: true
                    implicitHeight: fsColumn.implicitHeight + (Theme.spacingM * 2)
                    radius: Theme.cornerRadius
                    color: Theme.withAlpha(Theme.surfaceContainerHigh, Theme.popupTransparency)
                    
                    ColumnLayout {
                        id: fsColumn
                        anchors.fill: parent
                        anchors.margins: Theme.spacingM
                        spacing: Theme.spacingS

                        Text { 
                            text: "Home Storage"
                            font.bold: true
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.secondary
                            Layout.alignment: Qt.AlignLeft
                        }
                        
                        Text {
                            text: root.homeStats
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeSmall
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignLeft
                        }
                    }
                }

                // V20: User Activity Card (Placed under Home Storage)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: activityColumn.implicitHeight + (Theme.spacingM * 2)
                    radius: Theme.cornerRadius
                    color: Theme.withAlpha(Theme.surfaceContainerHigh, Theme.popupTransparency)
                    
                    ColumnLayout {
                        id: activityColumn
                        anchors.fill: parent
                        anchors.margins: Theme.spacingM
                        spacing: Theme.spacingS

                        Text { 
                            text: "User Activity"
                            font.bold: true
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.secondary
                            Layout.alignment: Qt.AlignLeft
                        }
                        
                        GridLayout {
                            columns: 2
                            rowSpacing: 4
                            columnSpacing: Theme.spacingM
                            Layout.fillWidth: true

                            Text { text: "Tasks"; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; opacity: 0.8 }
                            Text { text: root.procCount; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }

                            Text { text: "Systemd Units"; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; opacity: 0.8 }
                            Text { text: root.serviceStats; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }
                        }
                    }
                }
            }
        }
    }
}
