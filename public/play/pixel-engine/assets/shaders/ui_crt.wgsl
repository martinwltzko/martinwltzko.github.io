/*
  A pixelated radial-scanner (radar scope) treatment for a solid screen-space UI
  image. Runs entirely off the quad UV — no texture content required — so a plain
  white `UiImage::solid` becomes a chunky phosphor radar with a sweep line that
  rotates from the centre at a fixed rate.

  Uses the reflected per-material struct path: the engine reflects `CrtMaterial`
  with naga and packs each quad's `MaterialPropertyBlock` values by field name.
  Set them at runtime with e.g. `block.set_f32("_SweepSpeed", 0.25)` /
  `block.set_color("_ScopeColor", color)`.
*/
struct CrtMaterial {
    _Time: f32,            // elapsed seconds (animated each frame)
    _SweepSpeed: f32,      // sweep rate in revolutions per second
    _Pixelation: f32,      // pixel-grid resolution (cells across the disc)
    _RingCount: f32,       // number of concentric range rings
    _ScopeColor: vec4<f32>, // base phosphor color (rgb used)
    _GlowColor: vec4<f32>,  // sweep / ring glow color (rgb used)
};

@group(2) @binding(0)
var<storage, read> materials: array<CrtMaterial>;

struct Uniforms {
    projection: mat4x4<f32>,
}

@group(0) @binding(0)
var<uniform> uniforms: Uniforms;

struct VertexInput {
    @location(0) position: vec2<f32>,
    @location(1) uv: vec2<f32>,
}

struct InstanceInput {
    @location(2) min_pos: vec2<f32>,
    @location(3) max_pos: vec2<f32>,
    @location(4) uv_min: vec2<f32>,
    @location(5) uv_max: vec2<f32>,
    @location(6) color: vec4<f32>,
    @location(7) rot_sin_cos: vec2<f32>,
    @location(8) depth: f32,
    @location(9) fog: vec4<f32>,
    // Index into the per-material storage array; see SpriteInstance.
    @location(14) material_slot: u32,
}

struct VertexOutput {
    @builtin(position) clip_position: vec4<f32>,
    @location(0) uv: vec2<f32>,
    @location(1) color: vec4<f32>,
    @location(2) @interpolate(flat) material_slot: u32,
}

@vertex
fn vs_main(vertex: VertexInput, instance: InstanceInput) -> VertexOutput {
    var out: VertexOutput;

    let center = (instance.min_pos + instance.max_pos) * 0.5;
    let half_size = (instance.max_pos - instance.min_pos) * 0.5;
    let p = vertex.position * 2.0 - vec2<f32>(1.0, 1.0);
    let local = p * half_size;
    let s = instance.rot_sin_cos.x;
    let c = instance.rot_sin_cos.y;
    let rotated = vec2<f32>(c * local.x - s * local.y, s * local.x + c * local.y);
    let world_pos = center + rotated;

    out.uv = clamp(
        mix(instance.uv_min, instance.uv_max, vertex.uv),
        vec2<f32>(0.0, 0.0),
        vec2<f32>(1.0, 1.0),
    );
    out.clip_position = uniforms.projection * vec4<f32>(world_pos, 0.0, 1.0);
    let z = clamp((32767.0 - instance.depth) / 65535.0, 0.0, 1.0);
    out.clip_position.z = z * out.clip_position.w;
    out.color = instance.color;
    out.material_slot = instance.material_slot;
    return out;
}

@group(1) @binding(0)
var t_texture: texture_2d<f32>;
@group(1) @binding(1)
var s_texture: sampler;

const PI: f32 = 3.14159265359;
const TWO_PI: f32 = 6.28318530718;

fn wrap_two_pi(x: f32) -> f32 {
    return x - TWO_PI * floor(x / TWO_PI);
}

// A contact that flashes when the sweep line crosses it, then fades over a full
// revolution — the classic radar "blip". `pos` is in centred [-1, 1] space.
fn blip(p: vec2<f32>, pos: vec2<f32>, sweep: f32, glow: vec3<f32>) -> vec3<f32> {
    let dot_mask = smoothstep(0.07, 0.0, length(p - pos));
    let behind = wrap_two_pi(sweep - wrap_two_pi(atan2(pos.y, pos.x)));
    let flash = pow(1.0 - behind / TWO_PI, 4.0);
    return glow * dot_mask * flash;
}

@fragment
fn fs_main(in: VertexOutput) -> @location(0) vec4<f32> {
    let material = materials[in.material_slot];
    let time = material._Time;
    let sweep_speed = material._SweepSpeed;
    let pixelation = material._Pixelation;
    let ring_count = max(material._RingCount, 0.0);
    let scope = material._ScopeColor.xyz;
    let glow = material._GlowColor.xyz;

    // Snap the sampling coordinate to a coarse grid for the chunky pixel look;
    // everything (including the circle edge) is derived from the snapped UV, so
    // the disc reads as a pixelated circle.
    var uv = in.uv;
    if pixelation >= 1.0 {
        uv = (floor(uv * pixelation) + 0.5) / pixelation;
    }

    let tint = textureSample(t_texture, s_texture, uv) * in.color;
    if tint.a < 0.01 {
        discard;
    }

    // Centred coordinates in [-1, 1]; outside the dish is transparent so the
    // square quad reads as a circle.
    let p = uv * 2.0 - vec2<f32>(1.0, 1.0);
    let r = length(p);
    if r > 1.0 {
        discard;
    }

    let ang = wrap_two_pi(atan2(p.y, p.x));
    let sweep = wrap_two_pi(time * sweep_speed * TWO_PI);
    let behind = wrap_two_pi(sweep - ang); // 0 just behind the sweep line

    var col = scope;

    // Concentric range rings.
    if ring_count >= 1.0 {
        let ring = abs(fract(r * ring_count) - 0.5) * 2.0;
        col += glow * smoothstep(0.9, 1.0, ring) * 0.22;
    }

    // Centre crosshair (threshold ~half a cell so the centre row/column lights
    // even when the pixel grid straddles the exact centre).
    let cross = smoothstep(0.03, 0.0, abs(p.x)) + smoothstep(0.03, 0.0, abs(p.y));
    col += glow * cross * 0.18;

    // Sweep: fading tail behind the line plus a bright leading edge.
    col += glow * pow(1.0 - behind / TWO_PI, 3.0) * 0.8;
    col += glow * smoothstep(0.07, 0.0, behind);

    // A few fixed contacts that light up as the sweep passes.
//    col += blip(p, vec2<f32>(0.45, -0.30), sweep, glow);
//    col += blip(p, vec2<f32>(-0.55, 0.40), sweep, glow);
//    col += blip(p, vec2<f32>(0.10, 0.62), sweep, glow);

    // Outer bezel ring.
    col += glow * (smoothstep(0.93, 0.97, r) - smoothstep(0.99, 1.0, r)) * 0.5;

    return vec4<f32>(col * tint.rgb, tint.a);
}
