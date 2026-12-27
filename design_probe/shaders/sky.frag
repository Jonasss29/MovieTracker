#version 460 core
#include <flutter/runtime_effect.glsl>

// The whole sky in one pass: base gradient, horizon and glow, plus noise of one brightness step against banding.
precision highp float;

uniform vec2 uSize;
uniform float uAbove;   // part of the sky that lies above the canvas
uniform float uNoise;   // 0 = off, 1 = one step of 255
uniform vec4 uTop, uMiddle, uBottom, uHorizon, uGlow;

out vec4 fragColor;

float hash(vec2 p) {
  vec3 q = fract(vec3(p.xyx) * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

float fade(vec2 p, vec2 centre, vec2 radius, float stop) {
  return clamp(1.0 - length((p - centre) / radius) / stop, 0.0, 1.0);
}

void main() {
  vec2 size = vec2(uSize.x, uSize.y + uAbove);
  vec2 p = FlutterFragCoord().xy + vec2(0.0, uAbove);

  // linear-gradient(176deg, top, middle 55%, bottom)
  const vec2 dir = vec2(0.0697565, 0.9975641);
  float t = dot(p - size * 0.5, dir) / dot(size, dir) + 0.5;
  vec3 c = t < 0.55 ? mix(uTop.rgb, uMiddle.rgb, max(t, 0.0) / 0.55) : mix(uMiddle.rgb, uBottom.rgb, min(t - 0.55, 0.45) / 0.45);

  c = mix(c, uHorizon.rgb, uHorizon.a * fade(p, vec2(0.70, 1.12) * size, vec2(1.20, 0.46) * size, 0.76));
  c = mix(c, uGlow.rgb, uGlow.a * fade(p, vec2(0.82, 1.08) * size, vec2(0.58, 0.34) * size, 0.74));

  // Two random numbers make a triangular distribution, which hides the steps without a visible pattern.
  float n = hash(p) + hash(p + 71.7) - 1.0;
  fragColor = vec4(c + n * uNoise / 255.0, 1.0);
}
