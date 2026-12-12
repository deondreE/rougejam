const std = @import("std");
const w = @import("win32.zig");

const WINAPI = w.WINAPI;
const HRESULT = w.HRESULT;
const UINT = w.UINT;
const INT = w.INT;
const BOOL = w.BOOL;
const FLOAT = f32;
const SIZE_T = usize;

const Pad = ?*const anyopaque;

pub const GUID = extern struct {
    Data1: u32,
    Data2: u16,
    Data3: u16,
    Data4: [8]u8,
};

pub const FORMAT = enum(u32) {
    UNKNOWN = 0,
    R32G32B32A32_FLOAT = 2,
    R32G32B32_FLOAT = 6,
    R16G16B16A16_FLOAT = 10,
    R32G32_FLOAT = 16,
    R10G10B10A2_UNORM = 24,
    R8G8B8A8_UNORM = 28,
    R8G8B8A8_UNORM_SRGB = 29,
    R8G8B8A8_UINT = 30,
    D32_FLOAT = 40,
    R32_FLOAT = 41,
    R32_UINT = 42,
    D24_UNORM_S8_UINT = 45,
    R16_UINT = 57,
    R8_UNORM = 61,
    B8G8R8A8_UNORM = 87,
    B8G8R8A8_UNORM_SRGB = 91,
    _,
};

pub const DRIVER_TYPE = enum(u32) { UNKNOWN = 0, HARDWARE = 1, REFERENCE = 2, NULL = 3, SOFTWARE = 4, WARP = 5 };
pub const FEATURE_LEVEL = enum(u32) {
    @"9_1" = 0x9100,
    @"9_2" = 0x9200,
    @"9_3" = 0x9300,
    @"10_0" = 0xa000,
    @"10_1" = 0xa100,
    @"11_0" = 0xb000,
    @"11_1" = 0xb100,
    _,
};

pub const SDK_VERSION = 7;

pub const CREATE_DEVICE_SINGLETHREADED: UINT = 0x1;
pub const CREATE_DEVICE_DEBUG: UINT = 0x2;
pub const CREATE_DEVICE_BGRA_SUPPORT: UINT = 0x20;

pub const USAGE = enum(u32) {
    DEFAULT = 0,
    IMMUTABLE = 1,
    DYNAMIC = 2,
    STAGING = 3,
};

pub const BIND_VERTEX_BUFFER: UINT = 0x1;
pub const BIND_INDEX_BUFFER: UINT = 0x2;
pub const BIND_CONSTANT_BUFFER: UINT = 0x4;
pub const BIND_SHADER_RESOURCE: UINT = 0x8;
pub const BIND_STREAM_OUTPUT: UINT = 0x10;
pub const BIND_RENDER_TARGET: UINT = 0x20;
pub const BIND_DEPTH_STENCIL: UINT = 0x40;
pub const BIND_UNORDERED_ACCESS: UINT = 0x80;

pub const CPU_ACCESS_WRITE: UINT = 0x10000;
pub const CPU_ACCESS_READ: UINT = 0x20000;

pub const MAP = enum(u32) {
    READ = 1,
    WRITE = 2,
    READ_WRITE = 3,
    WRITE_DISCARD = 4,
    WRITE_NO_OVERWRITE = 5,
};

pub const CLEAR_DEPTH: UINT = 0x1;
pub const CLEAR_STENCIL: UINT = 0x2;

pub const PRIMITIVE_TOPOLOGY = enum(u32) {
    UNDEFINED = 0,
    POINTLIST = 1,
    LINELIST = 2,
    LINESTRIP = 3,
    TRIANGLELIST = 4,
    TRIANGLESTRIP = 5,
    _,
};

pub const INPUT_CLASSIFICATION = enum(u32) { PER_VERTEX_DATA = 0, PER_INSTANCE_DATA = 1 };
pub const APPEND_ALIGNED_ELEMENT: UINT = 0xffffffff;

pub const FILL_MODE = enum(u32) { WIREFRAME = 2, SOLID = 3 };
pub const CULL_MODE = enum(u32) { NONE = 1, FRONT = 2, BACK = 3 };

pub const BLEND = enum(u32) {
    ZERO = 1,
    ONE = 2,
    SRC_COLOR = 3,
    INV_SRC_COLOR = 4,
    SRC_ALPHA = 5,
    INV_SRC_ALPHA = 6,
    DEST_ALPHA = 7,
    INV_DEST_ALPHA = 8,
    DEST_COLOR = 9,
    INV_DEST_COLOR = 10,
    SRC_ALPHA_SAT = 11,
    BLEND_FACTOR = 14,
    INV_BLEND_FACTOR = 15,
    _,
};
pub const BLEND_OP = enum(u32) { ADD = 1, SUBTRACT = 2, REV_SUBTRACT = 3, MIN = 4, MAX = 5 };
pub const COLOR_WRITE_ENABLE_ALL: u8 = 0xF;

pub const COMPARISON_FUNC = enum(u32) {
    NEVER = 1,
    LESS = 2,
    EQUAL = 3,
    LESS_EQUAL = 4,
    GREATER = 5,
    NOT_EQUAL = 6,
    GREATER_EQUAL = 7,
    ALWAYS = 8,
};
pub const DEPTH_WRITE_MASK = enum(u32) { ZERO = 0, ALL = 1 };
pub const STENCIL_OP = enum(u32) { KEEP = 1, ZERO = 2, REPLACE = 3, INCR_SAT = 4, DECR_SAT = 5, INVERT = 6, INCR = 7, DECR = 8 };

pub const FILTER = enum(u32) {
    MIN_MAG_MIP_POINT = 0x0,
    MIN_MAG_POINT_MIP_LINEAR = 0x1,
    MIN_MAG_LINEAR_MIP_POINT = 0x14,
    MIN_MAG_MIP_LINEAR = 0x15,
    ANISOTROPIC = 0x55,
    _,
};
pub const TEXTURE_ADDRESS_MODE = enum(u32) { WRAP = 1, MIRROR = 2, CLAMP = 3, BORDER = 4, MIRROR_ONCE = 5 };

// DXGI
pub const DXGI_USAGE_SHADER_INPUT: UINT = 0x10;
pub const DXGI_USAGE_RENDER_TARGET_OUTPUT: UINT = 0x20;
pub const SWAP_EFFECT = enum(u32) { DISCARD = 0, SEQUENTIAL = 1, FLIP_SEQUENTIAL = 3, FLIP_DISCARD = 4 };
pub const DXGI_MWA_NO_ALT_ENTER: UINT = 0x2;

pub const DXGI_STATUS_OCCLUDED: HRESULT = 0x087A0001;
pub const DXGI_ERROR_DEVICE_REMOVED: HRESULT = @bitCast(@as(u32, 0x887A0005));
pub const DXGI_ERROR_DEVICE_RESET: HRESULT = @bitCast(@as(u32, 0x887A0007));
pub const DXGI_ERROR_SDK_COMPONENT_MISSING: HRESULT = @bitCast(@as(u32, 0x887A002D));

// D3DCompile flags
pub const COMPILE_DEBUG: UINT = 1 << 0;
pub const COMPILE_SKIP_OPTIMIZATION: UINT = 1 << 2;
pub const COMPILE_ENABLE_STRICTNESS: UINT = 1 << 11;
pub const COMPILE_OPTIMIZATION_LEVEL3: UINT = 1 << 15;

// ---------------------------------------------------------------------------
// Structs
// ---------------------------------------------------------------------------

pub const RATIONAL = extern struct { Numerator: UINT = 0, Denominator: UINT = 0 };
pub const SAMPLE_DESC = extern struct { Count: UINT = 1, Quality: UINT = 0 };

pub const MODE_DESC = extern struct {
    Width: UINT = 0,
    Height: UINT = 0,
    RefreshRate: RATIONAL = .{},
    Format: FORMAT = .UNKNOWN,
    ScanlineOrdering: UINT = 0,
    Scaling: UINT = 0,
};

pub const SWAP_CHAIN_DESC = extern struct {
    BufferDesc: MODE_DESC = .{},
    SampleDesc: SAMPLE_DESC = .{},
    BufferUsage: UINT = DXGI_USAGE_RENDER_TARGET_OUTPUT,
    BufferCount: UINT = 2,
    OutputWindow: ?w.HWND = null,
    Windowed: BOOL = w.TRUE,
    SwapEffect: SWAP_EFFECT = .FLIP_DISCARD,
    Flags: UINT = 0,
};

pub const VIEWPORT = extern struct {
    TopLeftX: FLOAT = 0,
    TopLeftY: FLOAT = 0,
    Width: FLOAT,
    Height: FLOAT,
    MinDepth: FLOAT = 0,
    MaxDepth: FLOAT = 1,
};

pub const BOX = extern struct { left: UINT, top: UINT, front: UINT, right: UINT, bottom: UINT, back: UINT };

pub const BUFFER_DESC = extern struct {
    ByteWidth: UINT,
    Usage: USAGE = .DEFAULT,
    BindFlags: UINT,
    CPUAccessFlags: UINT = 0,
    MiscFlags: UINT = 0,
    StructureByteStride: UINT = 0,
};

pub const TEXTURE2D_DESC = extern struct {
    Width: UINT,
    Height: UINT,
    MipLevels: UINT = 1,
    ArraySize: UINT = 1,
    Format: FORMAT,
    SampleDesc: SAMPLE_DESC = .{},
    Usage: USAGE = .DEFAULT,
    BindFlags: UINT,
    CPUAccessFlags: UINT = 0,
    MiscFlags: UINT = 0,
};

pub const SUBRESOURCE_DATA = extern struct {
    pSysMem: ?*const anyopaque,
    SysMemPitch: UINT = 0,
    SysMemSlicePitch: UINT = 0,
};

pub const MAPPED_SUBRESOURCE = extern struct {
    pData: ?*anyopaque,
    RowPitch: UINT,
    DepthPitch: UINT,
};

pub const INPUT_ELEMENT_DESC = extern struct {
    SemanticName: [*:0]const u8,
    SemanticIndex: UINT = 0,
    Format: FORMAT,
    InputSlot: UINT = 0,
    AlignedByteOffset: UINT = APPEND_ALIGNED_ELEMENT,
    InputSlotClass: INPUT_CLASSIFICATION = .PER_VERTEX_DATA,
    InstanceDataStepRate: UINT = 0,
};

pub const RENDER_TARGET_BLEND_DESC = extern struct {
    BlendEnable: BOOL = w.FALSE,
    SrcBlend: BLEND = .ONE,
    DestBlend: BLEND = .ZERO,
    BlendOp: BLEND_OP = .ADD,
    SrcBlendAlpha: BLEND = .ONE,
    DestBlendAlpha: BLEND = .ZERO,
    BlendOpAlpha: BLEND_OP = .ADD,
    RenderTargetWriteMask: u8 = COLOR_WRITE_ENABLE_ALL,
};

pub const BLEND_DESC = extern struct {
    AlphaToCoverageEnable: BOOL = w.FALSE,
    IndependentBlendEnable: BOOL = w.FALSE,
    RenderTarget: [8]RENDER_TARGET_BLEND_DESC = @splat(.{}),
};

pub const DEPTH_STENCILOP_DESC = extern struct {
    StencilFailOp: STENCIL_OP = .KEEP,
    StencilDepthFailOp: STENCIL_OP = .KEEP,
    StencilPassOp: STENCIL_OP = .KEEP,
    StencilFunc: COMPARISON_FUNC = .ALWAYS,
};

pub const DEPTH_STENCIL_DESC = extern struct {
    DepthEnable: BOOL = w.TRUE,
    DepthWriteMask: DEPTH_WRITE_MASK = .ALL,
    DepthFunc: COMPARISON_FUNC = .LESS,
    StencilEnable: BOOL = w.FALSE,
    StencilReadMask: u8 = 0xFF,
    StencilWriteMask: u8 = 0xFF,
    FrontFace: DEPTH_STENCILOP_DESC = .{},
    BackFace: DEPTH_STENCILOP_DESC = .{},
};

pub const RASTERIZER_DESC = extern struct {
    FillMode: FILL_MODE = .SOLID,
    CullMode: CULL_MODE = .BACK,
    FrontCounterClockwise: BOOL = w.FALSE,
    DepthBias: INT = 0,
    DepthBiasClamp: FLOAT = 0,
    SlopeScaledDepthBias: FLOAT = 0,
    DepthClipEnable: BOOL = w.TRUE,
    ScissorEnable: BOOL = w.FALSE,
    MultisampleEnable: BOOL = w.FALSE,
    AntialiasedLineEnable: BOOL = w.FALSE,
};

pub const SAMPLER_DESC = extern struct {
    Filter: FILTER = .MIN_MAG_MIP_LINEAR,
    AddressU: TEXTURE_ADDRESS_MODE = .CLAMP,
    AddressV: TEXTURE_ADDRESS_MODE = .CLAMP,
    AddressW: TEXTURE_ADDRESS_MODE = .CLAMP,
    MipLODBias: FLOAT = 0,
    MaxAnisotropy: UINT = 1,
    ComparisonFunc: COMPARISON_FUNC = .NEVER,
    BorderColor: [4]FLOAT = .{ 0, 0, 0, 0 },
    MinLOD: FLOAT = 0,
    MaxLOD: FLOAT = std.math.floatMax(f32),
};

pub const SHADER_MACRO = extern struct { Name: ?[*:0]const u8, Definition: ?[*:0]const u8 };

pub const IUnknown = extern struct {
    vtable: *const VTable,
    pub const VTable = extern struct {
        QueryInterface: *const fn (*IUnknown, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
        AddRef: *const fn (*IUnknown) callconv(WINAPI) u32,
        Release: *const fn (*IUnknown) callconv(WINAPI) u32,
    };
};

/// Release any COM object. Accepts `*T` or `?*T`.
pub fn release(obj: anytype) void {
    const T = @TypeOf(obj);
    if (@typeInfo(T) == .optional) {
        if (obj) |o| release(o);
        return;
    }
    const unk: *IUnknown = @ptrCast(@alignCast(obj));
    _ = unk.vtable.Release(unk);
}

/// Release and null out an optional COM pointer.
pub fn safeRelease(ptr: anytype) void {
    if (ptr.*) |o| {
        release(o);
        ptr.* = null;
    }
}

pub fn queryInterface(obj: anytype, comptime T: type) ?*T {
    const unk: *IUnknown = @ptrCast(@alignCast(obj));
    var out: ?*anyopaque = null;
    if (w.FAILED(unk.vtable.QueryInterface(unk, &T.IID, &out))) return null;
    return @ptrCast(@alignCast(out));
}

fn Simple(comptime name: []const u8, comptime iid: ?GUID) type {
    return extern struct {
        vtable: *const IUnknown.VTable,
        pub const interface_name = name;
        pub const IID = if (iid) |g| g else @compileError(name ++ " has no IID declared");
    };
}

pub const ID3D11Resource = Simple("ID3D11Resource", null);
pub const ID3D11Buffer = Simple("ID3D11Buffer", null);
pub const ID3D11Texture2D = Simple("ID3D11Texture2D", .{
    .Data1 = 0x6f15aaf2,
    .Data2 = 0xd208,
    .Data3 = 0x4e89,
    .Data4 = .{ 0x9a, 0xb4, 0x48, 0x95, 0x35, 0xd3, 0x4f, 0x9c },
});
pub const ID3D11RenderTargetView = Simple("ID3D11RenderTargetView", null);
pub const ID3D11DepthStencilView = Simple("ID3D11DepthStencilView", null);
pub const ID3D11ShaderResourceView = Simple("ID3D11ShaderResourceView", null);
pub const ID3D11UnorderedAccessView = Simple("ID3D11UnorderedAccessView", null);
pub const ID3D11VertexShader = Simple("ID3D11VertexShader", null);
pub const ID3D11PixelShader = Simple("ID3D11PixelShader", null);
pub const ID3D11ComputeShader = Simple("ID3D11ComputeShader", null);
pub const ID3D11InputLayout = Simple("ID3D11InputLayout", null);
pub const ID3D11BlendState = Simple("ID3D11BlendState", null);
pub const ID3D11DepthStencilState = Simple("ID3D11DepthStencilState", null);
pub const ID3D11RasterizerState = Simple("ID3D11RasterizerState", null);
pub const ID3D11SamplerState = Simple("ID3D11SamplerState", null);
pub const IDXGIAdapter = Simple("IDXGIAdapter", null);

pub inline fn asResource(obj: anytype) *ID3D11Resource {
    return @ptrCast(@alignCast(obj));
}

pub const ID3DBlob = extern struct {
    vtable: *const VTable,
    pub const VTable = extern struct {
        base: IUnknown.VTable,
        GetBufferPointer: *const fn (*ID3DBlob) callconv(WINAPI) ?*anyopaque,
        GetBufferSize: *const fn (*ID3DBlob) callconv(WINAPI) SIZE_T,
    };
    pub fn bytes(self: *ID3DBlob) []const u8 {
        const p: [*]const u8 = @ptrCast(self.vtable.GetBufferPointer(self).?);
        return p[0..self.vtable.GetBufferSize(self)];
    }
};

pub const IDXGISwapChain = extern struct {
    vtable: *const VTable,
    pub const VTable = extern struct {
        base: IUnknown.VTable,
        // IDXGIObject
        SetPrivateData: Pad,
        SetPrivateDataInterface: Pad,
        GetPrivateData: Pad,
        GetParent: *const fn (*IDXGISwapChain, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
        // IDXGIDeviceSubObject
        GetDevice: Pad,
        // IDXGISwapChain
        Present: *const fn (*IDXGISwapChain, SyncInterval: UINT, Flags: UINT) callconv(WINAPI) HRESULT,
        GetBuffer: *const fn (*IDXGISwapChain, Buffer: UINT, riid: *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
        SetFullscreenState: *const fn (*IDXGISwapChain, BOOL, ?*anyopaque) callconv(WINAPI) HRESULT,
        GetFullscreenState: Pad,
        GetDesc: *const fn (*IDXGISwapChain, *SWAP_CHAIN_DESC) callconv(WINAPI) HRESULT,
        ResizeBuffers: *const fn (*IDXGISwapChain, BufferCount: UINT, Width: UINT, Height: UINT, Format: FORMAT, Flags: UINT) callconv(WINAPI) HRESULT,
        ResizeTarget: Pad,
        GetContainingOutput: Pad,
        GetFrameStatistics: Pad,
        GetLastPresentCount: Pad,
    };
    pub inline fn Present(self: *IDXGISwapChain, sync: UINT, flags: UINT) HRESULT {
        return self.vtable.Present(self, sync, flags);
    }
    pub inline fn GetBuffer(self: *IDXGISwapChain, idx: UINT, comptime T: type) ?*T {
        var out: ?*anyopaque = null;
        if (w.FAILED(self.vtable.GetBuffer(self, idx, &T.IID, &out))) return null;
        return @ptrCast(@alignCast(out));
    }
    pub inline fn ResizeBuffers(self: *IDXGISwapChain, count: UINT, width: UINT, height: UINT, fmt: FORMAT, flags: UINT) HRESULT {
        return self.vtable.ResizeBuffers(self, count, width, height, fmt, flags);
    }
    pub inline fn GetParent(self: *IDXGISwapChain, comptime T: type) ?*T {
        var out: ?*anyopaque = null;
        if (w.FAILED(self.vtable.GetParent(self, &T.IID, &out))) return null;
        return @ptrCast(@alignCast(out));
    }
};

pub const IDXGIFactory = extern struct {
    vtable: *const VTable,
    pub const IID = GUID{ .Data1 = 0x7b7166ec, .Data2 = 0x21c7, .Data3 = 0x44ae, .Data4 = .{ 0xb2, 0x1a, 0xc9, 0xae, 0x32, 0x1a, 0xe3, 0x69 } };
    pub const VTable = extern struct {
        base: IUnknown.VTable,
        SetPrivateData: Pad,
        SetPrivateDataInterface: Pad,
        GetPrivateData: Pad,
        GetParent: Pad,
        EnumAdapters: Pad,
        MakeWindowAssociation: *const fn (*IDXGIFactory, ?w.HWND, UINT) callconv(WINAPI) HRESULT,
        GetWindowAssociation: Pad,
        CreateSwapChain: Pad,
        CreateSoftwareAdapter: Pad,
    };
    pub inline fn MakeWindowAssociation(self: *IDXGIFactory, hwnd: ?w.HWND, flags: UINT) HRESULT {
        return self.vtable.MakeWindowAssociation(self, hwnd, flags);
    }
};

pub const ID3D11Device = extern struct {
    vtable: *const VTable,
    pub const VTable = extern struct {
        base: IUnknown.VTable,
        CreateBuffer: *const fn (*ID3D11Device, *const BUFFER_DESC, ?*const SUBRESOURCE_DATA, ?*?*ID3D11Buffer) callconv(WINAPI) HRESULT,
        CreateTexture1D: Pad,
        CreateTexture2D: *const fn (*ID3D11Device, *const TEXTURE2D_DESC, ?[*]const SUBRESOURCE_DATA, ?*?*ID3D11Texture2D) callconv(WINAPI) HRESULT,
        CreateTexture3D: Pad,
        CreateShaderResourceView: *const fn (*ID3D11Device, *ID3D11Resource, ?*const anyopaque, ?*?*ID3D11ShaderResourceView) callconv(WINAPI) HRESULT,
        CreateUnorderedAccessView: *const fn (*ID3D11Device, *ID3D11Resource, ?*const anyopaque, ?*?*ID3D11UnorderedAccessView) callconv(WINAPI) HRESULT,
        CreateRenderTargetView: *const fn (*ID3D11Device, *ID3D11Resource, ?*const anyopaque, ?*?*ID3D11RenderTargetView) callconv(WINAPI) HRESULT,
        CreateDepthStencilView: *const fn (*ID3D11Device, *ID3D11Resource, ?*const anyopaque, ?*?*ID3D11DepthStencilView) callconv(WINAPI) HRESULT,
        CreateInputLayout: *const fn (*ID3D11Device, [*]const INPUT_ELEMENT_DESC, UINT, *const anyopaque, SIZE_T, ?*?*ID3D11InputLayout) callconv(WINAPI) HRESULT,
        CreateVertexShader: *const fn (*ID3D11Device, *const anyopaque, SIZE_T, ?*anyopaque, ?*?*ID3D11VertexShader) callconv(WINAPI) HRESULT,
        CreateGeometryShader: Pad,
        CreateGeometryShaderWithStreamOutput: Pad,
        CreatePixelShader: *const fn (*ID3D11Device, *const anyopaque, SIZE_T, ?*anyopaque, ?*?*ID3D11PixelShader) callconv(WINAPI) HRESULT,
        CreateHullShader: Pad,
        CreateDomainShader: Pad,
        CreateComputeShader: *const fn (*ID3D11Device, *const anyopaque, SIZE_T, ?*anyopaque, ?*?*ID3D11ComputeShader) callconv(WINAPI) HRESULT,
        CreateClassLinkage: Pad,
        CreateBlendState: *const fn (*ID3D11Device, *const BLEND_DESC, ?*?*ID3D11BlendState) callconv(WINAPI) HRESULT,
        CreateDepthStencilState: *const fn (*ID3D11Device, *const DEPTH_STENCIL_DESC, ?*?*ID3D11DepthStencilState) callconv(WINAPI) HRESULT,
        CreateRasterizerState: *const fn (*ID3D11Device, *const RASTERIZER_DESC, ?*?*ID3D11RasterizerState) callconv(WINAPI) HRESULT,
        CreateSamplerState: *const fn (*ID3D11Device, *const SAMPLER_DESC, ?*?*ID3D11SamplerState) callconv(WINAPI) HRESULT,
        CreateQuery: Pad,
        CreatePredicate: Pad,
        CreateCounter: Pad,
        CreateDeferredContext: Pad,
        OpenSharedResource: Pad,
        CheckFormatSupport: Pad,
        CheckMultisampleQualityLevels: Pad,
        CheckCounterInfo: Pad,
        CheckCounter: Pad,
        CheckFeatureSupport: Pad,
        GetPrivateData: Pad,
        SetPrivateData: Pad,
        SetPrivateDataInterface: Pad,
        GetFeatureLevel: *const fn (*ID3D11Device) callconv(WINAPI) FEATURE_LEVEL,
        GetCreationFlags: Pad,
        GetDeviceRemovedReason: *const fn (*ID3D11Device) callconv(WINAPI) HRESULT,
        GetImmediateContext: *const fn (*ID3D11Device, *?*ID3D11DeviceContext) callconv(WINAPI) void,
        SetExceptionMode: Pad,
        GetExceptionMode: Pad,
    };

    const Self = @This();
    pub inline fn CreateBuffer(self: *Self, desc: *const BUFFER_DESC, data: ?*const SUBRESOURCE_DATA, out: ?*?*ID3D11Buffer) HRESULT {
        return self.vtable.CreateBuffer(self, desc, data, out);
    }
    pub inline fn CreateTexture2D(self: *Self, desc: *const TEXTURE2D_DESC, data: ?[*]const SUBRESOURCE_DATA, out: ?*?*ID3D11Texture2D) HRESULT {
        return self.vtable.CreateTexture2D(self, desc, data, out);
    }
    pub inline fn CreateShaderResourceView(self: *Self, res: *ID3D11Resource, desc: ?*const anyopaque, out: ?*?*ID3D11ShaderResourceView) HRESULT {
        return self.vtable.CreateShaderResourceView(self, res, desc, out);
    }
    pub inline fn CreateUnorderedAccessView(self: *Self, res: *ID3D11Resource, desc: ?*const anyopaque, out: ?*?*ID3D11UnorderedAccessView) HRESULT {
        return self.vtable.CreateUnorderedAccessView(self, res, desc, out);
    }
    pub inline fn CreateRenderTargetView(self: *Self, res: *ID3D11Resource, desc: ?*const anyopaque, out: ?*?*ID3D11RenderTargetView) HRESULT {
        return self.vtable.CreateRenderTargetView(self, res, desc, out);
    }
    pub inline fn CreateDepthStencilView(self: *Self, res: *ID3D11Resource, desc: ?*const anyopaque, out: ?*?*ID3D11DepthStencilView) HRESULT {
        return self.vtable.CreateDepthStencilView(self, res, desc, out);
    }
    pub inline fn CreateInputLayout(self: *Self, elems: []const INPUT_ELEMENT_DESC, bytecode: []const u8, out: ?*?*ID3D11InputLayout) HRESULT {
        return self.vtable.CreateInputLayout(self, elems.ptr, @intCast(elems.len), bytecode.ptr, bytecode.len, out);
    }
    pub inline fn CreateVertexShader(self: *Self, bytecode: []const u8, out: ?*?*ID3D11VertexShader) HRESULT {
        return self.vtable.CreateVertexShader(self, bytecode.ptr, bytecode.len, null, out);
    }
    pub inline fn CreatePixelShader(self: *Self, bytecode: []const u8, out: ?*?*ID3D11PixelShader) HRESULT {
        return self.vtable.CreatePixelShader(self, bytecode.ptr, bytecode.len, null, out);
    }
    pub inline fn CreateComputeShader(self: *Self, bytecode: []const u8, out: ?*?*ID3D11ComputeShader) HRESULT {
        return self.vtable.CreateComputeShader(self, bytecode.ptr, bytecode.len, null, out);
    }
    pub inline fn CreateBlendState(self: *Self, desc: *const BLEND_DESC, out: ?*?*ID3D11BlendState) HRESULT {
        return self.vtable.CreateBlendState(self, desc, out);
    }
    pub inline fn CreateDepthStencilState(self: *Self, desc: *const DEPTH_STENCIL_DESC, out: ?*?*ID3D11DepthStencilState) HRESULT {
        return self.vtable.CreateDepthStencilState(self, desc, out);
    }
    pub inline fn CreateRasterizerState(self: *Self, desc: *const RASTERIZER_DESC, out: ?*?*ID3D11RasterizerState) HRESULT {
        return self.vtable.CreateRasterizerState(self, desc, out);
    }
    pub inline fn CreateSamplerState(self: *Self, desc: *const SAMPLER_DESC, out: ?*?*ID3D11SamplerState) HRESULT {
        return self.vtable.CreateSamplerState(self, desc, out);
    }
    pub inline fn GetFeatureLevel(self: *Self) FEATURE_LEVEL {
        return self.vtable.GetFeatureLevel(self);
    }
    pub inline fn GetDeviceRemovedReason(self: *Self) HRESULT {
        return self.vtable.GetDeviceRemovedReason(self);
    }
};

pub const ID3D11DeviceContext = extern struct {
    vtable: *const VTable,
    pub const VTable = extern struct {
        base: IUnknown.VTable,
        GetDevice: Pad,
        GetPrivateData: Pad,
        SetPrivateData: Pad,
        SetPrivateDataInterface: Pad,

        VSSetConstantBuffers: *const fn (*Self, UINT, UINT, ?[*]const ?*ID3D11Buffer) callconv(WINAPI) void, // 7
        PSSetShaderResources: *const fn (*Self, UINT, UINT, ?[*]const ?*ID3D11ShaderResourceView) callconv(WINAPI) void,
        PSSetShader: *const fn (*Self, ?*ID3D11PixelShader, ?[*]const ?*anyopaque, UINT) callconv(WINAPI) void,
        PSSetSamplers: *const fn (*Self, UINT, UINT, ?[*]const ?*ID3D11SamplerState) callconv(WINAPI) void,
        VSSetShader: *const fn (*Self, ?*ID3D11VertexShader, ?[*]const ?*anyopaque, UINT) callconv(WINAPI) void,
        DrawIndexed: *const fn (*Self, UINT, UINT, INT) callconv(WINAPI) void,
        Draw: *const fn (*Self, UINT, UINT) callconv(WINAPI) void,
        Map: *const fn (*Self, *ID3D11Resource, UINT, MAP, UINT, *MAPPED_SUBRESOURCE) callconv(WINAPI) HRESULT,
        Unmap: *const fn (*Self, *ID3D11Resource, UINT) callconv(WINAPI) void,
        PSSetConstantBuffers: *const fn (*Self, UINT, UINT, ?[*]const ?*ID3D11Buffer) callconv(WINAPI) void,
        IASetInputLayout: *const fn (*Self, ?*ID3D11InputLayout) callconv(WINAPI) void,
        IASetVertexBuffers: *const fn (*Self, UINT, UINT, ?[*]const ?*ID3D11Buffer, ?[*]const UINT, ?[*]const UINT) callconv(WINAPI) void,
        IASetIndexBuffer: *const fn (*Self, ?*ID3D11Buffer, FORMAT, UINT) callconv(WINAPI) void,
        DrawIndexedInstanced: *const fn (*Self, UINT, UINT, UINT, INT, UINT) callconv(WINAPI) void,
        DrawInstanced: *const fn (*Self, UINT, UINT, UINT, UINT) callconv(WINAPI) void,
        GSSetConstantBuffers: Pad,
        GSSetShader: Pad,
        IASetPrimitiveTopology: *const fn (*Self, PRIMITIVE_TOPOLOGY) callconv(WINAPI) void,
        VSSetShaderResources: *const fn (*Self, UINT, UINT, ?[*]const ?*ID3D11ShaderResourceView) callconv(WINAPI) void,
        VSSetSamplers: *const fn (*Self, UINT, UINT, ?[*]const ?*ID3D11SamplerState) callconv(WINAPI) void,
        Begin: Pad,
        End: Pad,
        GetData: Pad,
        SetPredication: Pad,
        GSSetShaderResources: Pad,
        GSSetSamplers: Pad,
        OMSetRenderTargets: *const fn (*Self, UINT, ?[*]const ?*ID3D11RenderTargetView, ?*ID3D11DepthStencilView) callconv(WINAPI) void, // 33
        OMSetRenderTargetsAndUnorderedAccessViews: Pad,
        OMSetBlendState: *const fn (*Self, ?*ID3D11BlendState, ?*const [4]FLOAT, UINT) callconv(WINAPI) void,
        OMSetDepthStencilState: *const fn (*Self, ?*ID3D11DepthStencilState, UINT) callconv(WINAPI) void,
        SOSetTargets: Pad,
        DrawAuto: Pad,
        DrawIndexedInstancedIndirect: Pad,
        DrawInstancedIndirect: Pad,
        Dispatch: *const fn (*Self, UINT, UINT, UINT) callconv(WINAPI) void, // 41
        DispatchIndirect: Pad,
        RSSetState: *const fn (*Self, ?*ID3D11RasterizerState) callconv(WINAPI) void, // 43
        RSSetViewports: *const fn (*Self, UINT, ?[*]const VIEWPORT) callconv(WINAPI) void,
        RSSetScissorRects: *const fn (*Self, UINT, ?[*]const w.RECT) callconv(WINAPI) void,
        CopySubresourceRegion: Pad,
        CopyResource: *const fn (*Self, *ID3D11Resource, *ID3D11Resource) callconv(WINAPI) void, // 47
        UpdateSubresource: *const fn (*Self, *ID3D11Resource, UINT, ?*const BOX, *const anyopaque, UINT, UINT) callconv(WINAPI) void,
        CopyStructureCount: Pad,
        ClearRenderTargetView: *const fn (*Self, *ID3D11RenderTargetView, *const [4]FLOAT) callconv(WINAPI) void, // 50
        ClearUnorderedAccessViewUint: Pad,
        ClearUnorderedAccessViewFloat: Pad,
        ClearDepthStencilView: *const fn (*Self, *ID3D11DepthStencilView, UINT, FLOAT, u8) callconv(WINAPI) void, // 53
        GenerateMips: *const fn (*Self, *ID3D11ShaderResourceView) callconv(WINAPI) void, // 54
        SetResourceMinLOD: Pad,
        GetResourceMinLOD: Pad,
        ResolveSubresource: Pad,
        ExecuteCommandList: Pad,
        HSSetShaderResources: Pad,
        HSSetShader: Pad,
        HSSetSamplers: Pad,
        HSSetConstantBuffers: Pad,
        DSSetShaderResources: Pad,
        DSSetShader: Pad,
        DSSetSamplers: Pad,
        DSSetConstantBuffers: Pad,
        CSSetShaderResources: *const fn (*Self, UINT, UINT, ?[*]const ?*ID3D11ShaderResourceView) callconv(WINAPI) void, // 67
        CSSetUnorderedAccessViews: *const fn (*Self, UINT, UINT, ?[*]const ?*ID3D11UnorderedAccessView, ?[*]const UINT) callconv(WINAPI) void,
        CSSetShader: *const fn (*Self, ?*ID3D11ComputeShader, ?[*]const ?*anyopaque, UINT) callconv(WINAPI) void,
        CSSetSamplers: *const fn (*Self, UINT, UINT, ?[*]const ?*ID3D11SamplerState) callconv(WINAPI) void,
        CSSetConstantBuffers: *const fn (*Self, UINT, UINT, ?[*]const ?*ID3D11Buffer) callconv(WINAPI) void, // 71
        _getters: [38]Pad, // 72..109: VSGetConstantBuffers .. CSGetConstantBuffers
        ClearState: *const fn (*Self) callconv(WINAPI) void, // 110
        Flush: *const fn (*Self) callconv(WINAPI) void, // 111
        GetType: Pad,
        GetContextFlags: Pad,
        FinishCommandList: Pad,
    };

    const Self = @This();

    pub inline fn IASetInputLayout(self: *Self, layout: ?*ID3D11InputLayout) void {
        self.vtable.IASetInputLayout(self, layout);
    }
    pub inline fn IASetPrimitiveTopology(self: *Self, topo: PRIMITIVE_TOPOLOGY) void {
        self.vtable.IASetPrimitiveTopology(self, topo);
    }
    pub inline fn IASetVertexBuffers(self: *Self, start: UINT, buffers: []const ?*ID3D11Buffer, strides: []const UINT, offsets: []const UINT) void {
        std.debug.assert(buffers.len == strides.len and buffers.len == offsets.len);
        self.vtable.IASetVertexBuffers(self, start, @intCast(buffers.len), buffers.ptr, strides.ptr, offsets.ptr);
    }
    pub inline fn IASetIndexBuffer(self: *Self, buf: ?*ID3D11Buffer, fmt: FORMAT, offset: UINT) void {
        self.vtable.IASetIndexBuffer(self, buf, fmt, offset);
    }
    pub inline fn VSSetShader(self: *Self, sh: ?*ID3D11VertexShader) void {
        self.vtable.VSSetShader(self, sh, null, 0);
    }
    pub inline fn PSSetShader(self: *Self, sh: ?*ID3D11PixelShader) void {
        self.vtable.PSSetShader(self, sh, null, 0);
    }
    pub inline fn CSSetShader(self: *Self, sh: ?*ID3D11ComputeShader) void {
        self.vtable.CSSetShader(self, sh, null, 0);
    }
    pub inline fn VSSetConstantBuffers(self: *Self, start: UINT, bufs: []const ?*ID3D11Buffer) void {
        self.vtable.VSSetConstantBuffers(self, start, @intCast(bufs.len), bufs.ptr);
    }
    pub inline fn PSSetConstantBuffers(self: *Self, start: UINT, bufs: []const ?*ID3D11Buffer) void {
        self.vtable.PSSetConstantBuffers(self, start, @intCast(bufs.len), bufs.ptr);
    }
    pub inline fn CSSetConstantBuffers(self: *Self, start: UINT, bufs: []const ?*ID3D11Buffer) void {
        self.vtable.CSSetConstantBuffers(self, start, @intCast(bufs.len), bufs.ptr);
    }
    pub inline fn VSSetShaderResources(self: *Self, start: UINT, views: []const ?*ID3D11ShaderResourceView) void {
        self.vtable.VSSetShaderResources(self, start, @intCast(views.len), views.ptr);
    }
    pub inline fn PSSetShaderResources(self: *Self, start: UINT, views: []const ?*ID3D11ShaderResourceView) void {
        self.vtable.PSSetShaderResources(self, start, @intCast(views.len), views.ptr);
    }
    pub inline fn CSSetShaderResources(self: *Self, start: UINT, views: []const ?*ID3D11ShaderResourceView) void {
        self.vtable.CSSetShaderResources(self, start, @intCast(views.len), views.ptr);
    }
    pub inline fn CSSetUnorderedAccessViews(self: *Self, start: UINT, views: []const ?*ID3D11UnorderedAccessView) void {
        self.vtable.CSSetUnorderedAccessViews(self, start, @intCast(views.len), views.ptr, null);
    }
    pub inline fn VSSetSamplers(self: *Self, start: UINT, s: []const ?*ID3D11SamplerState) void {
        self.vtable.VSSetSamplers(self, start, @intCast(s.len), s.ptr);
    }
    pub inline fn PSSetSamplers(self: *Self, start: UINT, s: []const ?*ID3D11SamplerState) void {
        self.vtable.PSSetSamplers(self, start, @intCast(s.len), s.ptr);
    }
    pub inline fn CSSetSamplers(self: *Self, start: UINT, s: []const ?*ID3D11SamplerState) void {
        self.vtable.CSSetSamplers(self, start, @intCast(s.len), s.ptr);
    }
    pub inline fn OMSetRenderTargets(self: *Self, rtvs: []const ?*ID3D11RenderTargetView, dsv: ?*ID3D11DepthStencilView) void {
        self.vtable.OMSetRenderTargets(self, @intCast(rtvs.len), rtvs.ptr, dsv);
    }
    pub inline fn OMSetBlendState(self: *Self, state: ?*ID3D11BlendState, factor: ?*const [4]f32, mask: UINT) void {
        self.vtable.OMSetBlendState(self, state, factor, mask);
    }
    pub inline fn OMSetDepthStencilState(self: *Self, state: ?*ID3D11DepthStencilState, ref: UINT) void {
        self.vtable.OMSetDepthStencilState(self, state, ref);
    }
    pub inline fn RSSetState(self: *Self, state: ?*ID3D11RasterizerState) void {
        self.vtable.RSSetState(self, state);
    }
    pub inline fn RSSetViewports(self: *Self, vps: []const VIEWPORT) void {
        self.vtable.RSSetViewports(self, @intCast(vps.len), vps.ptr);
    }
    pub inline fn RSSetScissorRects(self: *Self, rects: []const w.RECT) void {
        self.vtable.RSSetScissorRects(self, @intCast(rects.len), rects.ptr);
    }
    pub inline fn Draw(self: *Self, vertex_count: UINT, start: UINT) void {
        self.vtable.Draw(self, vertex_count, start);
    }
    pub inline fn DrawIndexed(self: *Self, index_count: UINT, start_index: UINT, base_vertex: INT) void {
        self.vtable.DrawIndexed(self, index_count, start_index, base_vertex);
    }
    pub inline fn DrawInstanced(self: *Self, verts_per_instance: UINT, instances: UINT, start_vertex: UINT, start_instance: UINT) void {
        self.vtable.DrawInstanced(self, verts_per_instance, instances, start_vertex, start_instance);
    }
    pub inline fn DrawIndexedInstanced(self: *Self, idx_per_instance: UINT, instances: UINT, start_index: UINT, base_vertex: INT, start_instance: UINT) void {
        self.vtable.DrawIndexedInstanced(self, idx_per_instance, instances, start_index, base_vertex, start_instance);
    }
    pub inline fn Dispatch(self: *Self, x: UINT, y: UINT, z: UINT) void {
        self.vtable.Dispatch(self, x, y, z);
    }
    pub inline fn Map(self: *Self, res: *ID3D11Resource, sub: UINT, kind: MAP, flags: UINT, out: *MAPPED_SUBRESOURCE) HRESULT {
        return self.vtable.Map(self, res, sub, kind, flags, out);
    }
    pub inline fn Unmap(self: *Self, res: *ID3D11Resource, sub: UINT) void {
        self.vtable.Unmap(self, res, sub);
    }
    pub inline fn UpdateSubresource(self: *Self, res: *ID3D11Resource, sub: UINT, box: ?*const BOX, data: *const anyopaque, row_pitch: UINT, depth_pitch: UINT) void {
        self.vtable.UpdateSubresource(self, res, sub, box, data, row_pitch, depth_pitch);
    }
    pub inline fn CopyResource(self: *Self, dst: *ID3D11Resource, src: *ID3D11Resource) void {
        self.vtable.CopyResource(self, dst, src);
    }
    pub inline fn ClearRenderTargetView(self: *Self, rtv: *ID3D11RenderTargetView, color: *const [4]f32) void {
        self.vtable.ClearRenderTargetView(self, rtv, color);
    }
    pub inline fn ClearDepthStencilView(self: *Self, dsv: *ID3D11DepthStencilView, flags: UINT, depth: f32, stencil: u8) void {
        self.vtable.ClearDepthStencilView(self, dsv, flags, depth, stencil);
    }
    pub inline fn GenerateMips(self: *Self, srv: *ID3D11ShaderResourceView) void {
        self.vtable.GenerateMips(self, srv);
    }
    pub inline fn ClearState(self: *Self) void {
        self.vtable.ClearState(self);
    }
    pub inline fn Flush(self: *Self) void {
        self.vtable.Flush(self);
    }
};

comptime {
    const slot = struct {
        fn of(comptime T: type, comptime field: []const u8) usize {
            return @offsetOf(T, field) / @sizeOf(usize);
        }
    }.of;
    const C = ID3D11DeviceContext.VTable;
    std.debug.assert(slot(C, "VSSetConstantBuffers") == 7);
    std.debug.assert(slot(C, "IASetPrimitiveTopology") == 24);
    std.debug.assert(slot(C, "OMSetRenderTargets") == 33);
    std.debug.assert(slot(C, "RSSetState") == 43);
    std.debug.assert(slot(C, "ClearRenderTargetView") == 50);
    std.debug.assert(slot(C, "CSSetConstantBuffers") == 71);
    std.debug.assert(slot(C, "ClearState") == 110);
    std.debug.assert(slot(C, "FinishCommandList") == 114);
    const D = ID3D11Device.VTable;
    std.debug.assert(slot(D, "CreateBuffer") == 3);
    std.debug.assert(slot(D, "CreateRenderTargetView") == 9);
    std.debug.assert(slot(D, "CreateBlendState") == 20);
    std.debug.assert(slot(D, "GetFeatureLevel") == 37);
    std.debug.assert(slot(D, "GetImmediateContext") == 40);
    std.debug.assert(slot(IDXGISwapChain.VTable, "Present") == 8);
    std.debug.assert(slot(IDXGISwapChain.VTable, "ResizeBuffers") == 13);
    std.debug.assert(slot(IDXGIFactory.VTable, "MakeWindowAssociation") == 8);
    std.debug.assert(@sizeOf(SWAP_CHAIN_DESC) == if (@sizeOf(usize) == 8) 72 else 60);
    std.debug.assert(@sizeOf(BLEND_DESC) == 264);
    std.debug.assert(@sizeOf(DEPTH_STENCIL_DESC) == 52);
    std.debug.assert(@sizeOf(RASTERIZER_DESC) == 40);
    std.debug.assert(@sizeOf(SAMPLER_DESC) == 52);
}

pub extern "d3d11" fn D3D11CreateDeviceAndSwapChain(
    pAdapter: ?*IDXGIAdapter,
    DriverType: DRIVER_TYPE,
    Software: ?w.HMODULE,
    Flags: UINT,
    pFeatureLevels: ?[*]const FEATURE_LEVEL,
    FeatureLevels: UINT,
    SDKVersion: UINT,
    pSwapChainDesc: ?*const SWAP_CHAIN_DESC,
    ppSwapChain: ?*?*IDXGISwapChain,
    ppDevice: ?*?*ID3D11Device,
    pFeatureLevel: ?*FEATURE_LEVEL,
    ppImmediateContext: ?*?*ID3D11DeviceContext,
) callconv(WINAPI) HRESULT;

pub extern "d3dcompiler_47" fn D3DCompile(
    pSrcData: *const anyopaque,
    SrcDataSize: SIZE_T,
    pSourceName: ?[*:0]const u8,
    pDefines: ?[*]const SHADER_MACRO,
    pInclude: ?*anyopaque,
    pEntrypoint: [*:0]const u8,
    pTarget: [*:0]const u8,
    Flags1: UINT,
    Flags2: UINT,
    ppCode: *?*ID3DBlob,
    ppErrorMsgs: ?*?*ID3DBlob,
) callconv(WINAPI) HRESULT;
