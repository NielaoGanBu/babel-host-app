#version 460 core

precision highp float;

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uRatio;
uniform float uOpen;
uniform float uPulse;
uniform float uRun;
uniform vec2 uTouch;
// Phases of the two sheets and of their two heights, already wrapped to a turn.
uniform vec4 uDrift;
uniform vec3 uCanvas;
uniform float uDark;
// The color a state lends the light, with how much of it in the last channel.
uniform vec4 uTone;
// How far the landmark has risen out of its ground line.
uniform float uRise;
// The glass key in the beam: how much of it is there, its radius, how far it is
// pressed, and the breath of the light beside it.
uniform vec4 uKey;
// The arc of the ring around the key, then the ripple it sends out: how far it
// has run and how strong it is.
uniform vec3 uRing;
// The ink of the power sign, with how much of it in the last channel.
uniform vec4 uInk;
uniform sampler2D uMark;

out vec4 fragColor;

const float PI = 3.14159265;
const float TAU = 6.28318531;
const int BANDS = 13;
const float GROUND = -0.56;
const float SPAN = 0.55;

float fold(float turn, float span, float grain, float x) {
  float u = mod(turn, TAU) / span;
  if (u >= 1.0) return 0.0;
  float ends = smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.5, 1.0, u));
  return ends * (0.82 + 0.18 * sin(u * grain + x * 2.0));
}

// The density of a sheet y = A sin(phase + span * u) seen edge on. It rises
// without bound where the sheet folds, which is what a caustic is.
float sheet(float y, float A, float phase, float span, float grain, float x,
            float pixel) {
  float q = y / A;
  float e = abs(q);
  if (e >= 1.0) return 0.0;
  float px = pixel / A;
  float density = 1.0 / sqrt(1.0 - q * q + px * 2.5 + 0.005);
  float a = asin(q);
  float o = fold(a - phase, span, grain, x) +
            fold(PI - a - phase, span, grain, x);
  return o * density * (1.0 - smoothstep(1.0 - min(px * 1.5, 1.0), 1.0, e));
}

float bump(float d, float width) { return exp(-d * d / (width * width)); }

// The distance to the power sign on a key of radius one.
float power(vec2 k) {
  float gap = 0.62;
  float turn = abs(atan(k.x, k.y - -0.03));
  vec2 end = 0.40 * vec2(sin(gap), cos(gap));
  vec2 q = vec2(abs(k.x), k.y + 0.03);
  float arc = turn > gap ? abs(length(q) - 0.40) : length(q - end);
  float stem = length(vec2(k.x, k.y - clamp(k.y, 0.06, 0.47)));
  return min(arc, stem);
}

vec2 markAt(vec2 p) {
  return vec2(p.x / SPAN * 0.5 + 0.5, 1.0 - (p.y - GROUND));
}

void main() {
  vec2 at = FlutterFragCoord().xy;
  // One unit is half the width of a phone; a wider stage only gets more beam.
  float unit = min(uSize.x, uSize.y * 1.04) * 0.5;
  vec2 p = vec2(at.x - uSize.x * 0.5, uSize.y * 0.5 - at.y) / unit;
  p.y -= 0.07;
  float pixel = 1.0 / (unit * uRatio);
  vec2 place = p;
  vec3 mark = vec3(0.0);
  float height = place.y - GROUND;
  float front = uRise * 1.16;
  float risen = 1.0 - smoothstep(front - 0.14, front, height);
  bool inside = uRise > 0.0 && abs(place.x) < SPAN && height < 1.0;
  if (inside && height > 0.0) {
    mark = texture(uMark, markAt(place)).rgb * risen;
    // Glass shows the sheet from a little further along.
    p += mark.g * vec2(0.13 + uTouch.x * 0.05, -0.05);
  }
  float radius = uKey.y;
  vec2 k = place / radius;
  float reach = length(k);
  float body = uKey.x * (1.0 - smoothstep(1.0 - pixel * 1.5 / radius, 1.0, reach));
  if (body > 0.0) {
    // A dome of glass pulls in what lies beside it, more the nearer its rim.
    float bend = pow(reach, 5.0);
    p = mix(p, p * vec2(1.0 - 0.9 * bend, 1.0 - 0.62 * bend), uKey.x);
  }
  // The sheet unfolds from the middle outwards.
  float g = exp(-p.x * p.x * mix(9.0, 2.6, smoothstep(0.12, 0.6, uOpen)));
  p.y -= uTouch.y * 0.10 * g;

  float open = uOpen * g;
  float A = 0.0045 + open * (0.60 + 0.13 * sin(p.x * 2.3 + uDrift.z + uTouch.x));
  float B = 0.0045 + open * (0.36 + 0.12 * cos(p.x * 3.1 - uDrift.w));
  float lower = p.y - 0.05 * open;
  vec3 c = vec3(0.0);
  if (abs(p.y) < A * 1.13 || abs(lower) < B * 1.16) {
    float x = p.x * 2.1 + uTouch.x * 0.5;
    float gainA = 0.15 * mix(2.4, 1.0, smoothstep(0.0, 0.3, A));
    float gainB = 0.17 * mix(2.0, 1.0, smoothstep(0.0, 0.3, B));
    for (int i = 0; i < BANDS; i++) {
      float z = float(i) / float(BANDS - 1);
      float d = (z - 0.5) * open;
      vec3 hue = vec3(
        smoothstep(0.45, 1.0, z) + 0.12 * (1.0 - smoothstep(0.0, 0.2, z)),
        1.0 - smoothstep(0.0, 0.46, abs(z - 0.5)),
        1.0 - smoothstep(0.0, 0.58, z)
      );
      float v = gainA * sheet(p.y, A * (1.0 + d * 0.19),
                              x + uDrift.x + d * 0.30, 2.5, 46.0, p.x, pixel);
      v += gainB * sheet(lower, B * (1.0 - d * 0.26),
                         -x * 1.25 + uDrift.y + 1.9 - d * 0.34, 1.9, 34.0, p.x,
                         pixel);
      c += hue * v;
    }
  }
  // The green band is the widest, so it is held back to keep the mix white.
  c *= 0.64 * vec3(0.96, 0.95, 1.30) * mix(0.34, 0.80, uOpen);
  c *= mix(vec3(1.0), smoothstep(0.0, 0.42, c), 0.55 * uOpen);

  float line = abs(p.y);
  float beam = exp(-line * unit * 0.48) * 0.5 + exp(-line * 26.0) * 0.07;
  float half_ = uSize.x * 0.5 / unit;
  float head = (abs(p.x) - half_ * 1.2 + uRun * half_ * 1.3) * 5.0;
  float pulse = uPulse * exp(-head * head) * 2.2;
  float rest = mix(0.75, 0.75 * (1.0 - smoothstep(0.05, 0.45, g)), min(uOpen * 1.4, 1.0));
  float beside = max(abs(p.x) - radius, 0.0);
  float near = exp(-beside * 2.6);
  float key = uKey.x * (1.0 - uPulse * 0.55);
  rest *= mix(1.0, 0.42 + 1.25 * near + 0.42 * uKey.w * (1.0 - near * 0.4), key);
  // Light fans out where it leaves the glass.
  beam += key * near * near * (0.75 + 0.25 * uKey.w) *
          (exp(-line * 15.0) * 0.16 + exp(-line * 5.0) * 0.045);
  // The second train keeps light arriving while the first one dies in the key.
  float later = (abs(p.x) - half_ * 1.2 + fract(uRun + 0.5) * half_ * 1.3) * 5.0;
  float tail = later < 0.0 ? 1.0 : 0.28;
  pulse += uKey.x * uPulse * exp(-later * later * tail) * 2.2;
  float rippleAt = radius * (1.0 + 1.35 * (1.0 - (1.0 - uRing.y) * (1.0 - uRing.y)));
  float ripple = uRing.z * (1.0 - uRing.y) * (1.0 - uRing.y);
  pulse += ripple * bump(abs(p.x) - rippleAt, 0.16) * 5.0;
  c += beam * (rest + pulse) * vec3(0.88, 0.96, 1.0);
  if (reach > 0.96) {
    c += ripple * bump(length(place) - rippleAt, 0.018 + 0.05 * uRing.y) *
         vec3(0.50, 0.66, 0.74);
  }
  // Inside the glass the light spreads out before it reaches the sign.
  c *= 1.0 - body * 0.78 * (1.0 - smoothstep(0.42, 0.92, reach));
  c = 1.0 - exp(-c * 1.35);
  float mean = dot(c, vec3(0.3, 0.5, 0.2));
  c = mix(c, vec3(mean), 0.12);
  c = mix(c, mean * 1.5 * uTone.rgb, uTone.a);

  vec3 edge = vec3(0.0);
  if (uRise > 0.0) {
    float lit = dot(c, vec3(0.3, 0.5, 0.2));
    vec3 hue = mix(vec3(0.80, 0.94, 1.0), c / max(max(c.r, max(c.g, c.b)), 0.02),
                   0.55 * smoothstep(0.02, 0.3, lit));
    c *= 1.0 - 0.46 * min(mark.b * 1.3, 1.0) * (1.0 - 0.5 * mark.g);
    vec2 split = vec2(0.0016 + uTouch.x * 0.0022, 0.0);
    if (inside && height > 0.0) {
      vec2 uv = markAt(place);
      edge = vec3(texture(uMark, uv - split).r, mark.r, texture(uMark, uv + split).r);
      edge.rb *= risen;
      float flash = exp(-pow(max((height - front + 0.08) * 13.0, 0.0), 2.0));
      edge *= mix(vec3(1.0), hue, uDark) * (0.36 + 0.12 * height + 0.62 * lit) + 0.9 * flash;
      c += mark.g * vec3(0.074, 0.100, 0.116) * (0.55 + height + 2.2 * flash);
      c += mark.b * vec3(0.03, 0.05, 0.06);
    } else if (inside && height > -0.17) {
      float deep = -height / 0.17;
      float wave = sin(height * 210.0 + uDrift.x * 9.0) * 0.006 * (0.4 + deep);
      vec2 uv = markAt(vec2(place.x + wave, GROUND - height * 1.7));
      edge = vec3(texture(uMark, uv).r) * 0.20 * (1.0 - deep) * (1.0 - deep) *
             smoothstep(0.0, 0.5, uRise);
    }
    float reach = 0.92 * min(uRise * 1.8, 1.0);
    float along = 1.0 - smoothstep(0.0, max(reach, 0.001), abs(place.x));
    float off = abs(height) * unit;
    edge += (exp(-off * off * 1.6) * 0.62 + exp(-off * 0.42) * 0.16) * along;
  }

  if (uDark > 0.5) {
    c += uCanvas + edge * vec3(0.70, 0.83, 0.90) * (1.0 - 0.72 * min(c, vec3(1.0)));
  } else {
    // On paper the light is read the other way round: what a color carries is
    // what the other two lose.
    float peak = max(c.r, max(c.g, c.b));
    vec3 lost = (vec3(peak) - c) * 1.7 + peak * vec3(0.62, 0.40, 0.36);
    c = uCanvas * exp(-lost * 1.15);
    c = mix(c, vec3(0.06, 0.19, 0.27), min(edge * 1.25, 0.86));
  }
  if (uKey.x > 0.0 && reach < 2.2) {
    float blur = pixel / radius;
    float around = max(reach - 1.0, 0.0);
    vec3 lamp = uTone.a > 0.0 ? uTone.rgb
                : uDark > 0.5 ? vec3(0.72, 0.92, 1.0) : vec3(0.10, 0.42, 0.52);
    float lively = max(uPulse, uKey.z);
    if (uDark > 0.5) {
      c += lamp * uKey.x * exp(-around * 5.5) * (1.0 - body) * (0.050 + 0.05 * lively);
    } else {
      float below = length(k - vec2(0.0, -0.13));
      c *= 1.0 - uKey.x * (1.0 - body) * 0.15 * exp(-max(below - 0.94, 0.0) * 6.0);
    }
    if (body > 0.0) {
      float high = k.y * 0.5 + 0.5;
      float sides = bump(k.y, 0.34) * smoothstep(0.35, 1.0, abs(k.x));
      float rim = smoothstep(0.80, 1.0, reach);
      float lip = bump(reach - 0.972, 0.020 + blur);
      float inner = bump(reach - 0.90, 0.030);
      vec2 toward = k / max(reach, 0.001);
      float sun = 0.5 + 0.5 * dot(toward, normalize(vec2(-0.45, 0.89)));
      float lit = pow(sun, 3.0);
      float foot = pow(1.0 - sun, 5.0);
      // The pane of sky a polished dome mirrors near its top.
      float sky = smoothstep(-0.90, -0.86, -length(k / vec2(0.98, 1.0) - vec2(0.0, 0.02))) *
                  smoothstep(0.74, 0.90, length(k - vec2(0.0, -0.30)));
      sky *= smoothstep(0.05, 0.80, k.y);
      if (uDark > 0.5) {
        vec3 glass = mix(vec3(0.030, 0.042, 0.050), vec3(0.125, 0.155, 0.172), high * high);
        vec3 pane = c * 0.92 + glass;
        pane += lamp * (0.16 * sides + 0.10 * rim * rim) * (1.0 + 0.9 * lively);
        pane += vec3(0.92, 0.98, 1.0) *
                (lip * (0.16 + 0.80 * lit + 0.42 * foot + 0.55 * sides) +
                 inner * (0.05 + 0.10 * foot) + sky * 0.13);
        c = mix(c, pane, body);
      } else {
        vec3 glass = mix(vec3(0.835, 0.885, 0.905), vec3(1.0), smoothstep(0.0, 0.75, high));
        vec3 pane = mix(c, glass, 0.70);
        pane -= (vec3(1.0) - lamp) * (0.10 * sides + 0.09 * rim * rim) * (1.0 + 0.7 * lively);
        pane += sky * 0.22 + inner * 0.10 * foot;
        pane = mix(pane, vec3(0.17, 0.34, 0.40), lip * (0.34 + 0.34 * foot));
        pane += bump(reach - 0.935, 0.018) * lit * 0.35;
        c = mix(c, pane, body);
      }
      float sign_ = power(k / (1.0 - 0.05 * uKey.z));
      float mark_ = 1.0 - smoothstep(0.043 - blur, 0.043 + blur, sign_);
      float glow = exp(-max(sign_ - 0.043, 0.0) * 11.0) * (1.0 - mark_);
      if (uDark > 0.5) c += lamp * glow * body * (0.20 + 0.20 * lively) * uInk.a;
      c = mix(c, uInk.rgb, mark_ * body * uInk.a);
    }
    if (uRing.x > 0.0) {
      float off_ = reach - 1.15;
      float track = 1.0 - smoothstep(0.018, 0.018 + blur * 2.0, abs(off_));
      float at_ = fract(atan(k.x, k.y) / TAU);
      float done = 1.0 - smoothstep(uRing.x, uRing.x + blur, at_);
      vec2 tip = 1.15 * vec2(sin(uRing.x * TAU), cos(uRing.x * TAU));
      float cap = min(length(k - tip), length(k - vec2(0.0, 1.15)));
      done = max(done * track, 1.0 - smoothstep(0.030, 0.030 + blur * 2.0, cap));
      float spark = fract(at_ - uRun);
      float shine = pow(spark, 7.0) * (1.0 - smoothstep(0.955, 1.0, spark));
      float show = uKey.x * min(uPulse * 1.4, 1.0);
      vec3 paint = uTone.a > 0.0 ? uTone.rgb : uInk.rgb;
      c = mix(c, paint, show * track * 0.16);
      c = mix(c, mix(paint, lamp, 0.35), show * done);
      c = mix(c, uDark > 0.5 ? vec3(1.0) : lamp, show * track * shine * 0.85);
      float halo = exp(-abs(off_) * 13.0) * shine * show;
      c += (uDark > 0.5 ? lamp : lamp - vec3(1.0)) * halo * 0.30;
    }
  }
  float grain = fract(sin(dot(at, vec2(12.98, 78.23))) * 43758.5) - 0.5;
  fragColor = vec4(clamp(c + grain / 255.0, 0.0, 1.0), 1.0);
}
