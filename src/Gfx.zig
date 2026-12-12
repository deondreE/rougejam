//! D3D11 device + flip-model swapchain + backbuffer/depth management,
//! with small helpers for the resources you create constantly.
//!
//!     var gfx = try Gfx.init(window.hwnd, window.width, window.height, .{});
//!     defer gfx.deinit();
//!     // on Window.Event.resize: try gfx.resize(w, h);
//!     gfx.beginFrame(.{ 0.1, 0.1, 0.1, 1 });
//!     ... gfx.ctx draw calls ...
//!     try gfx.present();

const std = @import("std");
const builtin = @import("builtin");
const w = @import("win32.zig");
const d3d = @import("d3d11.zig");

const Gfx = @This();
const log = std.log.scoped(.gfx);

device: *d3d.ID3D11Device,
ctx: *d3d.ID3D11DeviceContext,
swap_chain: *d3d.IDXGISwapChain,
feature_level: d3d.FEATURE_LEVEL,

backbuffer_rtv: ?*d3d.ID3D11RenderTargetView = null,
depth_texture: ?*d3d.ID3D11Texture2D = null,
depth_dsv: ?*d3d.ID3D11DepthStencilView = null,

width: u32,
height: u32,
options: Options,

pub const Options = struct {
    /// Enable the D3D11 debug layer (falls back silently if the SDK layers aren't installed).
    debug: bool = builtin.mode == .debug,
    vsync: bool = true,
    buffer_count: u32 = 2,
    /// Flip-model swapchains only allow non-sRGB formats here; create an sRGB RTV if needed.
    format: d3d.FORMAT = .B8G8R8A8_UNORM,
    depth_format: ?d3d.FORMAT = .D32_FLOAT,
    /// Block DXGI's built-in Alt+Enter fullscreen toggle.
    disable_alt_enter: bool = true,
    driver_type: d3d.DRIVER_TYPE = .HARDWARE,
};

pub const Error = error{
    CreateDeviceFailed,
    D3D11Error,
    DeviceLost,
    ShaderCompileFailed,
};

pub fn check(hr: w.HRESULT, what: []const u8) Error!void {
    if (w.FAILED(hr)) {
        log.err("{s} failed: HRESULT 0x{X:0>8}", .{ what, @as(u32, @bitCast(hr)) });
        return error.D3D11Error;
    }
}

pub fn init(hwnd: w.HWND, width: u32, height: u32, options: Options) Error!Gfx {
    const levels = [_]d3d.FEATURE_LEVEL{ .@"11_1", .@"11_0" };
    const sc_desc: d3d.SWAP_CHAIN_DESC = .{
        .BufferDesc = .{ .Width = @max(width, 1), .Height = @max(height, 1), .Format = options.format },
        .BufferCount = options.buffer_count,
        .OutputWindow = hwnd,
        .SwapEffect = .FLIP_DISCARD,
    };

    var flags: w.UINT = d3d.CREATE_DEVICE_BGRA_SUPPORT;
    if (options.debug) flags |= d3d.CREATE_DEVICE_DEBUG;

    var sc: ?*d3d.IDXGISwapChain = null;
    var dev: ?*d3d.ID3D11Device = null;
    var ctx: ?*d3d.ID3D11DeviceContext = null;
    var fl: d3d.FEATURE_LEVEL = undefined;

    var hr = d3d.D3D11CreateDeviceAndSwapChain(null, options.driver_type, null, flags, &levels, levels.len, d3d.SDK_VERSION, &sc_desc, &sc, &dev, &fl, &ctx);
    if (w.FAILED(hr) and options.debug) {
        log.warn("debug layer unavailable (0x{X:0>8}); retrying without it", .{@as(u32, @bitCast(hr))});
        flags &= ~d3d.CREATE_DEVICE_DEBUG;
        hr = d3d.D3D11CreateDeviceAndSwapChain(null, options.driver_type, null, flags, &levels, levels.len, d3d.SDK_VERSION, &sc_desc, &sc, &dev, &fl, &ctx);
    }
    if (w.FAILED(hr)) {
        // Older runtimes reject 11_1 in the list with E_INVALIDARG.
        hr = d3d.D3D11CreateDeviceAndSwapChain(null, options.driver_type, null, flags, levels[1..].ptr, 1, d3d.SDK_VERSION, &sc_desc, &sc, &dev, &fl, &ctx);
    }
    if (w.FAILED(hr)) {
        log.err("D3D11CreateDeviceAndSwapChain failed: 0x{X:0>8}", .{@as(u32, @bitCast(hr))});
        return error.CreateDeviceFailed;
    }

    var self: Gfx = .{
        .device = dev.?,
        .ctx = ctx.?,
        .swap_chain = sc.?,
        .feature_level = fl,
        .width = @max(width, 1),
        .height = @max(height, 1),
        .options = options,
    };
    errdefer self.deinit();

    if (options.disable_alt_enter) {
        if (self.swap_chain.GetParent(d3d.IDXGIFactory)) |factory| {
            _ = factory.MakeWindowAssociation(hwnd, d3d.DXGI_MWA_NO_ALT_ENTER);
            d3d.release(factory);
        }
    }

    try self.createTargets();
    return self;
}

pub fn deinit(self: *Gfx) void {
    self.ctx.ClearState();
    self.releaseTargets();
    d3d.release(self.swap_chain);
    d3d.release(self.ctx);
    d3d.release(self.device);
}

fn createTargets(self: *Gfx) Error!void {
    const back = self.swap_chain.GetBuffer(0, d3d.ID3D11Texture2D) orelse return error.D3D11Error;
    defer d3d.release(back);
    try check(self.device.CreateRenderTargetView(d3d.asResource(back), null, &self.backbuffer_rtv), "CreateRenderTargetView(backbuffer)");

    if (self.options.depth_format) |fmt| {
        const desc: d3d.TEXTURE2D_DESC = .{
            .Width = self.width,
            .Height = self.height,
            .Format = fmt,
            .BindFlags = d3d.BIND_DEPTH_STENCIL,
        };
        try check(self.device.CreateTexture2D(&desc, null, &self.depth_texture), "CreateTexture2D(depth)");
        try check(self.device.CreateDepthStencilView(d3d.asResource(self.depth_texture.?), null, &self.depth_dsv), "CreateDepthStencilView");
    }
}

fn releaseTargets(self: *Gfx) void {
    d3d.safeRelease(&self.backbuffer_rtv);
    d3d.safeRelease(&self.depth_dsv);
    d3d.safeRelease(&self.depth_texture);
}

/// Call on window resize. Ignores 0-sized (minimized) requests.
pub fn resize(self: *Gfx, width: u32, height: u32) Error!void {
    if (width == 0 or height == 0) return;
    if (width == self.width and height == self.height) return;

    // All references to the backbuffer must be gone before ResizeBuffers.
    self.ctx.OMSetRenderTargets(&.{}, null);
    self.releaseTargets();
    self.ctx.Flush();

    try check(self.swap_chain.ResizeBuffers(0, width, height, .UNKNOWN, 0), "ResizeBuffers");
    self.width = width;
    self.height = height;
    try self.createTargets();
}

/// Bind backbuffer (+depth), set a full-window viewport, and clear.
/// Flip-model unbinds the backbuffer on Present, so this must run every frame.
pub fn beginFrame(self: *Gfx, clear_color: [4]f32) void {
    const rtv = self.backbuffer_rtv.?;
    self.ctx.OMSetRenderTargets(&.{rtv}, self.depth_dsv);
    self.ctx.RSSetViewports(&.{self.viewport()});
    self.ctx.ClearRenderTargetView(rtv, &clear_color);
    if (self.depth_dsv) |dsv| self.ctx.ClearDepthStencilView(dsv, d3d.CLEAR_DEPTH | d3d.CLEAR_STENCIL, 1.0, 0);
}

pub fn viewport(self: *const Gfx) d3d.VIEWPORT {
    return .{ .Width = @floatFromInt(self.width), .Height = @floatFromInt(self.height) };
}

/// Returns error.DeviceLost if the GPU was removed/reset (driver update, TDR...).
/// Recover by deinit() + init() and recreating your resources.
pub fn present(self: *Gfx) Error!void {
    const hr = self.swap_chain.Present(if (self.options.vsync) 1 else 0, 0);
    if (hr == d3d.DXGI_ERROR_DEVICE_REMOVED or hr == d3d.DXGI_ERROR_DEVICE_RESET) {
        log.err("device lost: 0x{X:0>8}", .{@as(u32, @bitCast(self.device.GetDeviceRemovedReason()))});
        return error.DeviceLost;
    }
    if (hr == d3d.DXGI_STATUS_OCCLUDED) return;
    try check(hr, "Present");
}

// ---------------------------------------------------------------------------
// Shaders
// ---------------------------------------------------------------------------

pub const ShaderStage = enum {
    vertex,
    pixel,
    compute,
    fn target(s: ShaderStage) [*:0]const u8 {
        return switch (s) {
            .vertex => "vs_5_0",
            .pixel => "ps_5_0",
            .compute => "cs_5_0",
        };
    }
};

/// Compile HLSL source with D3DCompile. Caller releases the blob (`d3d.release(blob)`).
/// Compiler errors/warnings are logged.
pub fn compileShader(source: []const u8, entry: [*:0]const u8, stage: ShaderStage, debug: bool) Error!*d3d.ID3DBlob {
    var flags: w.UINT = d3d.COMPILE_ENABLE_STRICTNESS;
    flags |= if (debug) d3d.COMPILE_DEBUG | d3d.COMPILE_SKIP_OPTIMIZATION else d3d.COMPILE_OPTIMIZATION_LEVEL3;

    var code: ?*d3d.ID3DBlob = null;
    var errors: ?*d3d.ID3DBlob = null;
    const hr = d3d.D3DCompile(source.ptr, source.len, null, null, null, entry, stage.target(), flags, 0, &code, &errors);
    if (errors) |e| {
        defer d3d.release(e);
        var msg = e.bytes();
        while (msg.len > 0 and (msg[msg.len - 1] == 0 or msg[msg.len - 1] == '\n' or msg[msg.len - 1] == '\r')) msg.len -= 1;
        if (w.FAILED(hr)) log.err("shader compile ({s}):\n{s}", .{ entry, msg }) else log.warn("shader ({s}):\n{s}", .{ entry, msg });
    }
    if (w.FAILED(hr) or code == null) return error.ShaderCompileFailed;
    return code.?;
}

pub fn createVertexShader(self: *Gfx, bytecode: []const u8) Error!*d3d.ID3D11VertexShader {
    var out: ?*d3d.ID3D11VertexShader = null;
    try check(self.device.CreateVertexShader(bytecode, &out), "CreateVertexShader");
    return out.?;
}

pub fn createPixelShader(self: *Gfx, bytecode: []const u8) Error!*d3d.ID3D11PixelShader {
    var out: ?*d3d.ID3D11PixelShader = null;
    try check(self.device.CreatePixelShader(bytecode, &out), "CreatePixelShader");
    return out.?;
}

pub fn createComputeShader(self: *Gfx, bytecode: []const u8) Error!*d3d.ID3D11ComputeShader {
    var out: ?*d3d.ID3D11ComputeShader = null;
    try check(self.device.CreateComputeShader(bytecode, &out), "CreateComputeShader");
    return out.?;
}

pub fn createInputLayout(self: *Gfx, elements: []const d3d.INPUT_ELEMENT_DESC, vs_bytecode: []const u8) Error!*d3d.ID3D11InputLayout {
    var out: ?*d3d.ID3D11InputLayout = null;
    try check(self.device.CreateInputLayout(elements, vs_bytecode, &out), "CreateInputLayout");
    return out.?;
}

// ---------------------------------------------------------------------------
// Buffers
// ---------------------------------------------------------------------------

/// Immutable vertex buffer from a slice of any vertex struct.
pub fn createVertexBuffer(self: *Gfx, comptime T: type, vertices: []const T) Error!*d3d.ID3D11Buffer {
    return self.createBufferInit(std.mem.sliceAsBytes(vertices), d3d.BIND_VERTEX_BUFFER, .IMMUTABLE);
}

/// Immutable index buffer; T must be u16 or u32.
pub fn createIndexBuffer(self: *Gfx, comptime T: type, indices: []const T) Error!*d3d.ID3D11Buffer {
    comptime std.debug.assert(T == u16 or T == u32);
    return self.createBufferInit(std.mem.sliceAsBytes(indices), d3d.BIND_INDEX_BUFFER, .IMMUTABLE);
}

/// Dynamic constant buffer sized for T (rounded to 16 bytes). Update with `updateBuffer`.
pub fn createConstantBuffer(self: *Gfx, comptime T: type) Error!*d3d.ID3D11Buffer {
    const desc: d3d.BUFFER_DESC = .{
        .ByteWidth = std.mem.alignForward(u32, @sizeOf(T), 16),
        .Usage = .DYNAMIC,
        .BindFlags = d3d.BIND_CONSTANT_BUFFER,
        .CPUAccessFlags = d3d.CPU_ACCESS_WRITE,
    };
    var out: ?*d3d.ID3D11Buffer = null;
    try check(self.device.CreateBuffer(&desc, null, &out), "CreateBuffer(constant)");
    return out.?;
}

/// Dynamic vertex buffer with room for `capacity` elements of T (for per-frame geometry).
pub fn createDynamicVertexBuffer(self: *Gfx, comptime T: type, capacity: u32) Error!*d3d.ID3D11Buffer {
    const desc: d3d.BUFFER_DESC = .{
        .ByteWidth = @sizeOf(T) * capacity,
        .Usage = .DYNAMIC,
        .BindFlags = d3d.BIND_VERTEX_BUFFER,
        .CPUAccessFlags = d3d.CPU_ACCESS_WRITE,
    };
    var out: ?*d3d.ID3D11Buffer = null;
    try check(self.device.CreateBuffer(&desc, null, &out), "CreateBuffer(dynamic vertex)");
    return out.?;
}

fn createBufferInit(self: *Gfx, bytes: []const u8, bind: w.UINT, usage: d3d.USAGE) Error!*d3d.ID3D11Buffer {
    const desc: d3d.BUFFER_DESC = .{ .ByteWidth = @intCast(bytes.len), .Usage = usage, .BindFlags = bind };
    const init_data: d3d.SUBRESOURCE_DATA = .{ .pSysMem = bytes.ptr };
    var out: ?*d3d.ID3D11Buffer = null;
    try check(self.device.CreateBuffer(&desc, &init_data, &out), "CreateBuffer");
    return out.?;
}

/// Overwrite a DYNAMIC buffer (Map WRITE_DISCARD). `data` may be a pointer to a struct or a slice.
pub fn updateBuffer(self: *Gfx, buffer: *d3d.ID3D11Buffer, data: anytype) Error!void {
    const bytes: []const u8 = switch (@typeInfo(@TypeOf(data)).pointer.size) {
        .one => std.mem.asBytes(data),
        .slice => std.mem.sliceAsBytes(data),
        else => @compileError("updateBuffer expects *T or []T"),
    };
    var mapped: d3d.MAPPED_SUBRESOURCE = undefined;
    try check(self.ctx.Map(d3d.asResource(buffer), 0, .WRITE_DISCARD, 0, &mapped), "Map");
    const dst: [*]u8 = @ptrCast(mapped.pData.?);
    @memcpy(dst[0..bytes.len], bytes);
    self.ctx.Unmap(d3d.asResource(buffer), 0);
}

// ---------------------------------------------------------------------------
// Textures
// ---------------------------------------------------------------------------

pub const Texture = struct {
    texture: *d3d.ID3D11Texture2D,
    srv: *d3d.ID3D11ShaderResourceView,
    width: u32,
    height: u32,

    pub fn deinit(self: *Texture) void {
        d3d.release(self.srv);
        d3d.release(self.texture);
    }
};

/// Immutable 2D texture from tightly packed pixels (e.g. RGBA8: 4 bytes per pixel).
pub fn createTexture2D(self: *Gfx, width: u32, height: u32, format: d3d.FORMAT, bytes_per_pixel: u32, pixels: []const u8) Error!Texture {
    std.debug.assert(pixels.len >= width * height * bytes_per_pixel);
    const desc: d3d.TEXTURE2D_DESC = .{
        .Width = width,
        .Height = height,
        .Format = format,
        .Usage = .IMMUTABLE,
        .BindFlags = d3d.BIND_SHADER_RESOURCE,
    };
    const init_data = [_]d3d.SUBRESOURCE_DATA{.{ .pSysMem = pixels.ptr, .SysMemPitch = width * bytes_per_pixel }};
    var tex: ?*d3d.ID3D11Texture2D = null;
    try check(self.device.CreateTexture2D(&desc, &init_data, &tex), "CreateTexture2D");
    errdefer d3d.release(tex.?);
    var srv: ?*d3d.ID3D11ShaderResourceView = null;
    try check(self.device.CreateShaderResourceView(d3d.asResource(tex.?), null, &srv), "CreateShaderResourceView");
    return .{ .texture = tex.?, .srv = srv.?, .width = width, .height = height };
}

// ---------------------------------------------------------------------------
// Pipeline state
// ---------------------------------------------------------------------------

pub fn createRasterizerState(self: *Gfx, desc: d3d.RASTERIZER_DESC) Error!*d3d.ID3D11RasterizerState {
    var out: ?*d3d.ID3D11RasterizerState = null;
    try check(self.device.CreateRasterizerState(&desc, &out), "CreateRasterizerState");
    return out.?;
}

pub fn createBlendState(self: *Gfx, desc: d3d.BLEND_DESC) Error!*d3d.ID3D11BlendState {
    var out: ?*d3d.ID3D11BlendState = null;
    try check(self.device.CreateBlendState(&desc, &out), "CreateBlendState");
    return out.?;
}

/// Standard premultiplied-free alpha blending (src*a + dst*(1-a)).
pub fn createAlphaBlendState(self: *Gfx) Error!*d3d.ID3D11BlendState {
    var desc: d3d.BLEND_DESC = .{};
    desc.RenderTarget[0] = .{
        .BlendEnable = w.TRUE,
        .SrcBlend = .SRC_ALPHA,
        .DestBlend = .INV_SRC_ALPHA,
        .SrcBlendAlpha = .ONE,
        .DestBlendAlpha = .INV_SRC_ALPHA,
    };
    return self.createBlendState(desc);
}

pub fn createDepthStencilState(self: *Gfx, desc: d3d.DEPTH_STENCIL_DESC) Error!*d3d.ID3D11DepthStencilState {
    var out: ?*d3d.ID3D11DepthStencilState = null;
    try check(self.device.CreateDepthStencilState(&desc, &out), "CreateDepthStencilState");
    return out.?;
}

pub fn createSamplerState(self: *Gfx, desc: d3d.SAMPLER_DESC) Error!*d3d.ID3D11SamplerState {
    var out: ?*d3d.ID3D11SamplerState = null;
    try check(self.device.CreateSamplerState(&desc, &out), "CreateSamplerState");
    return out.?;
}

// ---------------------------------------------------------------------------
// Render targets
// ---------------------------------------------------------------------------

pub const RenderTarget = struct {
    texture: *d3d.ID3D11Texture2D,
    rtv: *d3d.ID3D11RenderTargetView,
    srv: *d3d.ID3D11ShaderResourceView,
    width: u32,
    height: u32,

    pub fn deinit(self: *RenderTarget) void {
        d3d.release(self.srv);
        d3d.release(self.rtv);
        d3d.release(self.texture);
    }

    pub fn viewport(self: *const RenderTarget) d3d.VIEWPORT {
        return .{ .Width = @floatFromInt(self.width), .Height = @floatFromInt(self.height) };
    }
};

/// Offscreen color target you can render into and then sample.
pub fn createRenderTarget(self: *Gfx, width: u32, height: u32, format: d3d.FORMAT) Error!RenderTarget {
    const desc: d3d.TEXTURE2D_DESC = .{
        .Width = width,
        .Height = height,
        .Format = format,
        .BindFlags = d3d.BIND_RENDER_TARGET | d3d.BIND_SHADER_RESOURCE,
    };
    var tex: ?*d3d.ID3D11Texture2D = null;
    try check(self.device.CreateTexture2D(&desc, null, &tex), "CreateTexture2D(render target)");
    errdefer d3d.release(tex.?);
    var rtv: ?*d3d.ID3D11RenderTargetView = null;
    try check(self.device.CreateRenderTargetView(d3d.asResource(tex.?), null, &rtv), "CreateRenderTargetView");
    errdefer d3d.release(rtv.?);
    var srv: ?*d3d.ID3D11ShaderResourceView = null;
    try check(self.device.CreateShaderResourceView(d3d.asResource(tex.?), null, &srv), "CreateShaderResourceView");
    return .{ .texture = tex.?, .rtv = rtv.?, .srv = srv.?, .width = width, .height = height };
}

/// GPU texture you update from the CPU with `ctx.UpdateSubresource` (e.g. a glyph atlas).
pub fn createUpdatableTexture(self: *Gfx, width: u32, height: u32, format: d3d.FORMAT) Error!Texture {
    const desc: d3d.TEXTURE2D_DESC = .{
        .Width = width,
        .Height = height,
        .Format = format,
        .Usage = .DEFAULT,
        .BindFlags = d3d.BIND_SHADER_RESOURCE,
    };
    var tex: ?*d3d.ID3D11Texture2D = null;
    try check(self.device.CreateTexture2D(&desc, null, &tex), "CreateTexture2D(updatable)");
    errdefer d3d.release(tex.?);
    var srv: ?*d3d.ID3D11ShaderResourceView = null;
    try check(self.device.CreateShaderResourceView(d3d.asResource(tex.?), null, &srv), "CreateShaderResourceView");
    return .{ .texture = tex.?, .srv = srv.?, .width = width, .height = height };
}

/// Bind the swapchain backbuffer (no depth) with a full-window viewport.
pub fn bindBackbuffer(self: *Gfx) void {
    self.ctx.OMSetRenderTargets(&.{self.backbuffer_rtv.?}, null);
    self.ctx.RSSetViewports(&.{self.viewport()});
}
