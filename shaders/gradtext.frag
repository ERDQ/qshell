#version 440
// gradtext.frag - fills the digits with a vertical 3-stop gradient.
// The digit item (white text, native anti-aliased rendering) is the source; its ALPHA is multiplied by the gradient,
// so the edge keeps the text renderer's own anti-aliasing (no threshold, no feather, no dark fringe).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 cTop;
    vec4 cMid;
    vec4 cBottom;
    float midPos;
};
layout(binding = 1) uniform sampler2D src;

void main() {
    float a = texture(src, qt_TexCoord0).a;
    float y = clamp(qt_TexCoord0.y, 0.0, 1.0);
    vec3 c = (y < midPos)
        ? mix(cTop.rgb, cMid.rgb, y / midPos)
        : mix(cMid.rgb, cBottom.rgb, (y - midPos) / (1.0 - midPos));
    fragColor = vec4(c * a, a) * qt_Opacity;   // premultiplied alpha
}
