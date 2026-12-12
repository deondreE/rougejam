const std = @import("std");
const builtin = @import("builtin");
const w = @import("win32.zig");
const d3d = @import("d3d11.zig");
const Gfx = @import("Gfx.zig");
const Timer = @import("Timer.zig");

const Renderer = @This();
const log = std.log.scoped(.rouge);

pub const Color = [4]f32;
pub const white: Color = .{ 1, 1, 1, 1 };
pub const black: Color = .{ 0, 0, 0, 0 };

pub fn rgb(hex: u24) Color {
    return rgba((@as(u32, hex) << 8) | 0xff);
}

pub fn rgba(hex: u32) Color {
    return .{
        @as(f32, @floatFromInt((hex >> 24) & 0xff)) / 255,
        @as(f32, @floatFromInt((hex >> 16) & 0xff)) / 255,
        @as(f32, @floatFromInt((hex >> 8) & 0xff)) / 255,
        @as(f32, @floatFromInt(hex & 0xff)) / 255,
    };
}

// Could be avoided with @fileEmbed.
pub const shader_prelude =
    \\cbuffer RougeGlobals : register(b0) { float4 rouge_xform; float4 rouge_info; };
    \\cbuffer RougeParams  : register(b1) { float4 params[4]; };
    \\Texture2D tex : register(t0);
    \\SamplerState samp : register(s0);
    \\#define TIME (rouge_info.x)
    \\#define VIEW_SIZE (rouge_info.yz)
    \\struct VSIn  { float2 pos : POSITION; float2 uv : TEXCOORD0; float4 color : COLOR0; };
    \\struct VSOut { float4 pos : SV_Position; float2 uv : TEXCOORD0; float4 color : COLOR0; float2 world : TEXCOORD1; };
;

const default_ps_sr = shader_prelude ++
    \\float4 rouge_ps(VSOut i) : SV_Target { return tex.Sample(samp i.uv) * i.color; }
;

const blit_src =
    \\Texture2D tex : register(t0);
    \\SamplerState samp : register(s0);
    \\struct O { float4 pos : SV_Position; float2 uv : TEXCOORD0; };
    \\O blit_vs(uint id : SV_VertexID) {
    \\    O o;
    \\    o.uv = float2((id << 1) & 2, id & 2);
    \\    o.pos = float4(o.uv * float2(2.0, -2.0) + float2(-1.0, 1.0), 0.0, 1.0);
    \\    return o;
    \\}
    \\float4 blit_ps(O i) : SV_Target { return tex.Sample(samp, i.uv); }
;

pub const Options = struct {
    virtual_size: ?[2]u32 = null,
    pixel_art: bool = true,
    clear_color: Color = .{ 0.08, 0.08, 0.1, 1 },
    letterbox_color: Color = black,
    hot_reload: bool = builtin.mode == .debug,
    max_quads: u32 = 8192, // likely can be more.
};

pub const Camera = struct {
    x: f32 = 0,
    y: f32 = 0,
    zoom: f32 = 1,
};

pub const Program = struct {
    vs: *d3d.ID3D11VertexShader,
    ps: *d3d.ID3D11PixelShader,
    owns_vs: bool,
};

const Vertex = extern struct {
    pos: [2]f32,
    uv: [2]f32,
    color: [4]u8,
};
const Globals = extern struct {
    xform: [4]f32,
    info: [4]f32,
};

pub const Watcher = struct {
    ctx: *anyopaque,
    poll: *const fn (*anyopaque) void,
};
