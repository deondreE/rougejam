const std = @import("std");
const w = @import("win32.zig");

const Window = @This();

hwnd: w.HWND,
hinstance: w.HINSTANCE,

/// Client-area size in physical pixels.
width: u32,
height: u32,
dpi: u32 = 96,
minimized: bool = false,
focused: bool = true,
should_close: bool = false,

mouse_x: i32 = 0,
mouse_y: i32 = 0,
keys: [256]bool = @splat(false),
mouse_buttons: [5]bool = @splat(false),

min_size: ?Size = null,

queue: Queue = .{},
high_surrogate: u16 = 0,

pub const Size = struct { width: u32, height: u32 };

pub const Options = struct {
    title: []const u8 = "Window",
    /// Desired client-area size (scaled by monitor DPI when `dpi_aware`).
    width: u32 = 1280,
    height: u32 = 720,
    resizable: bool = true,
    /// Opt the process into per-monitor-v2 DPI awareness (call before any window exists).
    dpi_aware: bool = true,
    min_size: ?Size = null,
};

pub const MouseButton = enum { left, right, middle, x1, x2 };

pub const Event = union(enum) {
    close,
    resize: Size,
    minimized,
    restored,
    focus: bool,
    key_down: KeyEvent,
    key_up: KeyEvent,
    /// Unicode text input (already combined from surrogate pairs).
    char: u21,
    mouse_move: struct { x: i32, y: i32 },
    mouse_down: MouseEvent,
    mouse_up: MouseEvent,
    /// Wheel delta in "notches" (1.0 = one standard click). Positive = away from user / right.
    scroll: struct { dx: f32, dy: f32 },
    dpi_changed: u32,

    pub const KeyEvent = struct { key: Key, repeat: bool, scancode: u16 };
    pub const MouseEvent = struct { button: MouseButton, x: i32, y: i32 };
};

/// Win32 virtual-key codes. Non-exhaustive: any VK value can be represented.
pub const Key = enum(u8) {
    backspace = 0x08,
    tab = 0x09,
    enter = 0x0D,
    shift = 0x10,
    control = 0x11,
    alt = 0x12,
    pause = 0x13,
    caps_lock = 0x14,
    escape = 0x1B,
    space = 0x20,
    page_up = 0x21,
    page_down = 0x22,
    end = 0x23,
    home = 0x24,
    left = 0x25,
    up = 0x26,
    right = 0x27,
    down = 0x28,
    print_screen = 0x2C,
    insert = 0x2D,
    delete = 0x2E,
    @"0" = 0x30,
    @"1",
    @"2",
    @"3",
    @"4",
    @"5",
    @"6",
    @"7",
    @"8",
    @"9",
    a = 0x41,
    b,
    c,
    d,
    e,
    f,
    g,
    h,
    i,
    j,
    k,
    l,
    m,
    n,
    o,
    p,
    q,
    r,
    s,
    t,
    u,
    v,
    w,
    x,
    y,
    z,
    left_super = 0x5B,
    right_super = 0x5C,
    numpad_0 = 0x60,
    numpad_1,
    numpad_2,
    numpad_3,
    numpad_4,
    numpad_5,
    numpad_6,
    numpad_7,
    numpad_8,
    numpad_9,
    numpad_multiply = 0x6A,
    numpad_add = 0x6B,
    numpad_subtract = 0x6D,
    numpad_decimal = 0x6E,
    numpad_divide = 0x6F,
    f1 = 0x70,
    f2,
    f3,
    f4,
    f5,
    f6,
    f7,
    f8,
    f9,
    f10,
    f11,
    f12,
    left_shift = 0xA0,
    right_shift = 0xA1,
    left_control = 0xA2,
    right_control = 0xA3,
    left_alt = 0xA4,
    right_alt = 0xA5,
    _,
};

const Queue = struct {
    const cap = 256;
    buf: [cap]Event = undefined,
    head: usize = 0,
    len: usize = 0,

    fn push(q: *Queue, ev: Event) void {
        if (q.len == cap) return; // drop on overflow; poll more often
        q.buf[(q.head + q.len) % cap] = ev;
        q.len += 1;
    }
    fn pop(q: *Queue) ?Event {
        if (q.len == 0) return null;
        const ev = q.buf[q.head];
        q.head = (q.head + 1) % cap;
        q.len -= 1;
        return ev;
    }
};

const class_name = std.unicode.utf8ToUtf16LeStringLiteral("ZigWin32Window");
var class_refcount: u32 = 0;

pub const Error = error{ RegisterClassFailed, CreateWindowFailed, TitleTooLong };

pub fn init(self: *Window, opts: Options) Error!void {
    const hinstance: w.HINSTANCE = w.GetModuleHandleW(null) orelse unreachable;

    if (opts.dpi_aware) _ = w.SetProcessDpiAwarenessContext(w.DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);

    if (class_refcount == 0) {
        const wc: w.WNDCLASSEXW = .{
            .style = w.CS_HREDRAW | w.CS_VREDRAW | w.CS_OWNDC,
            .lpfnWndProc = wndProc,
            .hInstance = hinstance,
            .hCursor = w.LoadCursorW(null, w.IDC_ARROW),
            .hIcon = w.LoadIconW(null, w.IDI_APPLICATION),
            .lpszClassName = class_name,
        };
        if (w.RegisterClassExW(&wc) == 0) return error.RegisterClassFailed;
    }
    class_refcount += 1;
    errdefer {
        class_refcount -= 1;
        if (class_refcount == 0) _ = w.UnregisterClassW(class_name, hinstance);
    }

    self.* = .{
        .hwnd = undefined,
        .hinstance = hinstance,
        .width = opts.width,
        .height = opts.height,
        .min_size = opts.min_size,
    };

    var title_buf: [512]u16 = undefined;
    const title = try toWide(&title_buf, opts.title);

    const style: w.DWORD = if (opts.resizable)
        w.WS_OVERLAPPEDWINDOW
    else
        w.WS_OVERLAPPEDWINDOW & ~(w.WS_THICKFRAME | w.WS_MAXIMIZEBOX);
    const ex_style = w.WS_EX_APPWINDOW;

    // Create hidden at the default position, then size it for the monitor's DPI.
    const hwnd = w.CreateWindowExW(
        ex_style,
        class_name,
        title,
        style,
        w.CW_USEDEFAULT,
        w.CW_USEDEFAULT,
        @intCast(opts.width),
        @intCast(opts.height),
        null,
        null,
        hinstance,
        self, // picked up in WM_NCCREATE
    ) orelse return error.CreateWindowFailed;
    self.hwnd = hwnd;

    self.dpi = if (opts.dpi_aware) w.GetDpiForWindow(hwnd) else 96;
    if (self.dpi == 0) self.dpi = 96;
    const cw: i32 = @intCast(opts.width * self.dpi / 96);
    const ch: i32 = @intCast(opts.height * self.dpi / 96);
    var rect: w.RECT = .{ .left = 0, .top = 0, .right = cw, .bottom = ch };
    _ = w.AdjustWindowRectExForDpi(&rect, style, w.FALSE, ex_style, self.dpi);
    _ = w.SetWindowPos(hwnd, null, 0, 0, rect.right - rect.left, rect.bottom - rect.top, 0x0002 | w.SWP_NOZORDER | w.SWP_NOACTIVATE); // SWP_NOMOVE

    _ = w.ShowWindow(hwnd, w.SW_SHOW);
    self.updateClientSize();
    // Drop the resize events generated during setup; the caller reads width/height.
    self.queue = .{};
}

pub fn deinit(self: *Window) void {
    w.setWindowUserData(self.hwnd, 0);
    _ = w.DestroyWindow(self.hwnd);
    class_refcount -= 1;
    if (class_refcount == 0) _ = w.UnregisterClassW(class_name, self.hinstance);
}

pub fn isOpen(self: *const Window) bool {
    return !self.should_close;
}

/// Request the main loop to exit (same as the user clicking X).
pub fn close(self: *Window) void {
    self.should_close = true;
}

/// Pump the Win32 message queue (non-blocking) and return the next event, if any.
pub fn poll(self: *Window) ?Event {
    if (self.queue.len == 0) pumpMessages();
    return self.queue.pop();
}

/// Process all pending Win32 messages for this thread without blocking.
pub fn pumpMessages() void {
    var msg: w.MSG = undefined;
    while (w.PeekMessageW(&msg, null, 0, 0, w.PM_REMOVE) != 0) {
        _ = w.TranslateMessage(&msg);
        _ = w.DispatchMessageW(&msg);
    }
}

pub fn setTitle(self: *Window, title: []const u8) Error!void {
    var buf: [512]u16 = undefined;
    _ = w.SetWindowTextW(self.hwnd, try toWide(&buf, title));
}

pub fn isKeyDown(self: *const Window, key: Key) bool {
    return self.keys[@backingInt(key)];
}

pub fn isMouseDown(self: *const Window, button: MouseButton) bool {
    return self.mouse_buttons[@backingInt(button)];
}

/// Content scale relative to 96 DPI (1.0, 1.25, 1.5, 2.0...).
pub fn scale(self: *const Window) f32 {
    return @as(f32, @floatFromInt(self.dpi)) / 96.0;
}

pub fn aspect(self: *const Window) f32 {
    if (self.height == 0) return 1;
    return @as(f32, @floatFromInt(self.width)) / @as(f32, @floatFromInt(self.height));
}

// ---------------------------------------------------------------------------

fn toWide(buf: []u16, s: []const u8) Error![*:0]const u16 {
    if (s.len >= buf.len) return error.TitleTooLong;
    const n = std.unicode.utf8ToUtf16Le(buf[0 .. buf.len - 1], s) catch return error.TitleTooLong;
    buf[n] = 0;
    return buf[0..n :0].ptr;
}

fn updateClientSize(self: *Window) void {
    var r: w.RECT = undefined;
    if (w.GetClientRect(self.hwnd, &r) != 0) {
        self.width = @intCast(@max(0, r.right - r.left));
        self.height = @intCast(@max(0, r.bottom - r.top));
    }
}

fn anyMouseDown(self: *const Window) bool {
    for (self.mouse_buttons) |b| if (b) return true;
    return false;
}

fn mouseButton(self: *Window, button: MouseButton, down: bool, lp: w.LPARAM) void {
    const x = w.getXLParam(lp);
    const y = w.getYLParam(lp);
    if (down) {
        // Capture so we still get the button-up if it is released outside the window.
        if (!self.anyMouseDown()) _ = w.SetCapture(self.hwnd);
        self.mouse_buttons[@backingInt(button)] = true;
        self.queue.push(.{ .mouse_down = .{ .button = button, .x = x, .y = y } });
    } else {
        self.mouse_buttons[@backingInt(button)] = false;
        if (!self.anyMouseDown()) _ = w.ReleaseCapture();
        self.queue.push(.{ .mouse_up = .{ .button = button, .x = x, .y = y } });
    }
}

fn wndProc(hwnd: w.HWND, msg: w.UINT, wp: w.WPARAM, lp: w.LPARAM) callconv(.winapi) w.LRESULT {
    if (msg == w.WM_NCCREATE) {
        const cs: *const w.CREATESTRUCTW = @ptrFromInt(@as(usize, @bitCast(lp)));
        w.setWindowUserData(hwnd, @bitCast(@intFromPtr(cs.lpCreateParams)));
        const self: *Window = @ptrCast(@alignCast(cs.lpCreateParams.?));
        self.hwnd = hwnd;
        return w.DefWindowProcW(hwnd, msg, wp, lp);
    }

    const ud = w.getWindowUserData(hwnd);
    if (ud == 0) return w.DefWindowProcW(hwnd, msg, wp, lp);
    const self: *Window = @ptrFromInt(@as(usize, @bitCast(ud)));

    switch (msg) {
        w.WM_CLOSE => {
            self.should_close = true;
            self.queue.push(.close);
            return 0; // don't destroy; deinit() does that
        },
        w.WM_SIZE => {
            if (wp == w.SIZE_MINIMIZED) {
                if (!self.minimized) {
                    self.minimized = true;
                    self.queue.push(.minimized);
                }
                return 0;
            }
            if (self.minimized) {
                self.minimized = false;
                self.queue.push(.restored);
            }
            const nw: u32 = w.loword(lp);
            const nh: u32 = w.hiword(lp);
            if (nw != self.width or nh != self.height) {
                self.width = nw;
                self.height = nh;
                self.queue.push(.{ .resize = .{ .width = nw, .height = nh } });
            }
            return 0;
        },
        w.WM_GETMINMAXINFO => {
            if (self.min_size) |ms| {
                const info: *w.MINMAXINFO = @ptrFromInt(@as(usize, @bitCast(lp)));
                var r: w.RECT = .{ .left = 0, .top = 0, .right = @intCast(ms.width * self.dpi / 96), .bottom = @intCast(ms.height * self.dpi / 96) };
                _ = w.AdjustWindowRectExForDpi(&r, w.WS_OVERLAPPEDWINDOW, w.FALSE, w.WS_EX_APPWINDOW, self.dpi);
                info.ptMinTrackSize = .{ .x = r.right - r.left, .y = r.bottom - r.top };
            }
            return 0;
        },
        w.WM_DPICHANGED => {
            self.dpi = w.hiword(wp);
            const suggested: *const w.RECT = @ptrFromInt(@as(usize, @bitCast(lp)));
            _ = w.SetWindowPos(hwnd, null, suggested.left, suggested.top, suggested.right - suggested.left, suggested.bottom - suggested.top, w.SWP_NOZORDER | w.SWP_NOACTIVATE);
            self.queue.push(.{ .dpi_changed = self.dpi });
            return 0;
        },
        w.WM_SETFOCUS => {
            self.focused = true;
            self.queue.push(.{ .focus = true });
            return 0;
        },
        w.WM_KILLFOCUS => {
            self.focused = false;
            // Avoid stuck keys: release everything we think is held.
            for (&self.keys, 0..) |*held, vk| if (held.*) {
                held.* = false;
                self.queue.push(.{ .key_up = .{ .key = @fromBackingInt(@intCast(vk)), .repeat = false, .scancode = 0 } });
            };
            self.queue.push(.{ .focus = false });
            return 0;
        },
        w.WM_ERASEBKGND => return 1, // we redraw everything; avoids flicker
        w.WM_KEYDOWN, w.WM_SYSKEYDOWN, w.WM_KEYUP, w.WM_SYSKEYUP => {
            const vk: u8 = @truncate(wp);
            const flags: usize = @bitCast(lp);
            const down = msg == w.WM_KEYDOWN or msg == w.WM_SYSKEYDOWN;
            const repeat = down and (flags & (1 << 30)) != 0;
            const scancode: u16 = @truncate((flags >> 16) & 0x1FF); // incl. extended bit
            const ke: Event.KeyEvent = .{ .key = @fromBackingInt(@intCast(vk)), .repeat = repeat, .scancode = scancode };
            if (down) {
                self.keys[vk] = true;
                self.queue.push(.{ .key_down = ke });
            } else {
                self.keys[vk] = false;
                self.queue.push(.{ .key_up = ke });
            }
            // Let DefWindowProc handle Alt+F4, Alt+Space, etc.
            if (msg == w.WM_SYSKEYDOWN or msg == w.WM_SYSKEYUP) return w.DefWindowProcW(hwnd, msg, wp, lp);
            return 0;
        },
        w.WM_CHAR => {
            const unit: u16 = @truncate(wp);
            if (unit >= 0xD800 and unit <= 0xDBFF) {
                self.high_surrogate = unit;
            } else if (unit >= 0xDC00 and unit <= 0xDFFF) {
                if (self.high_surrogate != 0) {
                    const cp: u21 = 0x10000 + ((@as(u21, self.high_surrogate) - 0xD800) << 10) + (unit - 0xDC00);
                    self.queue.push(.{ .char = cp });
                }
                self.high_surrogate = 0;
            } else {
                self.high_surrogate = 0;
                self.queue.push(.{ .char = unit });
            }
            return 0;
        },
        w.WM_MOUSEMOVE => {
            self.mouse_x = w.getXLParam(lp);
            self.mouse_y = w.getYLParam(lp);
            self.queue.push(.{ .mouse_move = .{ .x = self.mouse_x, .y = self.mouse_y } });
            return 0;
        },
        w.WM_LBUTTONDOWN => self.mouseButton(.left, true, lp),
        w.WM_LBUTTONUP => self.mouseButton(.left, false, lp),
        w.WM_RBUTTONDOWN => self.mouseButton(.right, true, lp),
        w.WM_RBUTTONUP => self.mouseButton(.right, false, lp),
        w.WM_MBUTTONDOWN => self.mouseButton(.middle, true, lp),
        w.WM_MBUTTONUP => self.mouseButton(.middle, false, lp),
        w.WM_XBUTTONDOWN, w.WM_XBUTTONUP => {
            const b: MouseButton = if (w.hiword(wp) == w.XBUTTON1) .x1 else .x2;
            self.mouseButton(b, msg == w.WM_XBUTTONDOWN, lp);
            return 1; // required for XBUTTON messages
        },
        w.WM_MOUSEWHEEL, w.WM_MOUSEHWHEEL => {
            const delta: f32 = @as(f32, @floatFromInt(@as(i16, @bitCast(w.hiword(wp))))) / 120.0;
            if (msg == w.WM_MOUSEWHEEL)
                self.queue.push(.{ .scroll = .{ .dx = 0, .dy = delta } })
            else
                self.queue.push(.{ .scroll = .{ .dx = delta, .dy = 0 } });
            return 0;
        },
        else => return w.DefWindowProcW(hwnd, msg, wp, lp),
    }
    return 0;
}
