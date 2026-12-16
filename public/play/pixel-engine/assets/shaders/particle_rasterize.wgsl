/*
  Particle rasterization material: draws the sprite quad quantized to the
  WORLD pixel grid, so a scaled/moving particle always lands on the same
  16-per-unit grid as the terrain and fluid pixels instead of smearing at
  sub-pixel positions and fractional texel sizes.

  Every fragment snaps its world position to the center of the world-pixel
  cell it falls in, maps that snapped point back into the quad's UV rect, and
  samples there — so all screen fragments inside one world pixel read the same
  texel and the output is constant per world-pixel cell. The CPU side
  (`sync_particle_sprites` in the game crate) pins the quad's corners to the
  grid and rounds its size to whole pixels, so no cell is ever half-covered.

  The UV inversion removes the instance rotation before mapping the snapped
  world-pixel center back into the source rect, so this also preserves crisp
  texels for rotated placed prefabs.

  The material struct is read in the FRAGMENT stage only: vertex-stage storage
  reads are unavailable on downlevel targets (see sprite_outline.wgsl).
  Set values at runtime with e.g.:

      block.set_f32("_GridDensity", 16.0); // world pixels per world unit
*/
struct RasterizeMaterial {
    _GridDensity: f32, // world pixels per world unit (the game's PPU)
};

@group(2) @binding(0)
var<storage, read> materials: array<RasterizeMaterial>;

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
    // World position of the fragment; the fragment stage re-derives the UV
    // from it after snapping to the pixel grid.
    @location(0) world_pos: vec2<f32>,
    @location(1) color: vec4<f32>,
    @location(2) fog: vec4<f32>,
    @location(3) @interpolate(flat) material_slot: u32,
    // Quad bounds + UV rect, flat, so the fragment stage can invert
    // world position -> UV for the snapped sample point.
    @location(4) @interpolate(flat) rect_min: vec2<f32>,
    @location(5) @interpolate(flat) rect_max: vec2<f32>,
    @location(6) @interpolate(flat) rect_uv_min: vec2<f32>,
    @location(7) @interpolate(flat) rect_uv_max: vec2<f32>,
    @location(8) @interpolate(flat) rot_sin_cos: vec2<f32>,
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

    out.world_pos = world_pos;
    out.rect_min = instance.min_pos;
    out.rect_max = instance.max_pos;
    out.rect_uv_min = instance.uv_min;
    out.rect_uv_max = instance.uv_max;
    out.rot_sin_cos = instance.rot_sin_cos;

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
    let density = max(material._GridDensity, 1.0);

    // Center of the world-pixel cell this fragment falls in.
    let cell_center = (floor(in.world_pos * density) + vec2<f32>(0.5, 0.5)) / density;

    // Invert the rotated quad mapping: cell center -> unrotated quad
    // position -> normalized quad position -> UV.
    let extent = max(in.rect_max - in.rect_min, vec2<f32>(1e-6, 1e-6));
    let center = (in.rect_min + in.rect_max) * 0.5;
    let local = cell_center - center;
    let s = in.rot_sin_cos.x;
    let c = in.rot_sin_cos.y;
    let unrotated = vec2<f32>(c * local.x + s * local.y, -s * local.x + c * local.y);
    let t = (center + unrotated - in.rect_min) / extent;
    let uv = mix(in.rect_uv_min, in.rect_uv_max, clamp(t, vec2<f32>(0.0, 0.0), vec2<f32>(1.0, 1.0)));

    // The snapped UV is piecewise-constant, so its derivatives are unusable —
    // sample the top mip explicitly instead of relying on textureSample.
    let sampled = textureSampleLevel(t_texture, s_texture, uv, 0.0);

    // A cell whose center lies outside the quad belongs to a neighbouring
    // sprite's grid cell; with grid-aligned quads this only guards float edges.
    if (t.x < 0.0 || t.x > 1.0 || t.y < 0.0 || t.y > 1.0) { discard; }
    if (sampled.a < 0.01) { discard; }

    let base = sampled * in.color;
    let rgb = mix(base.rgb, in.fog.rgb, in.fog.a);
    return vec4<f32>(rgb, base.a);
}
