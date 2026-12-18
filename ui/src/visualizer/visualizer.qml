import QtQuick

Rectangle {
    color: "#0a0c10"

    property int fixtureCount: 0
    property bool active: false

    Rectangle {
        id: box
        width: 80
        height: 80
        anchors.centerIn: parent
        color: "#ffb020"

        RotationAnimation on rotation{
            from: 0
            to: 360
            duration: 3000
            loops: Animation.Infinite
            running: active
        }
    }

    Text {
        anchors.top: box.bottom
        anchors.topMargin: 40
        anchors.horizontalCenter: parent.horizontalCenter
        color: "white"
        font.pixelSize: 20
        text: "Fixture Count: " + fixtureCount
    }
}