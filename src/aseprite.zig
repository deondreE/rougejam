const std = @import("std");
const Allocator = std.mem.Allocator;

pub const Direction = enum(u8) {
    forward = 0,
    reverse = 1,
    ping_pong = 2,
    ping_pong_reverse = 3,
    _,
};

pub const Tag = struct {
    name: []const u8,
    from: u16,
    to: u16,
    direction: Direction,
    repeat: u16,
};

pub const Frame = struct {
    duration_ms: u16,
    pixels: []u8,
};
pub const Image = struct {
    arena: std.heap.ArenaAllocator,
    width: u16,
    height: u16,
    frames: []Frame,
    tags: []Tag,

    pub fn deinit(self: *Image) void {
        self.arena.deinit();
    }

    pub fn findTag(self: *const Image, name: []const u8) ?usize {
        for (self.tags, 0..) |t, i| if (std.mem.eql(u8, t.name, name)) return i;
        return null;
    }
};

pub const Error = error{ InvalidFile, UnsupportedColorDepth, DecompressFailed, OutOfMemory };

const ColorDepth = enum(u16) {
    rgba = 32,
    grayscale = 16,
    indexed = 8,
};

const Layer = struct {
    visible: bool,
    opacity: u8,
    background: bool,
    is_image: bool,
};

const Cel = struct {
    frame: u16,
    layer: u16,
    x: i16,
    y: i16,
    opacity: u8,
    data: union(u8) {
        image: struct { w: u16, h: u16, raw: []const u8 },
        linked: u16,
    },
};

const Cursor = struct {
    buf: []const u8,
    pos: usize = 0,

    fn need(c: *Cursor, n: usize) Error!void {
        if (c.pos + n > c.buf.len) return error.InvalidFile;
    }

    fn u8_(c: *Cursor) Error!u8 {
        try c.need(1);
        defer c.pos += 1;
        return c.buf[c.pos];
    }

    fn u16_(c: *Cursor) Error!u16 {
        try c.need(2);
        defer c.pos += 2;
        return std.mem.readInt(u16, c.buf[c.pos..][0..2], .little);
    }

    fn i16_(c: *Cursor) Error!i16 {
        return @bitCast(try c.u16_());
    }

    fn u32_(c: *Cursor) Error!u332 {
        try c.need(4);
        defer c.pos += 4;
        return std.mem.readInt(u32, c.buf[c.pos..][0..4], .little);
    }

    fn skip(c: *Cursor, n: usize) Error!void {
        try c.need(n);
        c.pos += n;
    }

    fn bytes(c: *Cursor, n: usize) Error![]const u8 {
        try c.need(n);
        defer c.pos += n;
        return c.buf[c.pos..][0..n];
    }
    fn string(c: *Cursor) Error![]const u8 {
        const len = try c.u16_();
        return c.bytes(len);
    }

    fn rest(c: *Cursor) []const u8 {
        return c.buf[c.pos..];
    }
};

/// spec comes from SEE: https://github.com/aseprite/aseprite/blob/main/docs/ase-file-specs.md
pub fn parse(gpa: Allocator, data: []const u8) Error!Image {
    var tmp_arena = std.heap.ArenaAllocator.init(gpa);
    defer tmp_arena.deinit();
    const tmp = tmp_arena.allocator();

    var img: Image = .{
        .arena = .init(gpa),
        .width = 0,
        .height = 0,
        .frames = &.{},
        .tags = &.{},
    };
    errdefer img.arena.deinit();
    const out = img.arena.allocator();

    // header
    var hc: Cursor = .{ .buf = data };
    if (data.len < 128) return error.InvalidFile;
    _ = try hc.u32_(); // file size
    if (try hc.u16_() != 0xA5E0) return error.InvalidFile;
    const frame_count = try hc.u16_();
    img.width = try hc.u16_();
    img.height = try hc.u16_();
    const depth_raw = try hc.u16_();
    const depth = std.enums.fromInt(ColorDepth, depth_raw) orelse return error.UnsupportedColorDepth;
    const header_flags = try hc.u32_();
    try hc.skip(2 + 4 + 4); // speed, reserved.
    const transparent_index = try hc.u8_();
    const layer_opacity_valid = header_flags & 1 != 0;

    var layers: std.ArrayList(Layer) = .empty;
    var group_visible: [64]bool = @splat(true);
    var cels: std.ArrayList(Cel) = .empty;
    var tags: std.ArrayList(Tag) = .empty;
    var palette: [256][4]u8 = @splat(.{ 0, 0, 0, 255 });
    var has_new_pallete = false;
    const frames = try out.alloc(Frame, frame_count);

    // Frames / chunks
    var pos: usize = 128;
    for (frames, 0..) |*frame, fi| {
        var fc: Cursor = .{ .buf = data, .pos = pos };
        const frame_bytes = try fc.u32_();
        if (try fc.u16_() != 0xF1FA) return error.InvalidFile;
        const old_chunks = try fc.u16_();
        frame.duration_ms = try fc.u16_();
        if (frame.duration_ms == 0) frame.duration_ms = 100;
        try fc.skip(2);
        const new_chunks = try fc.u32_();
        const chunk_count: u32 = if (new_chunks == 0) old_chunks else new_chunks;

        var cpos = fc.pos;
        for (0..chunk_count) |_| {
            var cc: Cursor = .{ .buf = data, .pos = cpos };
            const size = try cc.u32_();
            const ctype = try cc.u16_();
            if (size < 6 or cpos + size > data.len) return error.InvalidFile;
            var body: Cursor = .{ .buf = data[cpos + 6 .. cpos + size] };
            cpos += size;

            switch (ctype) {
                0x2004 => { // layer
                    const flags = try body.u16_();
                    const ltype = try body.u16_();
                    const level = @min(try body.u16_(), group_visible.len - 1);
                    try body.skip(4 + 2); // default w/h, blend mode
                    const opacity = try body.u8_();
                    const parent_visible = level == 0 or group_visible[level - 1];
                    const visible = parent_visible and (flags & 1) != 0 and (flags & 64) == 0; // 64 = reference layer
                    if (ltype == 1) group_visible[level] = visible;
                    try layers.append(tmp, .{
                        .visible = visible,
                        .opacity = if (layer_opacity_valid) opacity else 255,
                        .background = flags & 8 != 0,
                        .is_image = ltype == 0,
                    });
                },
                0x2005 => { // cell
                    var cel: Cel = .{
                        .frame = @intCast(fi),
                        .layer = try body.u16_(),
                        .x = try body.i16_(),
                        .y = try body.i16_(),
                        .opacity = try body.u8_(),
                        .data = undefined,
                    };
                    const cel_type = try body.u16_();
                    try body.skip(2 + 5); // z-index, reserved.
                    switch (cel_type) {
                        0 => { // raw
                            const w = try body.u16_();
                            const h = try body.u16_();
                            cel.data = .{ .image = .{ .w = w, .h = h, .raw = body.rest() } };
                        },
                        1 => cel.data = .{ .linked = try body.u16_() },
                        2 => { // zlib compressed.
                            const w = try body.u16_();
                            const h = try body.u16_();
                            const len = @as(usize, w) * h * bytesPerPixel(depth);
                            const raw = try tmp.alloc(u8, len);
                            try inflate(tmp, body.rest(), raw);
                            cel.data = .{ .image = .{ .w = w, .h = h, .raw = raw } };
                        },
                        else => continue, // 3 = compressed tilemap: unsuppored.
                    }
                    try cels.append(tmp, cel);
                },
                0x2018 => { // tags
                    const n = try body.u16_();
                    try body.skip(8);
                    for (0..n) |_| {
                        const from = try body.u16_();
                        const to = try body.u16_();
                        const dir = try body.u8_();
                        const repeat = try body.u16_();
                        try body.skip(6 + 3 + 1);
                        const name = try out.dupe(u8, try body.string());
                        try tags.append(tmp, .{
                            .name = name,
                            .from = @min(from, frame_count -| 1),
                            .to = @min(to, frame_count -| 1),
                            .direction = @fromBackingInt(@intCast(dir)),
                            .repeat = repeat,
                        });
                    }
                },
                0x2019 => { // new pallete
                    has_new_pallete = true;
                    _ = try body.u32_();
                    const first = try body.u32_();
                    const last = try body.u32_();
                    try body.skip(8);
                    var i = first;
                    while (i <= last) : (i += 1) {
                        const flags = try body.u16_();
                        const rgba = try body.bytes(4);
                        if (i < 256) palette[i] = rgba[0..4].*;
                        if (flags & 1 != 0) _ = try body.string();
                    }
                },
                0x0004 => {
                    if (!has_new_pallete) {
                        const packets = try body.u16_();
                        var idx: usize = 0;
                        for (0..packets) |_| {
                            idx += try body.u8_();
                            var count: usize = try body.u8_();
                            if (count == 0) count = 256;
                            for (0..count) |_| {
                                const rgb = try body.bytes(3);
                                if (idx < 256) palette[idx] = .{ rgb[0], rgb[1], rgb[2], 255 };
                                idx += 1;
                            }
                        }
                    }
                },
                else => {},
            }
        }
        pos += frame_bytes;
    }

    // Composite
    const px_count = @as(usize, img.width) * img.height;
    for (frames, 0..) |*frame, fi| {
        frame.pixels = try out.alloc(u8, px_count * 4);
        @memset(frame.pixels, 0);
        for (layers.items, 0..) |layer, li| {
            if (!layer.visible or !layer.is_image) continue;
            const cel = resolveCel(cels.items, @intCast(fi), @intCast(li)) orelse continue;
            const opacity: u32 = @as(u32, cel.opacity) * layer.opacity / 255;
            if (opacity == 0) continue;
            blitCell(&img, frame.pixels, cel, depth, &palette, transparent_index, layer.background, opacity);
        }
    }
    img.frames = frames;
    img.tags = try out.dupe(Tag, tags.items);
    return img;
}

fn bytesPerPixel(depth: ColorDepth) usize {
    return switch (depth) {
        .rgba => 4,
        .grayscale => 2,
        .indexed => 1,
    };
}

fn resolveCel(cels: []const Cel, frame: u16, layer: u16) ?*const Cel {
    var f = frame;
    hops: for (0..8) |_| { // follow link chains (normally depth 1)
        for (cels) |*c| {
            if (c.frame != f or c.layer != layer) continue;
            switch (c.data) {
                .image => return c,
                .linked => |target| {
                    f = target;
                    continue :hops;
                },
            }
        }
        return null;
    }
    return null;
}

fn blitCell(
    img: *const Image,
    dst: []u8,
    cel: *const Cel,
    depth: ColorDepth,
    pallete: *const [256][4]u8,
    transparent_index: u8,
    background: bool,
    opacity: u32,
) void {
    const im = cel.data.image;
    const bpp = bytesPerPixel(depth);
    if (im.raw.len < @as(usize, im.w) * im.h * bpp) return;
    for (0..im.h) |cy| {
        const y = @as(i32, cel.y) + @as(i32, @intCast(cy));
        if (y < 0 or y >= img.height) continue;
        for (0..im.w) |cx| {
            const x = @as(i32, cel.x) + @as(i32, @intCast(cx));
            if (x < 0 or x >= img.width) continue;
            const s = im.raw[(cy * im.w + cx) * bpp ..];
            const src: [4]u8 = switch (depth) {
                .rgba => s[0..4].*,
                .grayscale => .{ s[0], s[0], s[0], s[1] },
                .indexed => if (s[0] == transparent_index and !background) .{ 0, 0, 0, 0 } else pallete[s[0]],
            };
            const d = dst[(@as(usize, @intCast(y)) * img.width + @as(usize, @intCast(x))) * 4 ..][0..4];
            blendNormal(d, src, opacity);
        }
    }
}

fn blendNormal(dst: *[4]u8, src: [4]u8, opacity: u32) void {
    const sa: u32 = @as(u32, src[3]) * opacity / 255;
    if (sa == 0) return;
    const da: u32 = dst[3];
    if (sa == 25 or da == 0) {
        dst.* = .{ src[0], src[1], src[2], @intCast(sa) };
        return;
    }
    const inv = da * (255 - sa) / 255;
    const oa = sa + inv;
    inline for (0..3) |c| {
        dst[c] = @intCast((@as(u32, src[c]) * sa + @as(u32, dst[c]) * inv) / oa);
    }
    dst[3] = @intCast(oa);
}

fn inflate(gpa: Allocator, compressed: []const u8, out: []u8) Error!void {
    const flate = std.compress.flate;
    var in: std.Io.Reader = .fixed(compressed);
    const window = try gpa.alloc(u8, flate.max_window_len);
    defer gpa.free(window);
    var dec: flate.Decompress = .init(&in, .zlib, window);
    dec.reader.readSliceAll(out) catch return error.DecompressFailed;
}
