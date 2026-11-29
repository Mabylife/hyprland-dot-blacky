#version 300 es
// 2026-11-30 夜燈：取代 hyprsunset。hyprsunset 走 DRM CTM，只套在它看得到的 output 上，
// 但 HDMI-A-1 設成 mirror eDP-1，被鏡像的螢幕不是獨立 output → 外接螢幕完全沒變色。
// screen_shader 在算繪階段就改顏色，mirror 拿到的是改過的畫面；screencopy（grim／錄影）不受影響。
// 係數 = hyprsunset 4500K 的 CTM 對角線。想更暖就把 G、B 調低（3500K 約 0.73 / 0.55）。
precision highp float;

in vec2 v_texcoord;
uniform sampler2D tex;
out vec4 fragColor;

const vec3 WARM = vec3(1.0, 0.853, 0.735);

void main() {
    vec4 c = texture(tex, v_texcoord);
    fragColor = vec4(c.rgb * WARM, c.a);
}
