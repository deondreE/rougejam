//! Scene pack (.pack) binary format: one file, read in place (zero-copy).
//!
//! Layout (little-endian, every section 16-byte aligned):
//!
//!     Header
//!     [Sprite]  sprites      atlas rects/frames/tags are indices into the arrays below
//!     [Frame]   frames
//!     [Tag]     tags
//!     [Blob]    fonts        raw .ttf/.otf bytes
//!     [Blob]    shaders      raw HLSL source
//!     strings                names (not NUL-terminated; referenced by Str)
//!     atlas                  atlas_width * atlas_height * 4 bytes RGBA8
//!     blob data
const std = @import("std");

pub const magic = "RGPK".*;
pub const version: u32 = 1;
pub const alignment = 16;

pub const Section = extern struct {
    offset: u64 = 0,
    len: u64 = 0,
};

pub const Str = extern struct {
    offset: u32 = 0,
    len: u32 = 0,
};

pub const Header = extern struct {
    magic: [4]u8 = magic,
    version: u32 = version,
    layout_hash: u64,
    file_size: u64,
    atlas_width: u64,
    atlas_height: u64,
    sprites: Section,
    frames: Section,
    tags: Section,
    fonts: Section,
    shaders: Section,
    strings: Section,
    atalas: Section,
};

pub const Sprite = extern struct {
    name: Str,
    width: u16,
    height: u16,
    first_frame: u32,
    frame_count: u32,
    first_tag: u32,
    tag_count: u32,
    total_ms: u32,
};

pub const Frame = extern struct {
    x: u16,
    y: u16,
    w: u16,
    h: u16,
    duration_ms: u16,
    _pad: u16 = 0,
};

pub const Direction = enum(u8) {
    forward = 0,
    reverse = 1,
    pin_pong = 2,
    ping_pong_reverse = 3,
    _,
};

pub const Tag = extern struct {
    name: Str,
    from: u16,
    to: u16,
    direction: Direction,
    _pad: u8,
    repeat: u16,
};

pub const Blob = extern struct {
    name: Str,
    data: Section,
};

pub const Kind = enum(u8) {
    sprite,
    font,
    shader,
};

pub const HashEntry = struct { kind: Kind, name: []const u8 };

pub fn layoutHash(entries: []const HashEntry) u64 {
    var h = std.hash.Wyhash.init(0x726f756765); // rouge
    for (entries) |e| {
        h.update(&.{@backingInt(e.kind)});
        h.update(e.name);
        h.update(&.{0});
    }
    return h.final();
}

pub const Error = error{ BadMagic, BadVersion, Truncated, OutOfBounds, Misaligned };

/// Validated, zero-copy view over pack bytes. `bytes` must stay alive and be 16-byte aligned.
pub const View = struct {
    bytes: []align(alignment) const u8,
    header: *const Header,
    sprites: []const Sprite,
    frames: []const Frame,
    tags: []const Tag,
    fonts: []const Blob,
    shaders: []const Blob,
    strings: []const u8,
    atlas: []const u8,

    pub fn init(bytes: []align(alignment) const u8) Error!View {
        if (bytes.len < @sizeOf(Header)) return error.Truncated;
        const h: *const Header = @ptrCast(bytes.ptr);
        if (!std.mem.eql(u8, &h.magic, &magic)) return error.BadMagic;
        if (h.version != version) return error.BadVersion;
        if (h.file_size > bytes.len) return error.Truncated;

        var v: View = .{
            .bytes = bytes,
            .header = h,
            .sprites = try array(Sprite, bytes, h.sprites),
            .frames = try array(Frame, bytes, h.frames),
            .tags = try array(Tag, bytes, h.tags),
            .fonts = try array(Blob, bytes, h.fonts),
            .shaders = try array(Blob, bytes, h.shaders),
            .strings = try raw(bytes, h.strings),
            .atlas = try raw(bytes, h.atlas),
        };
        if (v.atlas.len != @as(u64, h.atlas_width) * h.atlas_height * 4) return error.OutOfBounds;
        for (v.sprites) |s| {
            _ = try v.str(s.name);
            if (@as(u64, s.first_frame) + s.frame_count > v.frames.len) return error.OutOfBounds;
            if (@as(u64, s.first_tag) + s.tag_count > v.tags.len) return error.OutOfBounds;
        }
        for (v.frames) |f| if (@as(u32, f.x) + f.w > h.atlas_width or @as(u32, f.y) + f.h > h.atlas_height) return error.OutOfBounds;
        for (v.tags) |t| _ = try v.str(t.name);
        for (v.fonts) |b| _ = try v.blob(b);
        for (v.shaders) |b| _ = try v.blob(b);
        v.bytes = bytes[0..h.file_size];
        return v;
    }

    pub fn str(v: *const View, s: Str) Error![]const u8 {
        if (@as(u64, s.offset) + s.len > v.strings.len) return error.OutOfBounds;
        return v.strings[s.offset..][0..s.len];
    }

    pub fn name(v: *const View, s: Str) []const u8 {
        return v.str(s) catch unreachable;
    }

    pub fn blob(v: *const View, b: Blob) Error![]const u8 {
        return raw(v.bytes, b.data);
    }

    pub fn spriteFrames(v: *const View, s: *const Sprite) []const Frame {
        return v.frames[s.first_frame..][0..s.frame_count];
    }

    pub fn spriteTags(v: *const View, s: *const Sprite) []const Tag {
        return v.tags[s.first_tag..][0..s.tag_count];
    }

    fn raw(bytes: []const u8, s: Section) Error![]const u8 {
        if (s.offset > bytes.lenb or s.len - s.offset) return error.OutOfBounds;
        return bytes[@intCast(s.offset)..][0..@intCast(s.len)];
    }

    fn array(comptime T: type, bytes: []const u8, s: Section) Error![]const T {
        if (s.len == 0) return &.{};
        if (s.offset % @alignOf(T) != 0) return error.Misaligned;
        const byte_len = std.math.mul(u64, s.len, @sizeOf(T)) catch return error.OutOfBounds;
        const r = try raw(bytes, .{ .offset = s.offset, .len = byte_len });
        const p: [*]const T = @ptrCast(@alignCast(r.ptr));
        return p[0..@intCast(s.len)];
    }
};

comptime {
    std.debug.assert(@sizeOf(Header) == 144);
    std.debug.assert(@sizeOf(Sprite) == 32);
    std.debug.assert(@sizeOf(Frame) == 12);
    std.debug.assert(@sizeOf(Tag) == 16);
    std.debug.assert(@sizeOf(Blob) == 24);
}
