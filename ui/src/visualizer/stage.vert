#version 150

// One vertex of a surface: floor, truss, band member...
in vec3 vertexPosition;
in vec3 vertexNormal;

out vec3 worldPosition;
out vec3 worldNormal;

// Set by Qt 3D
uniform mat4 modelMatrix;
uniform mat3 modelNormalMatrix;
uniform mat4 mvp;

void main()
{
    worldPosition = vec3(modelMatrix * vec4(vertexPosition, 1.0));
    worldNormal = modelNormalMatrix * vertexNormal;
    gl_Position = mvp * vec4(vertexPosition, 1.0);
}
