#version 440
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o liquidtime.frag.qsb liquidtime.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 dims;
    vec4 ink;
    vec4 accent;
    float opacityMix;
    float pad;
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D glyph;

// Combine axial and diagonal coverage to round the inside and outside edges.
vec2 slope(vec2 p, vec2 d) {
    return vec2(texture(glyph, p + vec2(d.x, 0)).a - texture(glyph, p - vec2(d.x, 0)).a,
                texture(glyph, p + vec2(0, d.y)).a - texture(glyph, p - vec2(0, d.y)).a);
}
void main() {
    vec2 p = qt_TexCoord0;
    float a = texture(glyph, p).a;
    if (a < 0.001) { fragColor = vec4(0); return; }
    vec2 px = 1.0 / dims;
    vec2 d = 2.3 * px;
    vec2 diag = vec2(texture(glyph, p+d).a - texture(glyph, p-d).a,
                     texture(glyph, p+vec2(d.x,-d.y)).a - texture(glyph, p-vec2(d.x,-d.y)).a);
    vec2 lip = slope(p, 0.85 * px);
    vec2 n = 0.32 * slope(p, 3.7 * px) + 0.32 * slope(p, 1.9 * px)
           + 0.18 * vec2(diag.x+diag.y, diag.x-diag.y) + 0.18 * lip;
    float edge = min(1.0, length(n));
    float rim = min(1.0, length(lip));
    vec2 uv = (p*dims + pad - n * (4.0 + 8.0 * edge)) / (dims + 2.0 * pad);
    vec3 bg = texture(source, uv).rgb;
    vec3 glass = mix(bg, mix(ink.rgb, accent.rgb, 0.26), opacityMix);
    // Keep a dark inner edge under the glint on bright wallpaper.
    float luminance = dot(bg, vec3(0.2126, 0.7152, 0.0722));
    float bright = smoothstep(0.36, 0.86, luminance);
    glass *= 1.0 - bright * (0.25 + 0.48 * edge * (1.0 - rim));
    vec2 normal = n / max(0.001, length(n));
    float light = dot(normal, vec2(0.52, 0.85));
    float reflection = 0.13 + 0.74 * pow(max(light, 0.0), 2.0) + 0.45 * max(-light, 0.0);
    glass += rim * reflection + edge * edge * (0.08 + 0.17 * light);
    glass += accent.rgb * (0.16 * max(0.0, -light) * edge);
    fragColor = vec4(clamp(glass, 0.0, 1.0), 1.0) * (a * qt_Opacity);
}
