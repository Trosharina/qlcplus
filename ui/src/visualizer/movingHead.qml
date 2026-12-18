import QtQuick
import Qt3D.Core
import Qt3D.Render

Entity {
    id: fixture

    property url source
    property vector3d position

    property real pan: 0
    property real tilt: 0

    property Transform panTransform: null
    property Transform tiltTransform: null

    onPanChanged: if (panTransform) panTransform.rotationY = pan
    onTiltChanged: if (tiltTransform) tiltTransform.rotationX = tilt

    components: [
        SceneLoader 
        {
            id: loader
            source: fixture.source

            onStatusChanged: (status) => {
                if (status != SceneLoader.Ready) return

                fixture.panTransform = loader.component("arm", SceneLoader.TransformComponent)
                fixture.tiltTransform = loader.component("head", SceneLoader.TransformComponent)

                fixture.panTransform.rotationY = fixture.pan
                fixture.tiltTransform.rotationX = fixture.tilt
            }
        },
        Transform { translation: fixture.position }
    ]
}