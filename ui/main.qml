import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Widgets
import qs.Modules.Plugins
import "./components"

PluginComponent {
  id: root

  // --- Data Properties ---
  property bool isPopupOpen: false
  
  onIsPopupOpenChanged: {
    if (isPopupOpen) {
       // Force immediate refresh
       refreshData();
    }
  }

  property string userName: Quickshell.env("USER") || "user"
  property string realName: "..."
  property string hostName: "..."
  property string uid: "..."
  property string gid: "..."
  property string primaryGroup: "..."
  property string groups: "..."
  property string homeStats: "..."
  
  // New User Stats
  property string activeSessions: "..."
  property int sshKeyCount: 0
  property string sshKeyNames: ""
  property string lastLogin: "..."
  
  property string procCount: "..."  // Now shows "Running: X / Total: Y"
  property string unitStats: "..."  // All unit types, not just services

  onGidChanged: {
      if (groupFile && typeof groupFile.parseGroups === 'function') {
          groupFile.parseGroups();
      }
  }

  function refreshData() {
       if (procAtomicProc) { procAtomicProc.running = false; procAtomicProc.running = true; }
       if (dfProc) { dfProc.running = false; dfProc.running = true; }
       if (sshKeysProc) { sshKeysProc.running = false; sshKeysProc.running = true; }
       if (activeSessionsProc) { activeSessionsProc.running = false; activeSessionsProc.running = true; }
       if (lastLoginProc) { lastLoginProc.running = false; lastLoginProc.running = true; }
       if (systemdData) { systemdData.updateStats(); }
  }

  Component.onCompleted: {
      // Take initial snapshot so stats aren't empty before first popup open
      Qt.callLater(() => {
          refreshData();
      });
  }

  // --- File-based Data Sources ---
  
  // Hostname from /proc/sys/kernel/hostname
  FileView {
    id: hostnameFile
    path: "/proc/sys/kernel/hostname"
    
    onTextChanged: loadHostname()
    
    function loadHostname() {
      var content = text().trim();
      if (content) root.hostName = content;
    }
  }

  // User info from /etc/passwd
  FileView {
    id: passwdFile
    path: "/etc/passwd"
    
    onTextChanged: parsePasswd()
    
    function parsePasswd() {
      var content = text();
      var lines = content.split("\n");
      for (var i = 0; i < lines.length; i++) {
        var fields = lines[i].split(":");
        if (fields.length >= 6 && fields[0] === root.userName) {
          root.uid = fields[2];
          root.gid = fields[3];
          var gecos = fields[4].split(",")[0];
          root.realName = gecos || root.userName;
          break;
        }
      }
    }
  }

  // Groups from /etc/group
  FileView {
    id: groupFile
    path: "/etc/group"
    
    onTextChanged: parseGroups()
    
    function parseGroups() {
      var content = text();
      var lines = content.split("\n");
      var userGroups = [];
      
      for (var i = 0; i < lines.length; i++) {
        var fields = lines[i].split(":");
        if (fields.length >= 4) {
          var groupName = fields[0];
          var gid = fields[2];
          var members = fields[3].split(",");
          
          // Check if this is the primary group
          if (gid === root.gid) {
            root.primaryGroup = groupName;
          }
          
          // Check if user is in this group
          if (members.indexOf(root.userName) !== -1 || gid === root.gid) {
            userGroups.push(groupName + " (" + gid + ")");
          }
        }
      }
      
      root.groups = userGroups.join("<br>");
    }
  }

  // Process count - Atomic update to prevent Running > Total race conditions



  QtObject {
    id: procData
    property int total: 0
    property int running: 0
    
    function updateDisplay() {
      // Logic check: Running cannot be > Total (ps snapshot consistency)
      // If consistency fails, default running to total or clamp it
      var validRunning = running;
      if (validRunning > total) validRunning = total;
      
      root.procCount = "Running: " + validRunning + " / Total: " + total;
    }
  }

  // Atomic process count for user
  // Get states of all user processes in one go
  Process {
    id: procAtomicProc
    command: ["ps", "-u", Quickshell.env("USER"), "-o", "state", "--no-headers"]
    stdout: SplitParser {
      onRead: data => {
        var lines = data.trim().split("\n");
        if (lines.length === 1 && lines[0] === "") {
          procData.total = 0;
          procData.running = 0;
        } else {
          procData.total = lines.length;
          
          var runningCount = 0;
          for (var i = 0; i < lines.length; i++) {
            // 'R' state is Running
            // Note: ps output might have spaces, so trim
            if (lines[i].trim().startsWith("R")) {
               runningCount++;
            }
          }
          procData.running = runningCount;
        }
        procData.updateDisplay();
      }
    }
  }

  // Filesystem stats



  Process {
    id: dfProc
    command: ["df", "-h", Quickshell.env("HOME")]
    stdout: SplitParser {
      onRead: data => {
        if (!data.startsWith("Filesystem")) {
          var simple = data.replace(/\s+/g, ' ').trim();
          var cols = simple.split(' ');
          if (cols.length >= 4) {
            root.homeStats = "Size: " + cols[1] + " Used: " + cols[2] + " Avail: " + cols[3];
          }
        }
      }
    }
  }

  // Systemd unit stats - ALL unit types
  QtObject {
    id: systemdData
    property int totalUnits: 0
    property int runningUnits: 0
    property int enabledUnits: 0
    
    function updateDisplay() {
      root.unitStats = "Running: " + runningUnits + " / Enabled: " + enabledUnits + " / Loaded: " + totalUnits;
    }
    
    function updateStats() {
      systemctlAllUnits.running = false;
      systemctlAllUnits.running = true;
    }
  }

  // Get all user-managed unit types (excluding auto-generated device units)
  // Use awk to count running/total atomically to avoid SplitParser chunking issues
  Process {
    id: systemctlAllUnits
    command: ["sh", "-c", "systemctl --user list-units --all --no-legend | grep -v '\\.device' | awk '{total++} /running/ {running++} END {print running+0, total+0}'"]

    stdout: SplitParser {
      onRead: data => {
        var parts = data.trim().split(" ");
        if (parts.length >= 2) {
          systemdData.runningUnits = parseInt(parts[0]) || 0;
          systemdData.totalUnits = parseInt(parts[1]) || 0;
        } else {
          // Fallback if empty output
          systemdData.runningUnits = 0;
          systemdData.totalUnits = 0;
        }
        
        // Trigger enabled check
        systemctlEnabledUnits.running = false;
        systemctlEnabledUnits.running = true;
      }
    }
  }



  // Get enabled unit files (excluding device units)
  Process {
    id: systemctlEnabledUnits
    command: ["sh", "-c", "systemctl --user list-unit-files --state=enabled --no-legend | grep -v '\\.device' | wc -l"]
    
    stdout: SplitParser {
      onRead: data => {
        var count = parseInt(data.trim());
        systemdData.enabledUnits = isNaN(count) ? 0 : count;
        systemdData.updateDisplay();
      }
    }
  }

  // User Stats Fetching
  
  // SSH Keys
  // SSH Keys - Process allows explicit refresh on popup open
  Process {
      id: sshKeysProc
      command: ["cat", Quickshell.env("HOME") + "/.ssh/authorized_keys"]
      stdout: SplitParser {
          onRead: data => {
              var lines = data.trim().split("\n");
              var count = 0;
              var names = [];
              for (var i = 0; i < lines.length; i++) {
                  var line = lines[i].trim();
                  if (line && !line.startsWith("#")) {
                      count++;
                      var parts = line.split(" ");
                      // The comment is usually the last part
                      if (parts.length > 2) {
                          names.push(parts[parts.length - 1]);
                      } else {
                          names.push("Key " + count);
                      }
                  }
              }
              root.sshKeyCount = count;
              root.sshKeyNames = names.join(", ");
          }
      }
  }

  // Active Sessions
  Process {
      id: activeSessionsProc
      command: ["sh", "-c", "who | grep " + root.userName + " | wc -l"]
      stdout: SplitParser {
          onRead: data => {
              root.activeSessions = data.trim();
          }
      }
  }

  // Last Login
  Process {
      id: lastLoginProc
      command: ["last", "-n", "1", "-R", root.userName]
      stdout: SplitParser {
          onRead: data => {
              var lines = data.trim().split("\n");
              if (lines.length > 0) {
                   // Output format: user tty host date time ...
                   // We want roughly the date/time part. 
                   // Example: sysop pts/0 192.168.1.5 Tue Dec 19 14:02
                   // Or: sysop tty1 Tue Dec 19 14:02
                   
                   var parts = lines[0].replace(/\s+/g, ' ').split(' ');
                   // Heuristic: Join from index 3 onwards usually catches the date
                   if (parts.length >= 4) {
                       // Find where the date starts (Day of week)
                       var dateStart = -1;
                       var days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
                       for (var i=0; i<parts.length; i++) {
                           if (days.indexOf(parts[i]) !== -1) {
                               dateStart = i;
                               break;
                           }
                       }
                       
                       if (dateStart !== -1) {
                            // Join the rest, stopping before "still logged in" if present
                            var dateStr = parts.slice(dateStart, dateStart + 4).join(" ");
                             root.lastLogin = dateStr;
                       } else {
                           root.lastLogin = "Unknown";
                       }
                   }
              }
          }
      }
  }

  // Timer for periodic unit stats update

  // Central Timer for periodic updates (every 10s)
  Timer {
    id: dataRefreshTimer
    interval: 10000 // 10 seconds
    running: root.isPopupOpen
    repeat: true
    triggeredOnStart: true
    
    onTriggered: {
      refreshData();
    }
  }

  horizontalBarPill: Component {
    Item {
      id: pillItem
      anchors.centerIn: parent

      implicitWidth: row.implicitWidth + 20
      implicitHeight: row.implicitHeight + 20
      
      width: implicitWidth
      height: implicitHeight

       function openNativePopup() {
           // Standardized popup positioning pattern (matching CpuMonitor/DankBarContent)
           // Uses properties explicitly passed by WidgetHost -> PluginComponent

           var config = root.barConfig; // WidgetHost passes this
           var screen = root.parentScreen; // WidgetHost passes this
           var barPos = 2; // Default Left

           // Calculate standard bar position enum from axis edge
           if (root.axis) {
               var edge = root.axis.edge;
               barPos = edge === "left" ? 2 : (edge === "right" ? 3 : (edge === "top" ? 0 : 1));
           }

           var isHorizontal = (barPos === 0 || barPos === 1);
           var thickness = root.barThickness; // WidgetHost passes effectiveBarThickness

           // Use the pillItem itself for global position triggers
           var globalPos = pillItem.mapToGlobal(0, 0);

           // 1. Calculate trigger position logic
           var pos = SettingsData.getPopupTriggerPosition(
              globalPos, 
              screen, 
              thickness, 
              isHorizontal ? pillItem.width : pillItem.height, 
              root.barSpacing, // Use barSpacing from PluginComponent 
              barPos, 
              config
          );
          
          // 2. Set context and trigger position on the popup
          // Note: Plugin popups usually don't have setBarContext, but we can set properties directly if needed.
          // For now, we follow the setTriggerPosition pattern.
          
          popup.setTriggerPosition(
             pos.x, pos.y, pos.width, 
             root.section, // Pass standard section (left/center/right)
             screen, 
             barPos, 
             thickness, 
             root.barSpacing, 
             config
          );
          
          // 3. Populate Data
          popup.userName = root.userName;
          popup.realName = root.realName;
          popup.uid = root.uid;
          popup.gid = root.gid;
          popup.primaryGroup = root.primaryGroup;
          popup.groups = root.groups;
          popup.homeStats = root.homeStats;
          popup.homeStats = root.homeStats;
          popup.procCount = root.procCount;
          popup.serviceStats = root.unitStats;
          
          // New Stats
          popup.activeSessions = root.activeSessions;
          popup.sshKeyCount = root.sshKeyCount;
          popup.sshKeyNames = root.sshKeyNames;
          popup.lastLogin = root.lastLogin;

          // 4. Request Popout
          PopoutManager.requestPopout(popup, undefined, pillItem);
      }

      MouseArea {
          id: ma
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: pillItem.openNativePopup()
      }
      
      UserStatsPopup {
          id: popup
          onShouldBeVisibleChanged: root.isPopupOpen = shouldBeVisible
      }

      Row {
        id: row
        spacing: Theme.spacingXS
        anchors.centerIn: parent

        Text {
          textFormat: Text.RichText
          text: "<font color='" + Theme.primary + "'>" + root.userName + "</font>" +
                "<font color='" + Theme.surfaceText + "'>@</font>" +
                "<font color='" + Theme.secondary + "'>" + root.hostName + "</font>"
          font.pixelSize: Theme.fontSizeSmall
          color: Theme.surfaceText
          verticalAlignment: Text.AlignVCenter
          anchors.verticalCenter: parent.verticalCenter
        }
      }
    }
  }

  verticalBarPill: Component {
    Item {
       id: vPillItem
       anchors.centerIn: parent
       
       implicitWidth: col.implicitWidth + 20
       implicitHeight: col.implicitHeight + 40
       
       width: implicitWidth
       height: implicitHeight

       function openNativePopup() {
           var config = root.barConfig;
           var screen = root.parentScreen;
           var barPos = 2; // Default Left

           if (root.axis) {
               var edge = root.axis.edge;
               barPos = edge === "left" ? 2 : (edge === "right" ? 3 : (edge === "top" ? 0 : 1));
           }

           var isHorizontal = (barPos === 0 || barPos === 1);
           var thickness = root.barThickness;

           var globalPos = vPillItem.mapToGlobal(0, 0);
          
           // 1. Calculate Trigger
           var pos = SettingsData.getPopupTriggerPosition(
               globalPos, 
               screen, 
               thickness, 
               isHorizontal ? vPillItem.width : vPillItem.height, 
               root.barSpacing, 
               barPos, 
               config
           );

           // 2. Set Context
           popup.setTriggerPosition(
              pos.x, pos.y, pos.width, 
              root.section, 
              screen, 
              barPos, 
              thickness, 
              root.barSpacing, 
              config
           );
           
           // 3. Populate Data
           popup.userName = root.userName;
           popup.realName = root.realName;
           popup.uid = root.uid;
           popup.gid = root.gid;
           popup.primaryGroup = root.primaryGroup;
           popup.groups = root.groups;
           popup.homeStats = root.homeStats;
           popup.procCount = root.procCount;
           popup.serviceStats = root.unitStats;
           
           popup.activeSessions = root.activeSessions;
           popup.sshKeyCount = root.sshKeyCount;
           popup.sshKeyNames = root.sshKeyNames;
           popup.lastLogin = root.lastLogin;
           
           // 4. Request Popout
           PopoutManager.requestPopout(popup, undefined, vPillItem);
        }

       MouseArea {
           id: ma
           anchors.fill: parent
           hoverEnabled: true
           cursorShape: Qt.PointingHandCursor
           onClicked: vPillItem.openNativePopup()
       }
       
       UserStatsPopup {
          id: popup
          onShouldBeVisibleChanged: root.isPopupOpen = shouldBeVisible
      }

       Column {
         id: col
         spacing: Theme.spacingXS
         anchors.centerIn: parent
         
         Text {
           anchors.horizontalCenter: parent.horizontalCenter
           textFormat: Text.RichText
           text: "<font color='" + Theme.primary + "'>" + root.userName + "</font>" +
                 "<font color='" + Theme.surfaceText + "'>@</font>" +
                 "<font color='" + Theme.secondary + "'>" + root.hostName + "</font>"
           font.pixelSize: Theme.fontSizeSmall
           color: Theme.surfaceText
         }
       }
    }
  }
}
