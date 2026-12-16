/*
  Per-sprite silhouette outline + hover-fill material, using the reflected
  per-material struct path.

  The shader declares its own parameter struct and binds it as a read-only
  storage array at the reserved material group (`@group(2) @binding(0)`). The
  engine reflects the struct with naga, then packs each sprite's
  `MaterialPropertyBlock` values into one element by *field name* — no manual
  slot bookkeeping. Set values at runtime with e.g.:

      block.set_vec4("_OutlineColor", color);   // alpha 0 disables
      block.set_vec4("_FillColor", fill);       // alpha 0 disables
      block.set_f32("_OutlineWidth", 2.0);      // SCREEN pixels

  Field names in the struct below are what `set_*` resolves against.

  The outline hugs the sprite's alpha silhouette at a constant on-screen
  width: screen-space derivatives convert `_OutlineWidth` screen pixels into
  UV space, so the band neither fattens nor thins with camera zoom or sprite
  scale (editor-ui-skin U12). The fill mode tints the sprite's own solid
  texels — a translucent hover preview clipped to the alpha shape.
*/
struct OutlineMaterial {
    _OutlineColor: vec4<f32>,   // outline color; alpha 0 = no outline
    _FillColor: vec4<f32>,      // flat tint inside the silhouette; alpha 0 = none
    _OutlineWidth: f32,         // outline thickness in screen pixels (0 -> 1)
};

@group(2) @binding(0)
var<storage, read> materials: array<OutlineMaterial>;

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
    @location(2) fog: vec4<f32>,
    // Forwarded flat so the fragment stage can index the storage array (the
    // storage buffer is only read in the fragment stage — no vertex-stage
    // storage capability is needed).
    @location(3) @interpolate(flat) material_slot: u32,
}

@vertex
fn vs_main(
    vertex: VertexInput,
    instance: InstanceInput,
) -> VertexOutput {
    var out: VertexOutput;

    let center    = (instance.min_pos + instance.max_pos) * 0.5;
    let half_size = (instance.max_pos - instance.min_pos) * 0.5;

    let p = vertex.position * 2.0 - vec2<f32>(1.0, 1.0);

    let local = p * half_size;
    let s = instance.rot_sin_cos.x;
    let c = instance.rot_sin_cos.y;
    let rotated = vec2<f32>(c * local.x - s * local.y, s * local.x + c * local.y);
    let world_pos = center + rotated;

    out.uv = mix(instance.uv_min, instance.uv_max, vertex.uv);
    out.uv = clamp(out.uv, vec2<f32>(0.0, 0.0), vec2<f32>(1.0, 1.0));

    out.clip_position = uniforms.projection * vec4<f32>(world_pos, 0.0, 1.0);
    let z = clamp((32767.0 - instance.depth) / 65535.0, 0.0, 1.0);
    out.clip_position.z = z * out.clip_position.w;
    out.color = instance.color;
    out.fog = instance.fog;
    out.material_slot = instance.material_slot;

    return out;
}

@group(1) @binding(0)
var t_texture: texture_2d<f32>;
@group(1) @binding(1)
var s_texture: sampler;

@fragment
fn fs_main(in: VertexOutput) -> @location(0) vec4<f32> {
    let material = materials[in.material_slot];

    // One outline width expressed in UV space, from screen-space
    // derivatives: constant on-screen thickness regardless of camera zoom
    // or sprite scale. An unset width (0, zero-filled block) reads as 1 px.
    let width = max(material._OutlineWidth, 1.0);
    let px_u = length(vec2<f32>(dpdx(in.uv.x), dpdy(in.uv.x)));
    let px_v = length(vec2<f32>(dpdx(in.uv.y), dpdy(in.uv.y)));
    let step_uv = vec2<f32>(px_u, px_v) * width;

    let center = textureSample(t_texture, s_texture, in.uv);

    // 8-tap silhouette probe (axes + diagonals, so outline corners close):
    // the highest neighboring alpha within `width` screen pixels. All taps
    // run unconditionally to keep uniform control flow for textureSample.
    var offsets = array<vec2<f32>, 8>(
        vec2<f32>(1.0, 0.0), vec2<f32>(-1.0, 0.0),
        vec2<f32>(0.0, 1.0), vec2<f32>(0.0, -1.0),
        vec2<f32>(0.70710678, 0.70710678), vec2<f32>(-0.70710678, 0.70710678),
        vec2<f32>(0.70710678, -0.70710678), vec2<f32>(-0.70710678, -0.70710678),
    );
    var neighbor_alpha = 0.0;
    for (var i = 0; i < 8; i = i + 1) {
        let tap = textureSample(t_texture, s_texture, in.uv + offsets[i] * step_uv);
        neighbor_alpha = max(neighbor_alpha, tap.a);
    }

    if center.a < 0.01 {
        // Outside the silhouette: outline where solid texels sit within
        // `width` screen pixels of this fragment; transparent elsewhere.
        if material._OutlineColor.a > 0.0 && neighbor_alpha > 0.01 {
            return vec4<f32>(material._OutlineColor.rgb, material._OutlineColor.a);
        }
        discard;
    }

    let base = center * in.color;
    var rgb = mix(base.rgb, in.fog.rgb, in.fog.a);
    // Fill mode: flat translucent tint clipped to the sprite's own alpha.
    rgb = mix(rgb, material._FillColor.rgb, material._FillColor.a);
    return vec4<f32>(rgb, base.a);
}
