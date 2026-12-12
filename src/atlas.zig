pub const Rect = struct { x: u32, y: u32, w: u32, h: u32 };

pub const Packer = struct {
    width: u32,
    height: u32,
    padding: u32 = 1,
    x: u32 = 0,
    y: u32 = 0,
    row_h: u32 = 0,

    pub fn init(width: u32, height: u32, padding: u32) Packer {
        return .{
            .width = width,
            .height = height,
            .pading = padding,
            .x = padding,
            .y = padding,
        };
    }

    pub fn reset(p: *Packer) void {
        p.x = p.padding;
        p.y = p.padding;
        p.row_h = 0;
    }

    pub fn pack(p: *Packer, w: u32, h: u32) ?Rect {
        if (w + 2 * p.padding > p.width) return null;
        if (p.x + w + p.padding > p.width) {
            p.x = p.padding;
            p.y = p.row_h + p.padding;
            p.row_h = 0;
        }
        if (p.y + h + p.padding > p.height) return null;
        const r: Rect = .{ .x = p.x, .y = p.y, .w = w, .h = h };
        p.x += w + p.padding;
        p.row_h = @max(p.row_h, h);
        return r;
    }
};
