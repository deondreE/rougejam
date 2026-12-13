const std = @import("std");
const Io = std.Io;

const rouge = @import("rouge");
const Window = rouge.Window;
const Gfx = rouge.Gfx;
const d3d = rouge.d3d11;

const shader_src =
    \\cbuffer Frame : register(b0) { float time; float aspect; float2 _pad; };
    \\struct VSIn  { float2 pos : POSITION; float3 color : COLOR; };
    \\struct VSOut { float4 pos : SV_Position; float3 color : COLOR; };
    \\VSOut vs_main(VSIn i) {
    \\    float s = sin(time), c = cos(time);
    \\    float2 p = float2(i.pos.x * c - i.pos.y * s, i.pos.x * s + i.pos.y * c);
    \\    VSOut o;
    \\    o.pos = float4(p.x / aspect, p.y, 0.0, 1.0);
    \\    o.color = i.color;
    \\    return o;
    \\}
    \\float4 ps_main(VSOut i) : SV_Target { return float4(i.color, 1.0); }
;

const Vertex = extern struct {
    pos: [2]f32,
    color: [3]f32,
};
const FrameConstants = extern struct {
    time: f32,
    aspect: f32,
    _pad: [2]f32 = .{ 0, 0 },
};

pub fn main() !void {
    var window: Window = undefined;
    try window.init(.{ .title = "zwin — D3D11 triangle", .width = 1280, .height = 720, .min_size = .{ .width = 320, .height = 240 } });
    defer window.deinit();

    var gfx = try Gfx.init(window.hwnd, window.width, window.height, .{});
    defer gfx.deinit();

    // Shaders + input layout
    const vs_blob = try Gfx.compileShader(shader_src, "vs_main", .vertex, gfx.options.debug);
    defer d3d.release(vs_blob);
    const ps_blob = try Gfx.compileShader(shader_src, "ps_main", .pixel, gfx.options.debug);
    defer d3d.release(ps_blob);

    const vs = try gfx.createVertexShader(vs_blob.bytes());
    defer d3d.release(vs);
    const ps = try gfx.createPixelShader(ps_blob.bytes());
    defer d3d.release(ps);

    const layout = try gfx.createInputLayout(&.{
        .{ .SemanticName = "POSITION", .Format = .R32G32_FLOAT, .AlignedByteOffset = @offsetOf(Vertex, "pos") },
        .{ .SemanticName = "COLOR", .Format = .R32G32B32_FLOAT, .AlignedByteOffset = @offsetOf(Vertex, "color") },
    }, vs_blob.bytes());
    defer d3d.release(layout);

    // Geometry (clockwise = front face in D3D's default rasterizer state)
    const vertices = [_]Vertex{
        .{ .pos = .{ 0.0, 0.6 }, .color = .{ 1, 0.2, 0.2 } },
        .{ .pos = .{ 0.55, -0.4 }, .color = .{ 0.2, 1, 0.2 } },
        .{ .pos = .{ -0.55, -0.4 }, .color = .{ 0.2, 0.4, 1 } },
    };
    const vbuf = try gfx.createVertexBuffer(Vertex, &vertices);
    defer d3d.release(vbuf);
    const cbuf = try gfx.createConstantBuffer(FrameConstants);
    defer d3d.release(cbuf);

    var timer = rouge.Timer.init();
    var paused = false;
    var t: f32 = 0;

    while (window.isOpen()) {
        while (window.poll()) |ev| switch (ev) {
            .resize => |s| try gfx.resize(s.width, s.height),
            .key_down => |k| switch (k.key) {
                .escape => window.close(),
                .space => if (!k.repeat) {
                    paused = !paused;
                },
                else => {},
            },
            else => {},
        };

        const dt = timer.lap();
        if (window.minimized) {
            rouge.win32.Sleep(16);
            continue;
        }
        if (!paused) t += dt;
        // draw(.thing, .{});

        try gfx.updateBuffer(cbuf, &FrameConstants{ .time = t, .aspect = window.aspect() });

        gfx.beginFrame(.{ 0.08, 0.08, 0.1, 1.0 });
        const ctx = gfx.ctx;
        ctx.IASetPrimitiveTopology(.TRIANGLELIST);
        ctx.IASetInputLayout(layout);
        ctx.IASetVertexBuffers(0, &.{vbuf}, &.{@sizeOf(Vertex)}, &.{0});
        ctx.VSSetShader(vs);
        ctx.VSSetConstantBuffers(0, &.{cbuf});
        ctx.PSSetShader(ps);
        ctx.Draw(vertices.len, 0);

        try gfx.present();
    }
}
