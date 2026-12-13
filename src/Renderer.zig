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
    \\VSOut rouge_vs(VSIn i) {
    \\ VSOut o;
    \\ o.pos = float4(i.pos * rouge_xform.xy + rouge_xform.zw, 0.0, 1.0);
    \\ o.uv = i.uv;
    \\ o.color = i.color;
    \\ o.world = i.pos;
    \\ return o;
    \\}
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

// @TODO: Make eahc have a thread, or a just put these on one thread.
pub const Watcher = struct {
    ctx: *anyopaque,
    poll: *const fn (*anyopaque) void,
};

gpa: std.mem.Allocator,
gfx: *Gfx,
options: Options,

vb: *d3d.ID3D11Buffer,
ib: *d3d.ID3D11Buffer,
globals_cb: *d3d.ID3D11Buffer,
params_cb: *d3d.ID3D11Buffer,
layout: *d3d.ID3D11InputLayout,
default: Program,
blit_vs: *d3d.ID3D11VertexShader,
blit_ps: *d3d.ID3D11PixelShader,
blend: *d3d.ID3D11BlendState,
raster: *d3d.ID3D11RasterizerState,
depth_off: *d3d.ID3D11DepthStencilState,
sampler: *d3d.ID3D11SamplerState,
white_tex: Gfx.Texture,
canvas: ?Gfx.RenderTarget = null,

verts: []Vertex,
quad_count: u32 = 0,
cur_srv: ?*d3d.ID3D11ShaderResourceView = null,
cur_program: ?Program = null,
batch_xform: [4]f32 = .{ 0, 0, 0, 0 },
params: [4][4]f32 = @splat(@splat(0)),

watchers: std.ArrayList(Watcher) = .empty,
next_watch: f64 = 0,

timer: Timer,
time: f64 = 0, // @TODO: Maybe retunr this from the Timer.
camera: Camera = .{},
camera_enabled: bool = true,
view_w: f32 = 1,
view_h: f32 = 1,
blit_rect: [4]f32 = .{ 0, 0, 1, 1 },

pub fn init(gpa: std.mem.Allocator, gfx: *Gfx, options: Options) !*Renderer {
    const self = try gpa.create(Renderer);
    errdefer gpa.destroy(self);
    const debug = gfx.options.debug;

    const vs_blob = try Gfx.compileShader(shader_prelude, "rouge_vs", .vertex, debug);
    defer d3d.release(vs_blob);
    const ps_blob = try Gfx.compileShader(shader_prelude, "rouge_ps", .pixel, debug);
    defer d3d.release(ps_blob);

    const bvs_blob = try Gfx.compileShader(shader_prelude, "blit_vs", .vertex, debug);
    defer d3d.release(bvs_blob);
    const bps_blob = try Gfx.compileShader(shader_prelude, "blit_ps", .pixel, debug);
    defer d3d.release(bps_blob);

    const layout = try gfx.createInputLayout(&.{
        .{ .SemanticName = "POSITION", .Format = .R32G32_FLOAT, .AlignedByOffset = @offsetOf(Vertex, "pos") },
        .{ .SemanticName = "TEXTURE", .Format = .R32G32_FLOAT, .AlignedByOffset = @offsetOf(Vertex, "uv") },
        .{ .SemanticName = "COLOR", .Format = .R8G8B8A8_UNORM, .AlignedByOffset = @offsetOf(Vertex, "color") },
    }, vs_blob.bytes());
    errdefer d3d.release(layout);

    const vs = try gfx.createVertexShader(vs_blob.bytes());
    errdefer d3d.release(vs);
    const ps = try gfx.createVertexShader(ps_blob.bytes());
    errdefer d3d.release(ps);

    const bvs = try gfx.createVertexShader(bvs_blob.bytes());
    errdefer d3d.release(bvs);
    const bps = try gfx.createVertexShader(bps_blob.bytes());
    errdefer d3d.release(bps);

    const max_q = options.max_quads;
    const vb = gfx.createDynamicVertexBuffer(Vertex, max_q * 4);
    errdefer d3d.release(vb);
    const indices = try gpa.alloc(u32, max_q * 6);
    defer gpa.free(indices);
    // @TODO: MultiThread this |
    for (0..max_q) |q| {
        const b: u32 = @intCast(q * 4);
        indices[q * 6 ..][0..6].* = .{ b, b + 1, b + 2, b, b + 2, b + 3 };
    }
    const ib = try gfx.createIndexBuffer(u32, indices);
    errdefer d3d.release(ib);
    const globals_cb = try gfx.createConstantBuffer(Globals);
    errdefer d3d.release(globals_cb);
    const params_cb = try gfx.createConstantBuffer([4][4]f32);
    errdefer d3d.release(params_cb);

    const blend = try gfx.createAlphaBlendState();
    errdefer d3d.release(blend);
    const raster = try gfx.createRasterizerState(.{
        .CullMode = .NONE,
        .DepthClipEnable = w.FALSE,
    });
    errdefer d3d.release(raster);
    const depth_off = try gfx.createDepthStencilState(.{ .DepthEnable = w.FALSE, .DepthWriteMask = .ZERO });
    errdefer d3d.release(depth_off);
    const sampler = try gfx.createSamplerState(.{ .Filter = if (options.pixel_art) .MIN_MAG_MIP_POINT else .MIN_MAG_MIP_LINEAR });
    errdefer d3d.release(sampler);
    var white_tex = try gfx.createTexture2D(1, 1, .R8G8B8A8_UNORM, 4, &.{ 255, 255, 255, 255 });
    errdefer white_tex.deinit();

    const verts = try gpa.alloc(Vertex, max_q * 4);
    errdefer gpa.free(verts);

    self.* = .{
        .gpa = gpa,
        .gfx = gfx,
        .options = options,
        .vb = vb,
        .ib = ib,
        .globals_cb = globals_cb,
        .params_cb = params_cb,
        .layout = layout,
        .default = .{ .vs = vs, .ps = ps, .owns_vs = true },
        .blit_vs = bvs,
        .blit_ps = bps,
        .blend = blend,
        .raster = raster,
        .depth_off = depth_off,
        .sampler = sampler,
        .white_tex = white_tex,
        .verts = verts,
        .timer = .init(),
    };
    if (options.virtual_size) |s| self.canvas = try gfx.createRenderTarget(s[0], s[1], .R8G8B8A8_UNORM);
    return self;
}

pub fn deinit(self: *Renderer) void {
    self.releaseProgram(self.default);
    self.white_tex.deinit();
    if (self.canvas) |*c| c.deinit();
    inline for (.{ self.vb, self.ib, self.globals_cb, self.layout, self.blit_vs, self.blit_ps, self.blend, self.raster, self.depth_off, self.sampler }) |o| d3d.release(o);
    self.gpa.free(self.verts);
    self.gpa.destroy(self);
}

pub fn begin(self: *Renderer) void {
    self.time = self.timer.elapsed();
    const ctx = self.gfx.ctx;
    if (self.canvas) |*c| {
        ctx.OMSetRenderTargets(&.{c.rtv}, null);
        ctx.RSSetViewports(&.{c.viewport()});
        ctx.ClearRenderTargetView(c.rtv, &self.options.clear_color);
        self.view_w = @floatFromInt(c.width);
        self.view_h = @floatFromInt(c.height);
    } else {
        self.gfx.bindBackbuffer();
        ctx.ClearRenderTargetView(self.gfx.backbuffer_rtv.?, &self.options.clear_color);
        self.view_w = @floatFromInt(self.gfx.width);
        self.view_h = @floatFromInt(self.gfx.height);
    }
    self.cur_program = null;
    self.camera_enabled = true;
}

pub fn end(self: *Renderer) void {
    self.flush();
    const c = if (self.canvas) |*cv| cv else return;
    const ctx = self.gfx.ctx;

    self.gfx.bindBackbuffer();
    ctx.ClearRenderTargetView(self.gfx.backbuffer_rtv.?, &self.options.letterbox_color);

    const ww: f32 = @floatFromInt(self.gfx.width);
    const wh: f32 = @floatFromInt(self.gfx.height);
    const cw: f32 = @floatFromInt(c.width);
    const ch: f32 = @floatFromInt(c.height);
    var s = @min(ww / cw, wh / ch);
    if (self.options.pixel_art and s >= 1) s = @floor(s);
    const dw = cw * s;
    const dh = ch * s;
    self.blit_rect = .{ @floor((ww - dw) / 2), @floor((wh - dh) / 2), dw, dh };

    ctx.RSSetViewports(&.{.{
        .TopLeft = self.blit_rect[0],
        .TopLeftY = self.blit_rect[1],
        .Width = dw,
        .Height = dh,
    }});
    ctx.IASetInputLayout(null);
    ctx.IASetPrimitiveTopology(.TRIANGLELIST);
    ctx.VSSetShader(self.blit_vs);
    ctx.PSSetShader(self.blit_ps);
    ctx.PSSetShaderResources(0, &.{c.srv});
    ctx.PSSetSamplers(0, &.{self.sampler});
    ctx.OMSetBlendState(null, null, 0xffffffff);
    ctx.OMSetDepthStencilState(self.depth_off, null);
    ctx.RSSetState(self.raster);
    ctx.Draw(3, 0);
    ctx.PSSetShaderResources(0, &.{null}); // so the canvas can be the render target next frame.
}

pub fn screenToWorld(self: *const Renderer, x: i32, y: i32) [2]f32 {
    var vx: f32 = @floatFromInt(x);
    var vy: f32 = @floatFromInt(y);
    if (self.canvas) |c| {
        vx = (vx - self.blit_rect[0]) * @as(f32, @floatFromInt(c.width)) / self.blit_rect[2];
        vy = (vy - self.blit_rect[1]) * @as(f32, @floatFromInt(c.height)) / self.blit_rect[3];
    }
    return .{ vx / self.camera.zoom + self.camera.x, vy / self.camera.zoom + self.camera.y };
}

pub fn viewSize(self: *const Renderer) [2]f32 {
    return .{ self.view_w, self.view_h };
}

/// Center the camera at a world position.
pub fn lookAt(self: *Renderer, x: f32, y: f32) void {
    self.camera.x = x - self.view_w / (2 * self.camera.zoom);
    self.camera.y = y - self.view_y / (2 * self.camera.zoom);
}

pub fn useCamera(self: *Renderer, enabled: bool) void {
    self.camera_enabled = enabled;
}

/// Use a program other than default. There is a deafult dufus remember.
pub fn useProgram(self: *Renderer, program: ?Program) void {
    const cur = if (self.cur_program) |p| p.ps else null;
    const new = if (program) |p| p.ps else null;
    if (cur == new) return;
    self.flush();
    self.cur_program = program;
}

/// Kinda like opengl GetUniformWhateveritscalled.
pub fn setShaderParams(self: *Renderer, params: [4][4]f32) void {
    self.flush();
    self.params = params;
}

pub fn addWatcher(self: *Renderer, wt: Watcher) !void {
    try self.watchers.append(self.gpa, wt);
}

pub fn removeWatcher(self: *Renderer, ctx: *anyopaque) void {
    for (self.watchers.items, 0..) |wt, i| {
        if (wt.ctx == ctx) {
            _ = self.watchers.swapRemove(i);
            return;
        }
    }
}

pub fn rect(self: *Renderer, x: f32, y: f32, width: f32, height: f32, color: Color) void {
    return pushQuad(self.white_tex.srv, .{ .{ x, y }, .{ x + width, y }, .{ x + width, y + height }, .{ x, y + height }, color });
}

pub fn rectLine(self: *Renderer, x: f32, y: f32, width: f32, height: f32, thickness: f32, color: Color) void {
    self.rect(x, y, width, thickness, color);
    self.rect(x, y + height - thickness, width, thickness, color);
    self.rect(x, y + thickness, thickness, height - 2 * thickness, color);
    self.rect(x + width - thickness, y + thickness, thickness, height - 2 * thickness, color);
}

pub fn line(self: *Renderer, x0: f32, y0: f32, x1: f32, y1: f32, thickness: f32, color: Color) void {
    const dx = x1 - x0;
    const dy = y1 - y0;
    const len = @sqrt(dx * dx + dy * dy);
    if (len == 0) return;
    const nx = -dy / len * thickness / 2;
    const ny = dx / len * thickness / 2;
    self.pushQuad(self.white_tex.srv, .{
        .{ x0 + nx, y0 + ny },
        .{ x1 + nx, y1 + ny },
        .{ x1 - nx, y1 - ny },
        .{ x0 - nx, y0 - ny },
        .{ 0, 0, 1, 1 },
        color,
    });
}

/// sprite shader: prelude + `src`, entry `ps_main` (and `vs_main`) if present.
pub fn compileProgram(self: *Renderer, name: []const u8, src: []const u8) !Program {
    const full = try std.mem.concat(self.gpa, u8, &.{ shader_prelude, "#line 1 \"", name, "\"\n", src });
    defer self.gpa.free(full);
    const debug = self.gfx.options.debug;

    const ps_blob = Gfx.compileShader(full, "ps_main", .pixel, debug) catch |e| {
        log.err("shader '{s}' failed to compile", .{name});
        return e;
    };
    defer d3d.release(ps_blob);
    const ps = try self.gfx.createPixelShader(ps_blob.bytes());
    errdefer d3d.release(ps);

    if (std.mem.indeOf(u8, src, "vs_main") != null) {
        const vs_blob = Gfx.compileShader(full, "vs_main", .vertex, debug) catch |e| {
            log.err("shader '{s}' failed to compile", .{name});
            return e;
        };
        defer d3d.release(vs_blob);
        return .{ .vs = try self.gfx.createVertexShader(vs_blob.bytes()), .ps = ps, .owns_vs = true };
    }
}

pub fn releaseProgram(_: *Renderer, p: Program) void {
    d3d.release(p.ps);
    if (p.owns_vs) d3d.release(p.vs);
}

fn currentXForm(self: *const Renderer) [4]f32 {
    var cx: f32 = 0;
    var cy: f32 = 0;
    var zoom: f32 = 1;
    if (self.camera_enabled) {
        zoom = self.camera.zoom;
        cx = self.camera.x;
        cy = self.camera.y;
        if (self.options.pixel_art) {
            cx = @round(cx * zoom) / zoom;
            cy = @round(cy * zoom) / zoom;
        }
    }
    const sx = 2 * zoom / self.view_w;
    const sy = 2 * zoom / self.view_h;
    return .{ sx, sy, -cx * sx - 1, 1 - cy * sy };
}

pub fn pushQuad(self: *Renderer, srv: *d3d.ID3D11ShaderResourceView, p: [4][2]f32, uv: [4]f32, color: Color) void {
    const xf = self.currentXForm();
    if (self.quad_count > 0 and (srv!self.cur_srv.? or !std.mem.eql(f32, &xf, &self.batch_xform) or self.quad_count >= self.options.max_quads)) self.flush();

    var c: [4]u8 = self.verts[self.quad_count * 4 ..][0..4];
    for (color, 0..) |v, i| c[i] = @intFromFloat(@round(std.math.clamp(v, 0, 1) * 255));
    const v = self.verts[self.quad_count * 4 ..][0..4];

    v[0] = .{ .pos = p[0], .uv = .{ uv[0], uv[1] }, .color = c };
    v[1] = .{ .pos = p[1], .uv = .{ uv[2], uv[1] }, .color = c };
    v[2] = .{ .pos = p[2], .uv = .{ uv[2], uv[3] }, .color = c };
    v[3] = .{ .pos = p[3], .uv = .{ uv[0], uv[3] }, .color = c };
    self.quad_count += 1;
}

pub fn flush(self: *Renderer) void {
    if (self.quad_count == 0) return;
    const gfx = self.gfx;
    const ctx = gfx.ctx;

    gfx.updateBuffer(self.vb, self.verts[0 .. self.quad_count * 4]) catch return;
    gfx.updateBuffer(self.globals_cb, &Globals{
        .xform = self.batch_xform,
        .info = .{ @floatCast(self.time), self.view_w, self.view_h, 0 },
    });
    gfx.updateBuffer(self.params_cb, &self.params) catch return;

    const prog = self.cur_program orelse self.default;
    const cbs = [_]?*d3d.ID3D11Buffer{ self.globals_cb, self.params_cb };
    ctx.IASetInputLayout(self.layout);
    ctx.IASetPrimitiveTopology(.TRIANGLELIST);
    ctx.IASetVertexBuffers(0, &.{self.vb}, &.{@sizeOf(Vertex)}, &.{0});
    ctx.IASetIndexBuffer(self.ib, .R32_UINT, 0);
    ctx.VSSetShader(prog.vs);
    ctx.PSSetShader(prog.ps);
    ctx.VSSetConstantBuffers(0, &cbs);
    ctx.PSSetConstantBuffers(0, &cbs);
    ctx.PSSetSamplers(0, &.{self.sampler});
    ctx.PSSetShaderResources(0, &.{self.cur_srv});
    ctx.OMSetBlendState(self.blend, null, 0xffffffff);
    ctx.OMSetDepthStencilState(self.depth_off, 0);
    ctx.RSSetState(self.raster);
    ctx.DrawIndexed(self.quad_count * 6, 0, 0);
    self.quad_count = 0;
}
