const w = @import("win32.zig");

const Timer = @This();

freq: i64,
start: i64,
last: i64,

pub fn init() Timer {
    var f: i64 = undefined;
    var now: i64 = undefined;
    _ = w.QueryPerformanceFrequency(&f);
    _ = w.QueryPerformanceCounter(&now);
    return .{ .freq = f, .start = now, .last = now };
}

/// Seconds since the previous `lap()` or (since init)
pub fn lap(self: *Timer) f32 {
    var now: i64 = undefined;
    _ = w.QueryPerformanceCounter(&now);
    const dt = now - self.last;
    self.last = now;
    return @floatCast(@as(f64, @floatFromInt(dt)) / @as(f64, @floatFromInt(self.freq)));
}

pub fn elapsed(self: *const Timer) f64 {
    var now: i64 = undefined;
    _ = w.QueryPerformanceCounter(&now);
    return @floatCast(@as(f64, @floatFromInt(now - self.start)) / @as(f64, @floatFromInt(self.freq)));
}
