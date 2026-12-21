// Shader Metal của lớp hiệu ứng hạt, dịch từ shader WebGL2 của bản web (SD.hatF, SD.xuongF, SD.lenF, SD.ghepF).
// Dịch lúc chạy bằng device.makeLibrary(source:) để máy build không cần bộ công cụ Metal riêng.

let LOP_MSL = #"""
#include <metal_stdlib>
using namespace metal;

// ---- chung (SD.chung) ----
static float md(float x, float y) { return x - y * floor(x / y); }
static float h1(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
static float n2(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f);
  return mix(mix(h1(i), h1(i + float2(1, 0)), f.x), mix(h1(i + float2(0, 1)), h1(i + float2(1, 1)), f.x), f.y); }
static float fb(float2 p) { float a = .5, s = 0.; for (int i = 0; i < 4; i++) { s += a * n2(p); p = p * 2.03 + float2(17.1, 9.2); a *= .5; } return s; }
static float3 hue(float h) { return clamp(abs(fract(h + float3(0, 2. / 3., 1. / 3.)) * 6. - 3.) - 1., 0., 1.); }
static float2x2 ro(float a) { float c = cos(a), s = sin(a); return float2x2(float2(c, -s), float2(s, c)); }
static float sm(float a, float b, float x) { float t = clamp((x - a) / (b - a), 0., 1.); return t * t * (3. - 2. * t); }

static float seg(float2 p, float2 a, float2 b) { float2 e = b - a, w = p - a; return length(w - e * clamp(dot(w, e) / dot(e, e), 0., 1.)); }
static float star(float2 p, float n, float m) { float an = 3.14159 / n, en = 3.14159 / m; float2 ac = float2(cos(an), sin(an)), ec = float2(cos(en), sin(en));
  float bn = md(atan2(p.x, p.y), 2. * an) - an; p = length(p) * float2(cos(bn), abs(sin(bn))); p -= ac; p += ec * clamp(-dot(p, ec), 0., ac.y / ec.y); return length(p) * sign(p.x); }
static float heart(float2 p) { p.y = -p.y; p = p * 1.12 + float2(0, .48); p.x = abs(p.x);
  if (p.y + p.x > 1.) return length(p - float2(.25, .75)) - .3535;
  float2 q = p - .5 * max(p.x + p.y, 0.);
  return sqrt(min(dot(p - float2(0, 1), p - float2(0, 1)), dot(q, q))) * sign(p.x - p.y); }

// ---- hạt và hình lớn (SD.hatV / SD.hatF) ----
struct Hat { float4 a; float4 b; float4 c; float4 d; };   // a: x y w h (ô), b: góc, kiểu; c: màu, độ đậm; d: tuổi, cộng sáng, hạt giống, lật
struct HatRa { float4 pos [[position]]; float2 p; float4 C [[flat]]; float4 D [[flat]]; float K [[flat]]; };
struct Chung { float4 U; float2 R; float T; float pad; };

vertex HatRa hatV(uint vid [[vertex_id]], uint iid [[instance_id]], const device Hat* H [[buffer(0)]], constant Chung& u [[buffer(1)]]) {
  float2 q = float2((vid & 1) ? 1. : -1., (vid & 2) ? 1. : -1.);
  Hat h = H[iid];
  HatRa o; o.p = q; o.C = h.c; o.D = h.d; o.K = h.b.y;
  float2 s = q * h.a.zw; float co = cos(h.b.x), si = sin(h.b.x); s = float2(s.x * co - s.y * si, s.x * si + s.y * co);
  float2 w = (h.a.xy + s) * u.U.x + u.U.yz;
  o.pos = float4(w.x / u.R.x * 2. - 1., 1. - w.y / u.R.y * 2., 0, 1);
  return o;
}

fragment float4 hatF(HatRa in [[stage_in]], constant Chung& u [[buffer(1)]]) {
  float2 p = in.p; float4 C = in.C, D = in.D; float T = u.T;
  float d = length(p), t = D.x, s = D.z, an = atan2(p.y, p.x); float3 c = C.rgb, col = c; float al = 0., k = 0.; float3 e = float3(0); int K_ = int(in.K + .5);
  float ed = sm(1., .75, d);
  if (K_ == 0) { k = exp(-d * d * 26.) * 1.7 + exp(-d * 4.6) * .42 * ed; e = mix(c, float3(1), clamp(exp(-d * d * 40.) * 1.1, 0., .92)) * k; al = 0.; }
  else if (K_ == 1) { float x = abs(p.x), y = abs(p.y), w = exp(-x * 30.) * exp(-y * 3.4) + exp(-y * 30.) * exp(-x * 3.4); float2 r = abs(ro(.785) * p); w += .35 * (exp(-r.x * 34.) * exp(-r.y * 7.) + exp(-r.y * 34.) * exp(-r.x * 7.)); float tw = .6 + .4 * sin(T * 11. + s * 40.); k = (w * 1.5 + exp(-d * d * 60.) * 2.) * tw * ed; e = mix(c, float3(1), clamp(k * .7, 0., .85)) * k; }
  else if (K_ == 2) { float u2 = p.x * .5 + .5; k = exp(-p.y * p.y * mix(90., 12., u2)) * pow(u2, 1.7) * sm(1., .86, u2) * 1.5; e = mix(c, float3(1), pow(u2, 5.) * .8) * k; }
  else if (K_ == 3) { float2 q = p * 1.05; q.y += .1; float w = .62 * sqrt(max(0., 1. - pow(abs(q.y * .98 - .12), 2.2))) * (1. - .45 * q.y * .5 - .1); float f = sm(w, w - .06, abs(q.x)) * (1. - sm(.80, .86, q.y + .12 - abs(q.x) * .55)) * sm(-1.02, -.95, q.y); float ve = exp(-abs(q.x) * 16.) * .22 + .10 * sin(abs(q.x) * 40. - q.y * 9.) * .4; float li = .78 + .34 * cos(D.w) + q.x * .22 * sin(D.w); col = mix(c * .72 + float3(.16, .02, .07), mix(c, float3(1), .55), sm(-1., .9, q.y)) * li + ve * float3(1, .75, .8); al = f; }
  else if (K_ == 4) { float w = .5 * (1. - p.y * p.y) * (1. + .25 * p.y); float f = sm(w, w - .05, abs(p.x)); float v = exp(-abs(p.x) * 38.) + .5 * exp(-abs(fract((p.y + abs(p.x) * .9) * 3.4) - .5) * 13.) * sm(0., .08, abs(p.x)); col = mix(c * .62, mix(c, float3(1, .95, .6), .35), .5 + .5 * p.x * sign(cos(D.w)) + .2 * p.y) * (.82 + .3 * cos(D.w)) + v * .2; al = f; }
  else if (K_ == 5) { float a6 = md(an + 3.14159 / 6., 3.14159 / 3.) - 3.14159 / 6.; float2 q = float2(cos(a6), abs(sin(a6))) * d; float l = seg(q, float2(0), float2(.86, 0)); l = min(l, seg(q, float2(.34, 0), float2(.50, .17))); l = min(l, seg(q, float2(.56, 0), float2(.74, .18))); l = min(l, abs(q.x - .2) + step(.13, q.y) * 9.); k = sm(.055, .018, l) + exp(-l * 15.) * .35 * ed; e = mix(c, float3(1), .6) * k; al = sm(.055, .02, l) * .6; }
  else if (K_ == 6) { float f = star(p * 1.18, 5., 3.1); al = sm(.02, -.03, f); float b5 = abs(md(an + 1.5708, 1.2566) - .6283); col = mix(c * .75, mix(c, float3(1), .6), sm(.0, .63, b5) * .6 + .4 * (.5 - .5 * p.y)); col += exp(-abs(f + .1) * 22.) * .25; e = c * exp(-max(f, 0.) * 7.) * .35 * ed * (1. - al); }
  else if (K_ == 7) { float fl = cos(D.w); float2 q = abs(p) / float2(.62, max(.08, abs(fl)) * .9); al = sm(1., .9, max(q.x, q.y)); col = c * (.62 + .5 * abs(fl)) + pow(abs(sin(D.w * 1.)), 18.) * .55; }
  else if (K_ == 8) { float r = sm(.93, .88, d), ri = pow(d, 5.) * r; float3 ir = .55 + .45 * cos(6.283 * (d * 1.4 + p.y * .35 + s + float3(0, .33, .67)) + T * .8); e = (ir * ri * .85 + c * ri * .35 + c * .05 * r); float h = exp(-dot(p - float2(-.38, -.42), p - float2(-.38, -.42)) * 38.) * 1.2 + exp(-dot(p - float2(.4, .45), p - float2(.4, .45)) * 70.) * .45; e += h * r; al = .10 * r; }
  else if (K_ == 9) { float f = fb(p * 1.9 + s * 31. + float2(0, T * .35)); k = sm(.95, .1, d + (.5 - f) * .95); al = k * .62; col = c * (.7 + .55 * f); }
  else if (K_ == 10) { float2 q = p; q.x += (fb(float2(q.x * 2. + s * 9., q.y * 1.8 + T * 3.2)) - .45) * .55 * (1. - q.y) * .8; float w = .46 * sqrt(max(0., (.92 - q.y))) * sm(-1., .35, q.y) * 1.1; float f = sm(w, w * .25, abs(q.x)); float hot = sm(.1, .95, f * (q.y * .5 + .62)); e = (mix(c * float3(1.15, .55, .35), mix(c, float3(1, .92, .62), .75), hot) * f * 1.15 + float3(1, .95, .8) * pow(hot, 4.) * .7); al = f * .25; }
  else if (K_ == 11) { float2 q = p; q.y -= .18; float w = .56 * sqrt(max(0., 1. - q.y * q.y)) * sm(-1.15, .25, q.y); float f = sm(w, w - .06, abs(q.x)) * step(-1., q.y); float ri = sm(w - .3, w, abs(q.x)); col = mix(mix(c, float3(1), .25) * .75, mix(c, float3(1), .75), ri * .6 + sm(.2, .9, q.y) * .3); e = exp(-dot(q - float2(-.2, -.05), q - float2(-.2, -.05)) * 46.) * float3(1.1) * f; al = f * .72; }
  else if (K_ == 12) { float f = heart(p); al = sm(.02, -.03, f); col = mix(c * .72, mix(c, float3(1), .35), .55 - .55 * p.y) + exp(-dot(p - float2(-.36, -.34), p - float2(-.36, -.34)) * 24.) * .75; e = c * exp(-max(f, 0.) * 6.5) * .4 * ed * (1. - al); }
  else if (K_ == 13) { float fl = .25 + .75 * abs(cos(D.w)); float2 q = float2(abs(p.x) / fl, p.y); float A = length((ro(-.65) * (q - float2(.46, -.28))) / float2(.50, .33)) - 1., B = length((ro(.75) * (q - float2(.34, .38))) / float2(.36, .25)) - 1.; float f = min(A, B); al = sm(.04, -.06, f); col = mix(mix(c, float3(1), .5), c * .55, sm(-.75, -.08, f)); col = mix(col, float3(1), sm(.14, .08, length(q - float2(.66, -.46))) * .8); float bo = sm(.07, .02, length(float2(p.x, p.y * .28))); col = mix(col, float3(.12, .08, .16), bo); al = max(al, bo); e = c * exp(-max(f, 0.) * 4.) * .35 * ed * (1. - al); }
  else if (K_ == 14) { float f = length(ro(.35) * (p - float2(-.22, .52)) / float2(.34, .25)) - 1.; float st = max(abs(p.x - .07) - .05, abs(p.y + .15) - .66); float2 q = p - float2(.07, -.8); float fl = abs(q.y - q.x * .9 - .02) - .10 * (1. - q.x); fl = max(fl, max(-q.x, q.x - .46)); k = max(sm(.06, -.06, f), max(sm(.03, -.02, st), sm(.03, -.02, fl))); al = k; col = mix(c, float3(1), .35); e = c * exp(-max(min(f * .3, min(st, fl)), 0.) * 8.) * .4 * ed * (1. - k); }
  else if (K_ == 15) { float f = abs(p.x) * 1.75 + abs(p.y) - .95; al = sm(.02, -.03, f); float fa = p.x > 0. ? (p.y > -.2 ? .55 : .9) : (p.y > -.2 ? .75 : 1.15); col = c * fa + .18; col += exp(-abs(p.x) * 40.) * .35 + pow(.5 + .5 * sin(T * 3. + s * 20. + p.y * 3.), 14.) * .6; e = c * exp(-max(f, 0.) * 6.) * .35 * ed * (1. - al); }
  else if (K_ == 16) { float fl = max(.12, abs(cos(D.w))); float2 q = float2(p.x / fl, p.y); float r = length(q); al = sm(.92, .86, r); float g = pow(.5 + .5 * sin(p.x * 3. + p.y * 2. + D.w * 2.), 3.); col = mix(float3(.72, .40, .06), float3(1, .83, .30), .5 - .5 * q.y * .8 + g * .35); col = mix(col, float3(1, .95, .65), sm(.10, .0, abs(r - .76)) * .6 + g * .35); col *= .8 + .35 * fl; }
  else if (K_ == 17) { float2 q = p; float w = .52 + .16 * (1. - pow(abs(q.y), 2.)) - .1 * q.y; float f = sm(w, w - .06, abs(q.x)) * sm(.82, .76, abs(q.y)); float in_ = exp(-dot(q - float2(0, .45), q - float2(0, .45)) * 2.2); col = mix(c * .45, mix(c, float3(1, .93, .6), .65) * 1.25, in_); col *= .86 + .14 * cos(q.x * 13.); al = f; e = c * exp(-d * 2.4) * .38 * ed * (1. - f) + float3(1, .8, .4) * in_ * f * .35; }
  else if (K_ == 18) { float m = max(abs(p.x), abs(p.y)); float f = step(m, .56); col = mix(c, float3(1), step(.0, -.12 - max(p.x, p.y)) * .55); col *= 1. - .35 * step(.34, max(p.x, p.y)); al = f; e = c * exp(-max(m - .56, 0.) * 8.) * .28 * (1. - f) * ed; }
  else if (K_ == 19) { float f = fb(float2(an * 1.6, s * 20.)) * .5 + fb(p * 4. + s * 9.) * .22; float g = d - .35 - f * .75; al = sm(.03, -.05, g) * .92; col = c * (.72 + .4 * sm(-.25, 0., g)); }
  else if (K_ == 20) { float2 q = ro(.25 * p.y) * p; float w = .27 * sqrt(max(0., 1. - q.y * q.y)) * (1. + .35 * q.y); float f = sm(w, w - .10, abs(q.x) + .035 * sin(q.y * 46. + abs(q.x) * 22.)); float ra = exp(-abs(q.x) * 55.); col = mix(c, float3(1), .55) * (.82 + .2 * sin(q.y * 60. - abs(q.x) * 36.) * .5) + ra * .3; al = max(f, ra * step(q.y, 1.) * step(-.98, q.y)) * .94; }
  else if (K_ == 21) { float l = sm(.03, .0, abs(p.x + sin(p.y * 3.) * .04)) * step(-.25, p.y) * step(p.y, .85); float2 q = p - float2(0, -.28); float a = atan2(q.x, -q.y), r = length(q); float ry = pow(.5 + .5 * cos(a * 18.), 9.) * sm(.66, .3, r) * step(abs(a), 1.75); k = l * .6 + ry + exp(-dot(p - float2(0, .85), p - float2(0, .85)) * 130.); e = mix(c, float3(1), .7) * k * .95; al = k * .25; }
  else if (K_ == 22) { float2 q = float2(p.x / max(.45, abs(cos(D.w))), p.y); float r = length(q), a = atan2(q.y, q.x), R = .50 + .40 * pow(abs(cos(a * 2.5)), .7); al = sm(.03, -.04, r - R); col = mix(c * .78, mix(c, float3(1), .5), sm(.25, .85, r)) - .10 * exp(-abs(sin(a * 2.5)) * 9.) * step(r, R); float ce = sm(.27, .22, r); col = mix(col, float3(1, .80, .25) * (.85 + .3 * h1(floor(q * 14.))), ce); e = c * exp(-max(r - R, 0.) * 6.) * .3 * ed * (1. - al); }
  else if (K_ == 23) { float st = sm(.05, .015, abs(p.x + .10 * sin(p.y * 2.2))) * step(-.5, p.y) * step(p.y, .97); float g = 0., hi = 0.; for (int i = 0; i < 9; i++) { float fi = float(i), sd = md(fi, 2.) * 2. - 1.; float2 o2 = float2(i == 8 ? 0. : sd * .17 - .02, -.88 + fi * .125 + (i == 8 ? -1.02 : 0.)); float2 w = ro(i == 8 ? 0. : sd * .5) * (p - o2); float f = length(w / float2(.115, .20)); g = max(g, sm(1., .85, f)); hi = max(hi, sm(1., .0, length((w + float2(.03, .05)) / float2(.09, .16)))); } al = max(g, st); col = mix(c * .70, mix(c, float3(1, .96, .7), .55), hi * .8 + .15); e = c * exp(-d * 3.5) * .22 * ed * (1. - al); }
  else if (K_ == 24) { float2 q = p - float2(0, .66); float r = length(q), a = atan2(q.x, -q.y), R = 1.26 + .05 * cos(a * 15.); float f = sm(.03, -.03, r - R) * sm(.80, .75, abs(a)); float ba = sm(.02, -.02, max(abs(p.x) - .26, abs(p.y - .66) - .14)); float ri = .5 + .5 * cos(a * 15.); al = max(f, ba); col = mix(c * .70, mix(c, float3(1), .62), ri * .75) * (.74 + .36 * r / 1.26); col += .12 * sm(.06, 0., abs(fract(r * 2.6) - .5) - .42); e = c * exp(-d * 3.) * .22 * ed * (1. - al); }
  else if (K_ == 25) { float2 q = p; float ax = abs(q.x); float b = sm(.02, -.02, length(q) - .50); float w = .07 + (ax - .40) * .80; float wr = sm(.03, -.02, abs(q.y) - w) * step(.40, ax) * sm(.98, .94, ax + .05 * cos(q.y * 26.)); float sw = sm(-.15, .15, sin(atan2(q.y, q.x) * 3. + length(q) * 8.)); al = max(b, wr); float3 bo = mix(c, float3(1, .97, .98), sw * .85) * (1.06 - .5 * length(q - float2(-.12, -.14))); bo += exp(-dot(q - float2(-.18, -.22), q - float2(-.18, -.22)) * 60.) * .7; float3 gi = mix(c, float3(1), .35) * (.8 + .25 * cos(q.y / max(w, .05) * 9.)); col = mix(gi, bo, b); e = c * exp(-max(length(q) - .5, 0.) * 5.) * .3 * ed * (1. - al); }
  else if (K_ == 26) { float2 q = p - float2(0, .16); float bx = length(max(abs(q) - float2(.74, .40), 0.)) - .07; float2 u2 = float2(abs(p.x) - .36, p.y + .40); float nu = length(max(abs(u2) - float2(.17, .14), 0.)) - .04; float f = sm(.02, -.02, bx), n = sm(.02, -.02, nu); al = max(f, n); col = c * (.80 + .25 * sm(.5, -.4, q.y)); col = mix(col, mix(c, float3(1), .35) * 1.04, n * (1. - f)); col += sm(.06, .0, abs(q.y + .40)) * f * .35 + sm(.05, 0., abs(u2.y + .14)) * n * .35; col -= sm(.05, .0, abs(abs(q.x) - .76)) * f * .10; e = c * exp(-max(min(bx, nu), 0.) * 6.) * .28 * ed * (1. - al); }
  else if (K_ == 27) { float2 q = float2(p.x / .86, (p.y - .12) / .94); float ca = sm(.02, -.03, length(q) - 1.) * sm(.16, .10, p.y + .05 * cos(p.x * 4.)); float w = .22 + .10 * sm(.1, .9, p.y); float st = sm(.03, -.02, abs(p.x) - w) * step(.05, p.y) * sm(.92, .86, p.y); al = max(ca, st); float3 sc = mix(float3(1, .94, .84), c, .15) * (.80 + .25 * sm(-.3, .2, -abs(p.x + .05))); float do_ = sm(.17, .12, length(p - float2(-.38, -.18))) + sm(.20, .15, length(p - float2(.08, -.44))) + sm(.15, .10, length(p - float2(.48, -.14))); float3 cc = mix(c * .75, mix(c, float3(1), .4), sm(.2, -.8, p.y)); cc = mix(cc, float3(1, .98, .92), clamp(do_, 0., 1.) * .95); col = mix(sc, cc, ca); e = c * exp(-d * 2.6) * .40 * ed * (1. - al); }
  else if (K_ == 28) { float2 q = p - float2(0, .55); float3 A = c; float a0 = 0.; for (int i = 0; i < 7; i++) { float fi = float(i), g = i < 2 ? 1.18 : i < 4 ? .74 : i < 6 ? .36 : 0.; float sd = md(fi, 2.) * 2. - 1.; if (i == 6) sd = 0.; float2 w = ro(sd * g) * q; float L = i < 2 ? 1.02 : 1.32; float y = -w.y / L; float ww = .27 * sqrt(max(0., 1. - pow(abs(y * 2. - 1.05), 2.2))); float f = sm(ww, ww - .05, abs(w.x)) * step(0., y) * step(y, 1.02); float3 k2 = mix(mix(float3(1, .95, .93), c, .35), c * .92, y * y) * (.86 + .04 * fi); k2 += exp(-abs(abs(w.x) - ww) * 40.) * .12; A = mix(A, k2, f); a0 = max(a0, f); } al = a0; col = A; e = c * exp(-d * 2.8) * .34 * ed * (1. - al) + float3(1, .85, .4) * exp(-dot(p - float2(0, .15), p - float2(0, .15)) * 14.) * .25 * al; }
  else if (K_ == 29) { float f = max(length(p) - .82, -(length(p - float2(.40, -.16)) - .70)); al = sm(.02, -.03, f); col = mix(c, float3(1, .98, .88), .55) * (.80 + .3 * sm(.6, -.7, p.x + p.y * .4)); col -= .10 * sm(.12, .08, length(p - float2(-.55, .15))) + .08 * sm(.09, .05, length(p - float2(-.35, .50))); e = c * exp(-max(f, 0.) * 5.) * .5 * ed * (1. - al); }
  else if (K_ == 54) { float g = 1. - pow(1. - min(1., t * 2.2), 3.), ou = 1. - sm(.6, 1., t); float2 q = ro(.35 - .5 * g) * p / max(.05, g); float f = max(length(q) - .62, -(length(q - float2(.30, -.12)) - .53)); float b = sm(.015, -.02, f); k = b * (.62 + .25 * fb(q * 5. + s)) + exp(-max(f, 0.) * 7.) * .55; k += exp(-pow((length(q) - .88) / .02, 2.)) * .5; float sp = step(.988, h1(floor(ro(T * .1) * p * 26.) + s)) * ed; e = mix(c, float3(1, .97, .85), b * .7) * k * ou * ed + sp * ou * .8; al = b * .45 * ou; }
  else if (K_ == 55) { float g = 1. - pow(1. - min(1., t * 2.), 3.), ou = 1. - sm(.55, 1., t); float R = .86 * g; float a = an * 2. + d / max(g, .05) * 7.5 - T * 1.6 - (1. - g) * 6.; float w = sm(-.2, .2, sin(a)); float b = sm(.015, -.015, d - R); col = mix(c, float3(1, .96, .98), w * .9) * (1.08 - .35 * d); col += .35 * exp(-pow((d - R * .93) / .03, 2.)); al = b * .66 * ou; e = c * exp(-max(d - R, 0.) * 9.) * .45 * ou * ed; }
  // ---- hình lớn ----
  else if (K_ == 30) { float g = 1. - pow(1. - t, 2.6), r = g * .86, w = mix(.11, .016, g); float x = (d - r) / w; k = (exp(-x * x) * 1.25 + exp(-abs(d - r) * 9.) * .32 * sm(1., .8, d) + .14 * sm(r, r * .2, d) * (1. - g)) * pow(1. - t, 1.25); e = mix(c, float3(1), exp(-x * x) * .55) * k; }
  else if (K_ == 31) { float g = 1. - pow(1. - t, 2.2), f = fb(float2(an * 2.2 + s * 7., d * 5. - T * 2.6)), f2 = fb(p * 5. + T); float r = g * .72 + (f - .45) * .24; float w = mix(.16, .07, g); float x = abs(d - r) / w; k = exp(-x * x * .8) * (.55 + f2 * 1.1) * pow(1. - t, 1.1) * ed; e = mix(c * float3(1.1, .6, .4), float3(1, .9, .6), clamp(k * k, 0., 1.)) * k * 1.5; }
  else if (K_ == 32) { float g = 1. - pow(1. - t, 2.); for (int i = 0; i < 4; i++) { float r = g * (.9 - float(i) * .2) - float(i) * .02; if (r > 0.) { float x = (d - r) / .026; k += exp(-x * x) * (1. - float(i) * .2); } } float lit = .5 + .5 * sin(an * 1. + 2.4); e = mix(c, float3(1), .55) * k * (.35 + 1.0 * lit * lit) * pow(1. - t, 1.2); al = k * .05; }
  else if (K_ == 33) { float in_ = sm(0., .28, t), ou = 1. - sm(.62, 1., t), sc = mix(.55, 1., 1. - pow(1. - min(1., t * 2.4), 3.)); float2 q = p / sc; d = length(q); float a1 = atan2(q.y, q.x) + T * .7, a2 = atan2(q.y, q.x) - T * .9; float ln = .013;
    k += sm(ln, 0., abs(d - .92)) + .8 * sm(ln, 0., abs(d - .80)) + .7 * sm(ln, 0., abs(d - .44));
    float tk = sm(.08, .02, abs(fract(a1 / 6.28318 * 36.) - .5) - .0) * step(.82, d) * step(d, .90); k += tk * .9;
    float ru = step(.5, h1(floor(float2(a2 / 6.28318 * 28., (d - .5) * 22.)) + s * 9.)) * step(.50, d) * step(d, .58) * step(.2, fract(a2 / 6.28318 * 28.)) * 1.; k += ru * .55;
    for (int i = 0; i < 2; i++) { float2 w = ro(T * .5 + float(i) * 3.14159) * q; float aa = md(atan2(w.x, w.y) + 1.0472, 2.0944) - 1.0472; k += sm(ln * 1.1, 0., abs(length(w) * cos(aa) - .40)) * step(d, .81); }
    float sw = step(fract((atan2(q.y, q.x) + 1.57) / 6.28318), in_ * 1.02); k *= sw * ou; k += exp(-abs(d - .92) * 11.) * .16 * ou * in_ * step(d, 1.) + exp(-d * d * 9.) * .35 * ou * in_; e = mix(c, float3(1), .42) * k * 1.15 * sm(1.06, .98, length(p)); }
  else if (K_ == 34) { float g = 1. - pow(1. - min(1., t * 1.9), 3.), ou = 1. - sm(.55, 1., t); float3 A = float3(0); float a = 0.; for (int L = 0; L < 3; L++) { float fl = float(L), n = 8. - fl * 1.5; n = floor(n); float R = (.95 - .27 * fl) * g; float aa = an + fl * .4 + (1. - g) * 1.4 + s; float m = md(aa, 6.28318 / n) - 3.14159 / n; float2 q = float2(cos(m), sin(m)) * d; float w = .235 * R * sqrt(max(0., 1. - pow(abs(q.x / R * 2. - 1.), 2.1))) * 1.15; float f = sm(w, w - .02, abs(q.y)) * step(q.x, R); float3 cc = mix(mix(c, float3(1), .18 + .25 * fl), c * .55, sm(R * .95, 0., q.x) * .8) + exp(-abs(q.y) * 50.) * .14; cc *= .86 + .2 * sm(0., w, abs(q.y)); A = mix(A, cc, f); a = max(a, f); } float ce = sm(.17 * g, .14 * g, d); A = mix(A, float3(1, .84, .35) * (1. - .25 * h1(floor(p * 60.))), ce); a = max(a, ce); col = A; al = a * ou * .97; e = c * exp(-d * 3.2) * .5 * ou * ed; }
  else if (K_ == 35) { float a = an + T * .35 + s, r = pow(.5 + .5 * cos(a * 9. + sin(T * .7) * .6), 3.) * .7 + pow(.5 + .5 * cos(a * 14. - T * .5), 6.) * .5; k = r * pow(max(0., 1. - d), 1.5) * sm(0., .16, d) * sm(0., .2, t) * pow(1. - t, 1.1) * 1.35 + exp(-d * d * 22.) * (1. - t) * .9; e = mix(c, float3(1), .30 * (1. - d)) * k; }
  else if (K_ == 36) { float g = 1. - pow(1. - min(1., t * 3.2), 3.), u2 = p.y * .5 + .5, ou = pow(1. - t, 1.4); float w = mix(.12, .42, g) * (1. - .35 * t); float st = .65 + .5 * n2(float2(p.x * 13. + s * 9., p.y * 1.5 + T * 3.4)); k = (exp(-pow(p.x / w, 2.) * 1.6) * st * .9 + exp(-pow(p.x / (w * .22), 2.)) * .95) * sm(1. - g * 1.05, 1.12 - g * .9, u2) * sm(1., .93, u2) * pow(u2, .7) * ou; e = mix(c, float3(1), exp(-pow(p.x / (w * .3), 2.)) * .7) * k * 1.25; }
  else if (K_ == 37) { float g = sm(0., .3, t) * (1. - sm(.6, 1., t)); float a = an - log(d + .04) * 2.6 * -1. - T * 3.2; float ar = pow(.5 + .5 * cos(a * 2.), 2.2); float f = fb(float2(a * 1.2, d * 6.) + s); k = (ar * (.35 + f * 1.2) * exp(-d * 2.4) * 1.6 + exp(-d * d * 36.) * 1.6) * ed * g; float sp = step(.987, h1(floor(ro(T * .8) * p * 34.) + s)) * ar * ed; e = mix(c, float3(1), exp(-d * 6.) * .8) * k + sp * g * 1.1; }
  else if (K_ == 38) { float g = 1. - pow(1. - min(1., t * 2.2), 3.), ou = 1. - sm(.6, 1., t); float2 q0 = ro(s + .25 * T) * p; float A0 = atan2(q0.y, q0.x), a6 = md(A0 + .5236, 1.0472) - .5236; float2 q = float2(cos(a6), abs(sin(a6))) * d; float l = seg(q, float2(0), float2(.92 * g, 0)) - .004; for (int i = 0; i < 4; i++) { float x = (.24 + .17 * float(i)); float L = .27 * (1. - .55 * abs(float(i) - 1.2) * .5) * g; if (x < .9 * g) l = min(l, seg(q, float2(x, 0), float2(x, 0) + float2(.5, .866) * L)); } l = min(l, abs(q.x * .95 + q.y * .2 - .19 * g)); k = sm(.018, .003, l) * 1.15 + exp(-l * 22.) * .42; e = mix(c, float3(1), sm(.02, .0, l) * .75) * k * ou * ed; }
  else if (K_ == 39) { float g = 1. - pow(1. - t, 2.2); for (int i = 0; i < 3; i++) { float fi = float(i), tt = floor(T * 22. + fi * 3.); float r = g * (.78 - .07 * fi) + (fb(float2(an * 3.4 + fi * 5., tt * 1.7 + s)) - .46) * .30 + (n2(float2(an * 15., tt)) - .5) * .07; float x = abs(d - r); k += exp(-x * 60.) * 1.1 + exp(-x * 12.) * .16; } k *= pow(1. - t, .8) * ed * (.6 + .4 * step(.3, h1(float2(floor(T * 26.), s)))); e = mix(c, float3(1), clamp(k * .6, 0., .9)) * k * 1.25; }
  else if (K_ == 40) { float g = 1. - pow(1. - min(1., t * 1.7), 3.), ou = 1. - sm(.45, 1., t); float f = fb(float2(an * 1.4 + s * 11., s * 3.)) * .42 + fb(p * 3.4 + s * 5.) * .28 + n2(float2(an * 9., s * 8.)) * .10; float x = d - g * (.45 + f * .62); float body = sm(.015, -.02, x), rim = sm(-.10, -.005, x) * body; al = (body * .42 + rim * .45) * ou; col = c * (.95 - .35 * rim) + .06 * fb(p * 9.); }
  else if (K_ == 41) { k = (exp(-d * d * 5.) * 1.1 + exp(-d * d * 40.) * 1.3) * pow(1. - t, 2.) * ed; e = mix(c, float3(1), exp(-d * d * 14.) * .8) * k; }
  else if (K_ == 42) { float g = 1. - pow(1. - t, 2.4), r = g * .84, x = (d - r) / .15; float3 hh = hue(clamp(x * .42 + .5, 0., .83)); k = sm(1., .55, abs(x)) * pow(1. - t, 1.15); e = (hh * .85 + .22) * k * 1.1 * ed; }
  else if (K_ == 43) { float g = 1. - pow(1. - t, 2.5), f = fb(float2(an * 2.8, s * 9.) + p * 2.2); float x = d - g * .72 - (f - .5) * .28; k = sm(.21, .0, abs(x)) * (.35 + f) * pow(1. - t, 1.3) * ed; al = k * .7; col = c * (.65 + .6 * f); }
  else if (K_ == 44) { float g = 1. - pow(1. - t, 2.); float2 q = p * 5.2; float2 r = float2(1., 1.732), h = r * .5; float2 a = q - r * floor(q / r) - h, b = (q - h) - r * floor((q - h) / r) - h; float2 gv = dot(a, a) < dot(b, b) ? a : b; float2 id = q - gv; float2 ab = abs(gv); float he = .5 - max(dot(ab, normalize(r)), ab.x); float di = length(id) / 5.2; float wv = exp(-pow((di - g * .95) / .17, 2.)); k = (sm(.07, .01, he) * 1.1 + .16) * wv * (1. - t * .75) * ed; k += sm(.07, .01, he) * .16 * sm(g, g - .3, di) * (1. - t) * ed; e = mix(c, float3(1), .4 * sm(.05, .0, he)) * k * 1.35; }
  else if (K_ == 45) { float ou = pow(1. - t, 1.6); k = exp(-abs(p.y) * 70.) * exp(-abs(p.x) * 2.4) * 1.3 * ou + exp(-d * d * 50.) * 1.5 * ou; e = mix(c, float3(1), exp(-abs(p.x) * 5.) * .8) * k * sm(1., .8, abs(p.x)); }
  else if (K_ == 46) { float ou = sm(0., .16, t) * (1. - sm(.72, 1., t)); float y = p.y * .5 + .5; float wv = .36 + .16 * sin(p.x * 2.4 + T * .6 + s * 9.) + .07 * sin(p.x * 6.1 - T * .8); float st = .35 + 1.0 * pow(fb(float2(p.x * 8. + sin(y * 3. + T * .4) * .5, T * .35 + s)), 1.6); float up = (wv + .16 - y); k = sm(0., .045, up) * exp(-max(up, 0.) * 4.6) * st * 1.75; float3 c2 = mix(c, c.brg, sm(.05, .42, up) * .75); e = c2 * k * ou * sm(1., .65, abs(p.x)); }
  else if (K_ == 47) { float g = sm(0., .25, t) * (1. - sm(.7, 1., t)); float R = .30 * g; float a = an + T * 5. + 3. / (d + .2); float ar = .45 + .75 * fb(float2(a * 1.6, d * 9.)); float x = (d - R * 1.25) / .09; e = mix(c, float3(1, .95, .85), exp(-x * x * 3.)) * (exp(-abs(d - R * 1.2) * 9.) * ar * 1.5 * step(R, d)) * g * ed; al = sm(R + .02, R - .02, d) * .96; col = float3(.005, .0, .02); }
  else if (K_ == 48) { float2 q = (floor(p * 15.) + .5) / 15.; float dd = length(q), g = floor((1. - pow(1. - t, 2.)) * 10.) / 10.; k = step(abs(dd - g * .86), .075) * step(h1(floor(p * 15.) + s), 1.15 - t); float2 w = fract(p * 15.); k *= step(.08, w.x) * step(.08, w.y); al = k * (1. - t * .4) * .5; col = mix(c, float3(1), step(h1(floor(p * 15.) + 3.), .25) * .7); e = col * k * .65 * (1. - t); }
  else if (K_ == 50) { float g = 1. - pow(1. - t, 2.4); float f = heart(p / max(.05, g * 1.02)); float x = f * g / .045; k = (exp(-x * x) * 1.1 + exp(-abs(f * g) * 9.) * .3) * pow(1. - t, 1.2) * ed; e = mix(c, float3(1), exp(-x * x) * .45) * k; }
  else if (K_ == 51) { float g = 1. - pow(1. - t, 2.4); float f = star(ro(T * .4) * p / max(.05, g * .86), 5., 3.); float x = f * g / .035; k = (exp(-x * x) * 1.15 + exp(-abs(f * g) * 9.) * .28) * pow(1. - t, 1.2) * ed; e = mix(c, float3(1), exp(-x * x) * .5) * k; }
  else if (K_ == 52) { float g = 1. - pow(1. - min(1., t * 1.6), 3.), ou = 1. - sm(.6, 1., t); for (int L = 0; L < 4; L++) { float fl = float(L), n = 12. - fl * 2.; float R = (.96 - .2 * fl) * g; float m = md(an + fl * .26 + s + T * .12 * (md(fl, 2.) * 2. - 1.), 6.28318 / n) - 3.14159 / n; float2 q = float2(cos(m), abs(sin(m))) * d; float w = .17 * R * sqrt(max(0., 1. - pow(abs(q.x / R * 2. - 1.1), 2.))) * 1.25; float f = q.y - w; float ins = sm(.005, -.02, f) * step(q.x, R); k += sm(.016, .0, abs(f)) * step(q.x, R) * .8 + ins * (.10 + .28 * pow(q.x / max(R, .01), 3.)); } k += exp(-d * d * 50.) * 1.3 * g; e = mix(c, float3(1), clamp(k * .35, 0., .6)) * k * ou * ed; }
  else if (K_ == 53) { float g = 1. - pow(1. - min(1., t * 2.), 3.), ou = 1. - sm(.5, 1., t); for (int i = 0; i < 7; i++) { float fi = float(i), a = h1(float2(fi, s)) * .5 + fi * .8976 + s; float2 dr = float2(cos(a), sin(a)); float2 q = p; float L = (.6 + .35 * h1(float2(fi, s + 2.))) * g; float u2 = clamp(dot(q, dr), 0., L); float2 pr = dr * u2 + float2(-dr.y, dr.x) * (n2(float2(u2 * 9., fi * 7. + s * 30.)) - .5) * .2 * sm(0., .2, u2); float x = length(q - pr); float w = .022 * (1. - u2 / max(L, .01) * .8); k += sm(w, w * .3, x) + exp(-x * 24.) * .13; } e = mix(c, float3(1), clamp(k * .4, 0., .7)) * k * ou * ed; }
  float A = C.a; float3 rgb = min(max(col * al + e, 0.), float3(9.));
  if (!(rgb.r >= 0. && rgb.g >= 0. && rgb.b >= 0.)) rgb = float3(0);
  return float4(rgb * A, al * A * (1. - D.y));
}

// ---- quầng nhiều tầng (SD.xuongF / SD.lenF) ----
struct Toan { float4 pos [[position]]; float2 u; };
vertex Toan toanV(uint vid [[vertex_id]]) {
  float2 q = float2((vid & 1) ? 1. : -1., (vid & 2) ? 1. : -1.);
  Toan o; o.pos = float4(q, 0, 1); o.u = float2(q.x * .5 + .5, .5 - q.y * .5); return o;
}
struct Buoc { float2 h; float g; float pad; };
fragment float4 xuongF(Toan in [[stage_in]], texture2d<float> A [[texture(0)]], constant Buoc& b [[buffer(0)]]) {
  constexpr sampler sp(filter::linear, address::clamp_to_edge);
  float2 u = in.u, h = b.h;
  float4 s = A.sample(sp, u) * 4.;
  s += A.sample(sp, u + h * float2(-1, -1)) + A.sample(sp, u + h * float2(1, -1)) + A.sample(sp, u + h * float2(-1, 1)) + A.sample(sp, u + h * float2(1, 1));
  s /= 8.; return float4(min(s.rgb, float3(6.)), 1);
}
fragment float4 lenF(Toan in [[stage_in]], texture2d<float> A [[texture(0)]], constant Buoc& b [[buffer(0)]]) {
  constexpr sampler sp(filter::linear, address::clamp_to_edge);
  float2 u = in.u, h = b.h;
  float3 s = A.sample(sp, u + h * float2(-2, 0)).rgb + A.sample(sp, u + h * float2(2, 0)).rgb + A.sample(sp, u + h * float2(0, -2)).rgb + A.sample(sp, u + h * float2(0, 2)).rgb;
  s += 2. * (A.sample(sp, u + h * float2(-1, 1)).rgb + A.sample(sp, u + h * float2(1, 1)).rgb + A.sample(sp, u + h * float2(-1, -1)).rgb + A.sample(sp, u + h * float2(1, -1)).rgb);
  return float4(s / 12. * b.g, 1);
}

// ---- ghép lên bàn chơi (bản rút gọn của SD.ghepF: chỉ phần hạt và quầng, cảnh nền là các lớp UIKit bên dưới) ----
struct Ghep { float4 fl; float bl; float ep; float T; float pad; float2 R; float2 pad2; };
fragment float4 ghepF(Toan in [[stage_in]], texture2d<float> E [[texture(0)]], texture2d<float> B [[texture(1)]], texture2d<float> W [[texture(2)]], constant Ghep& g [[buffer(0)]]) {
  constexpr sampler sp(filter::linear, address::clamp_to_edge);
  float2 u = in.u;
  float4 e = max(E.sample(sp, u), 0.);
  float3 A = B.sample(sp, u).rgb, W2 = W.sample(sp, u).rgb;
  float lu = max(e.r, max(e.g, e.b)), che = max(clamp(e.a, 0., 1.), .82 * (1. - exp(-lu * 1.15)));
  float3 c = e.rgb * g.ep + A * g.bl * .62 + W2 * g.bl * .42 + g.fl.rgb * g.fl.a;
  float m = max(c.r, max(c.g, c.b));
  if (m > .82) { float n = .82 + .18 * (1. - exp(-(m - .82) / .30)); c = mix(c * (n / m), float3(n), clamp((m - 1.15) * .16, 0., .5)); }
  c += (h1(u * g.R + g.T) - .5) * .010 * che;
  return float4(max(c, 0.), che);
}

// ---- dải đuôi (daiV/daiF của web): mỗi đỉnh 10 số: x y (ô), u (0 đầu → 1 đuôi), v (-1..1), chất liệu, quãng, r g b, độ đậm ----
struct DaiRa { float4 pos [[position]]; float4 V; float4 C; };
vertex DaiRa daiV(uint vid [[vertex_id]], const device float* B [[buffer(0)]], constant Chung& u [[buffer(1)]]) {
    const device float* q = B + vid * 10;
    float2 w = float2(q[0], q[1]) * u.U.x + u.U.yz;
    DaiRa o; o.pos = float4(w.x / u.R.x * 2. - 1., 1. - w.y / u.R.y * 2., 0, 1);
    o.V = float4(q[2], q[3], q[4], q[5]); o.C = float4(q[6], q[7], q[8], q[9]);
    return o;
}
fragment float4 daiF(DaiRa in [[stage_in]], constant float4* D [[buffer(0)]]) {
    float T = D[0].w; float3 P1 = D[0].xyz;
    float u = in.V.x, v = in.V.y, L = in.V.w; int M = int(in.V.z + .5);
    float3 c = in.C.rgb, e = float3(0); float al = 0., k = 0., fa = pow(max(1. - u, 0.), 1.3) * sm(0., .05, u), av = abs(v);
    if (M == 0) { k = exp(-v * v * 5.) * .85 + exp(-v * v * 70.) * 1.25 * (1. - u); e = mix(c, float3(1), exp(-v * v * 40.) * (1. - u) * .8) * k * fa; }
    else if (M == 4) { float w = .78 * (1. - u * .5) + .10 * sin(L * 7. - T * 6.); float f = sm(w, w - .08, av); float ri = sm(w - .34, w - .03, av) * f;
        float ca = pow(max(.5 + .5 * sin(L * 8. - T * 4. + sin(v * 4. + L * 3.) * 1.4), 0.), 6.); al = f * .30 * fa;
        e = (mix(c, float3(1), .5) * (ri * .75 + ca * .45) + c * .25) * f * fa; e += exp(-(v + .38) * (v + .38) * 90.) * f * fa * .8; }
    else if (M == 6) { k = exp(-v * v * 4.) * .30; float2 g = float2(L * 9., v * 5.); float2 i = floor(g), f = fract(g) - .5; float r = h1(i);
        float tw = pow(max(.5 + .5 * sin(T * 7. + r * 60.), 0.), 4.); float2 of = (float2(h1(i + 3.), h1(i + 7.)) - .5) * .6; float x = length(f - of);
        k += step(.35, r) * exp(-x * x * 110.) * tw * 2.6 * (1. - av * .5); e = mix(c, float3(1), clamp(k * .6, 0., .85)) * k * fa; }
    else if (M == 8) { float f = fb(float2(L * 1.6 - T * .7, v * 1.7 + T * .35)); al = sm(1., .15, av + (.5 - f) * 1.1) * fa * .55; c = mix(c, float3(1), .35) * (.7 + .5 * f); }
    else if (M == 9) { float st = .35 + pow(max(fb(float2(L * 6. + T * .4, v * .6)), 0.), 1.5) * 1.8; float y = v * .5 + .5; k = sm(0., .10, y) * exp(-y * 2.6) * st * 1.7; e = mix(c, P1, sm(.1, .85, y) * .8) * k * fa; }
    else if (M == 13) { float s = L * 3.6, f = fract(s) - .5; float2 q = float2(f / 3.6 * 2., v * .30); float r = .085 * (1. - u * .55), x = length(q) - r;
        float b = sm(.012, -.012, x); al = b * pow(max(1. - u, 0.), .7); c = mix(c * .75, mix(c, float3(1), .75), sm(.07, .0, length(q + float2(.03, .03)))); e = in.C.rgb * exp(-max(x, 0.) * 24.) * .35 * fa; }
    else if (M == 14) { float2 g = float2(L * 7., v * 3.5); float2 i = floor(g), f = fract(g); float r = h1(i);
        k = step(r, 1.12 - u * 1.15) * step(abs((i.y + .5) / 3.5), 1.) * step(.07, f.x) * step(.07, f.y); c = mix(c, float3(1), step(h1(i + 4.), .22) * .65); al = k * .75 * (1. - u * .5); e = c * k * .45 * (1. - u); }
    else { float f = .5 + .5 * sin(L * 5. - T * 3. + v * 2.6); float w = sm(.92, .70, av); float sp = pow(max(f, 0.), 12.); float3 g = mix(c * .55, mix(c, float3(1), .45), f);
        al = w * fa * .55; c = g; e = (float3(1, .96, .85) * sp * .9 + in.C.rgb * .25) * w * fa; }
    float3 rr = c * al + e; if (!(rr.r >= 0. && rr.g >= 0. && rr.b >= 0.)) rr = float3(0);
    if (!(al >= 0.)) al = 0.;
    return float4(rr, al) * in.C.a;
}

"""#
