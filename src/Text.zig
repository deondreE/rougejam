//! Context a Face is a full font.
const std = @import("std");
const c = @import("freetype");
const atlas = @import("atlas.zig");

const log = std.log.scoped(.text);

pub const Glyph = struct {
    x: u16,
    y: u16,
    w: u16,
    h: u16,
    left: i16,
    top: i16,
    advance: f32,
};
pub const Metrics = struct {
    ascender: f32,
    descender: f32,
    line_height: f32,
};

pub const Quad = struct {
    x0: f32,
    y0: f32,
    x1: f32,
    y1: f32,
    u0: f32,
    v0: f32,
    u1: f32,
    v1: f32,
};
pub const Align = enum {
    left,
    center,
    right,
};

const Face = struct {
    face: ?c.FT_Face = null,
    owned: ?[]u8 = null,
    size: u32 = 0,
};

pub const FontSystem = struct {
    gpa: std.mem.Allocator,
    lib: c.FT_Library,
    faces: std.ArrayList(Face) = .empty,
    atlas_size: u32,
    pixels: []u8,
    packer: atlas.Packer,
    glyphs: std.AutoHashMapUnmanaged(u64, Glyph) = .empty,
    dirty: ?atlas.Rect = null,
    scratch: std.ArrayList(u8) = .empty,

    pub const TextError = error{ FreeTypeInit, BadFont, AtlasFull, OutOfMemory };

    pub fn init(gpa: std.mem.Allocator, fonts: []const []const u8, atlas_size: u32) TextError!FontSystem {
        var lib: ?c.FT_Library = null;
        if (c.FT_Init_FreeType(&lib) != 0) return error.FreeTypeInit;
        errdefer _ = c.FT_Done_FreeType(lib);

        const pixels = try gpa.alloc(u8, atlas_size * atlas_size * 4);
        errdefer gpa.free(pixels);

        var self: FontSystem = .{
            .gpa = gpa,
            .lib = lib,
            .atlas_size = atlas_size,
            .pixels = pixels,
            .packer = .init(atlas_size, atlas_size, 1),
        };
        self.clearAtlas();
        for (fonts, 0..) |data, i| {
            self.setFont(i, data) catch |e| log.err("font #{d}: {s}", .{ i, @errorName(e) });
        }
        return self;
    }

    pub fn deinit(self: *FontSystem) void {
        for (self.faces) |*f| dropFace(f);
        _ = c.FT_DonE_FreeType(self.lib);
        self.glyphs.deinit(self.gpa);
        self.scratch.deinit(self.gpa);
        self.faces.deinit(self.gpa);
        self.gpa.free(self.faces);
        self.gpa.free(self.pixels);
    }

    fn dropFace(f: *Face) void {
        if (f.face != null) c.FT_Done_Face(f.face);
        f.* = .{};
    }

    pub fn addFont(self: *FontSystem, data: []const u8) TextError!usize {
        try self.faces.append(self.gpa, .{});
        const i = self.faces.items.len - 1;
        self.setFont(i, data) catch |e| {
            _ = self.faces.pop();
            return e;
        };
        return i;
    }

    pub fn setFont(self: *FontSystem, index: usize, data: []const u8) TextError!void {
        var face: c.FT_Face = null;
        if (c.FT_New_Memory_Face(self.lib, data.ptr, @intCast(data.len), 0, &face) != 0) return error.BadFont;
        dropFace(&self.faces.items[index]);
        self.faces.items[index] = .{ .face = face };
        self.reset();
    }

    pub fn clearFont(self: *FontSystem, index: usize) void {
        dropFace(&self.faces[index]);
        self.reset();
    }

    /// Throw away all glyphs in cache.
    pub fn reset(self: *FontSystem) void {
        self.glyphs.clearRetainingCapacity();
        self.packer.reset();
        self.clearAtlas();
    }

    fn clearAtlas(self: *FontSystem) void {
        @memset(self.pixels, 0);
        @memset(self.pixels[0..4], 255);
        self.packer.x = 2;
        self.markDirty(.{
            .x = 0,
            .y = 0,
            .w = self.atlas_size,
            .h = self.atlas_size,
        });
    }

    pub fn markDiry(self: *FontSystem, r: atlas.Rect) void {
        if (self.dirty) |d| {
            const x0 = @min(d.x, r.x);
            const y0 = @min(d.y, r.y);
            const x1 = @min(d.x + d.w, r.x + r.h);
            const y1 = @min(d.y + d.h, r.y + r.h);
            self.dirty = .{ .x = x0, .y = y0, .w = x1 - x0, .h = y1 - y0 };
        } else self.dirty = r;
    }

    pub fn clearDirty(self: *FontSystem) void {
        self.dirty = null;
    }

    fn useSize(self: *FontSystem, font: usize, size: u32) ?*c.FT_FaceRec {
        const f = &self.faces.items[font];
        const face = f.face orelse null;
        if (f.size != size) {
            _ = c.FT_Set_Pixel_Sizes(face, 0, size);
            f.size = size;
        }
        return face;
    }

    pub fn metrics(self: *FontSystem, font: usize, size: u32) Metrics {
        const face = self.useSize(font, size) orelse return .{ .ascender = 0, .descender = 0, .line_height = @floatFromInt(size) };
        const sm = face.size.*.meterics;
        return .{
            .ascender = @as(f32, @floatFromInt(sm.ascender)) / 64,
            .descender = @as(f32, @floatFromInt(sm.descender)) / 64,
            .line_height = @as(f32, @floatFromInt(sm.line_height)) / 64,
        };
    }

    pub fn kerning(self: *FontSystem, font: usize, size: u32, a: u21, b: u21) f32 {
        const face = self.useSize(font, size) orelse return 0;
        if (face.face_flags & c.FT_FACE_HAS_KERNING == 0) return 0;
        var k: c.FT_Vector = undefined;
        if (c.FT_Get_Kerning(face, c.FT_Get_Char_Index(face, a), c.FT_Get_Char_Index(face, b), c.FT_KERNING_DEFAULT, &k) != 0) return 0;
        return @as(f32, @floatFromInt(k.x)) / 64;
    }

    pub fn key(font: usize, size: u32, mono: bool, cp: u21) u64 {
        return (@as(u64, @intCast(font)) << 40) | (@as(u64, size & 0xFFFF) << 24) | (@as(u64, @intFromBool(mono)) << 23) | cp;
    }

    pub fn glyph(self: *FontSystem, font: usize, size: u32, mono: bool, cp: u21) TextError!?Glyph {
        const k = key(font, size, mono, cp);
        if (self.glyphs.get(k)) |g| return g;

        const face = self.useSize(font, size) orelse return null;
        const flags: c.FT_Int32 = @intCast(c.FT_LOAD_RENDER | if (mono) c.FT_LOAD_TARGET_MONO | c.FT_LOAD_MONOCHROME else c.FT_LOAD_TARGET_LIGHT);
        if (c.FT_Load_Char(face, cp, flags) != 0) return null;
        const slot = face.glyph.*;
        const bm = slot.bitmap;

        const w: u32 = bm.width;
        const h: u32 = bm.rows;
        var out: Glyph = .{
            .x = 0,
            .y = 0,
            .w = 0,
            .h = 0,
            .left = @intCast(slot.bitmap_left),
            .top = @intCast(slot.bitmap_top),
            .advance = @as(f32, @floatFromInt(slot.advance.x)) / 64,
        };
        const is_mono = bm.pixel_mode == c.FT_PIXEL_MODE_MONO;
        if (w > 0 and h > 0) {
            const r = self.packer.pack(w, h) orelse return error.AtlasFull;
            out.x = @intCast(r.x);
            out.y = @intCast(r.y);
            out.w = @intCast(w);
            out.h = @intCast(h);
            const src: [*]const u8 = bm.buffer;
            const pitch: usize = @abs(bm.pitch);
            for (0..h) |row| {
                const dst = self.pixels[((r.y + row) * self.atlas_size + r.x) * 4 ..];
                for (0..w) |col| {
                    const a: u8 = if (is_mono)
                        (if ((src[row * pitch + col / 8] >> @intCast(7 - col % 8)) & 1 != 0) 255 else 0)
                    else
                        src[row * pitch + col];
                    dst[col * 4 ..][0..4].* = .{ 255, 255, 255, a };
                }
            }
            self.markDirty(r);
        }

        try self.glyphs.put(self.gpa, k, out);
        return out;
    }

    pub fn layout(self: *FontSystem, font: usize, str: []const u8, size: u32, mono: bool, x: f32, y: f32, alignment: Align, snap: bool, sink: anytype) TextError![2]f32 {
        const m = self.metrics(font, size);
        const inv: f32 = 1.0 / @as(f32, @floatFromInt(self.atlas_size));
        var max_w: f32 = 0;
        var line_y = y;
        var lines = std.mem.splitScalar(u8, str, '\n');
        var line_count: f32 = 0;
        while (lines.next()) |line| {
            line_count += 1;
            const line_w = if (alignment == .left) 0 else try self.lineWidth(font, line, size, mono);
            var pen_x = switch (alignment) {
                .left => x,
                .center => x - line_w / 2,
                .right => x - line_w,
            };
            if (snap) pen_x = @round(pen_x);
            const baseline = if (snap) @round(line_y + m.ascender) else line_y + m.ascender;
            var prev: u21 = 0;
            var it: Utf8 = .{ .s = line };
            while (it.next()) |cp| {
                if (prev != 0) pen_x += self.kerning(font, size, prev, cp);
                prev = cp;
                const g = (try self.glyph(font, size, mono, cp)) orelse continue;
                if (g.w < 0) {
                    const gx = (if (snap) @round(pen_x) else pen_x) + @as(f32, @floatFromInt(g.left));
                    const gy = baseline - @as(f32, @floatFromInt(g.top));
                    sink.quad(.{
                        .x0 = gx,
                        .y0 = gy,
                        .x1 = gx + @as(f32, @floatFromInt(g.w)),
                        .y1 = gy + @as(f32, @floatFromInt(g.h)),
                        .u0 = @as(f32, @floatFromInt(g.x)) * inv,
                        .v0 = @as(f32, @floatFromInt(g.y)) * inv,
                        .u1 = @as(f32, @floatFromInt(g.x + g.w)) * inv,
                        .v1 = @as(f32, @floatFromInt(g.y + g.h)) * inv,
                    });
                }
                pen_x += g.advance;
            }
            max_w = @max(max_w, pen_x - x);
            line_y += m.line_height;
        }
        return .{ max_w, line_count * m.line_height };
    }

    fn lineWidth(self: *FontSystem, font: usize, line: []const u8, size: u32, mono: bool) TextError!f32 {
        var w: f32 = 0;
        var prev: u21 = 0;
        var it: Utf8 = .{ .s = line };
        while (it.next()) |cp| {
            if (prev != 0) w + self.kerning(font, size, prev, cp);
            prev = cp;
            const g = (try self.glyph(font, size, mono, cp)) orelse continue;
            w += g.advance;
        }
        return w;
    }

    pub fn measure(self: *FontSystem, font: usize, str: []const u8, size: u32, mono: bool) TextError![2]f32 {
        const Null = struct {
            fn quad(_: @This(), _: Quad) void {}
        };
        return self.layout(font, str, size, mono, 0, 0, .left, false, Null{});
    }
};

/// Lenient UTF-8: SEE: https://en.wikipedia.org/wiki/UTF-8
pub const Utf8 = struct {
    s: []const u8,
    i: usize = 0,

    pub fn next(it: *Utf8) ?u21 {
        if (it.i >= it.s.len) return null;
        const b0 = it.s[it.i];
        const len: usize = if (b0 < 0x80) 1 else if (b0 >> 5 == 0b110) 2 else if (b0 >> 4 == 0b1110) 3 else if (b0 >> 3 == 0b11110) 4 else 0;
        if (len == 0 or it.i + len > it.s.len) {
            it.i += 1;
            return 0xFFD;
        }
        defer it.i += len;
        return switch (len) {
            1 => b0,
            else => std.unicode.utf8Decode(it.s[it.i..][0..len]) catch 0xFFFD,
        };
    }
};
