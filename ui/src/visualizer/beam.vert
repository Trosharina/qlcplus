#version 150

in vec3 vertexPosition;
in vec3 vertexNormal;

out vec3 viewNormal;
out vec3 viewPosition;
out float axisPosition;

uniform mat4 modelView;
uniform mat3 modelViewNormal;
uniform mat4 mvp;

void main(){
    viewNormal = modelViewNormal * vertexNormal;
    viewPosition = vec3(modelView * vec4(vertexPosition, 1.0));

    axisPosition = vertexPosition.y;

    gl_Position = mvp * vec4(vertexPosition, 1.0);
}