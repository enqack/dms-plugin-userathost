import QtQuick
import qs.Common

Row {
    property string label
    property string value
    property int wrapMode: Text.NoWrap
    
    width: parent.width
    spacing: 5
    
    Text { 
        text: label + ":"; 
        color: Theme.surfaceText; 
        font.bold: true 
        width: 60
    }
    Text { 
        text: value; 
        color: Theme.surfaceText; 
        elide: Text.ElideRight; 
        width: parent.width - 65
        wrapMode: parent.wrapMode
    }
}
