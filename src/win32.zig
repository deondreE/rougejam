//! Minimal raw Win32 bindings (user32 / kernel32) needed for windowing.
//! Hand-written so the library has zero dependencies.

const std = @import("std");
const builtin = @import("builtin");

pub const WINAPI: std.builtin.CallingConvention = .winapi;

pub const BOOL = i32;
pub const UINT = u32;
pub const INT = i32;
pub const DWORD = u32;
pub const WORD = u16;
pub const ATOM = u16;
pub const LONG = i32;
pub const WPARAM = usize;
pub const LPARAM = isize;
pub const LRESULT = isize;
pub const HRESULT = i32;

pub const HWND = *opaque {};
pub const HINSTANCE = *opaque {};
pub const HMODULE = HINSTANCE;
pub const HICON = *opaque {};
pub const HCURSOR = *opaque {};
pub const HBRUSH = *opaque {};
pub const HMENU = *opaque {};
pub const DPI_AWARENESS_CONTEXT = *opaque {};

pub const TRUE: BOOL = 1;
pub const FALSE: BOOL = 0;

pub const POINT = extern struct { x: LONG, y: LONG };
pub const RECT = extern struct { left: LONG, top: LONG, right: LONG, bottom: LONG };

pub const WNDPROC = *const fn (HWND, UINT, WPARAM, LPARAM) callconv(WINAPI) LRESULT;

pub const WNDCLASSEXW = extern struct {
    cbSize: UINT = @sizeOf(WNDCLASSEXW),
    style: UINT = 0,
    lpfnWndProc: WNDPROC,
    cbClsExtra: INT = 0,
    cbWndExtra: INT = 0,
    hInstance: ?HINSTANCE = null,
    hIcon: ?HICON = null,
    hCursor: ?HCURSOR = null,
    hbrBackground: ?HBRUSH = null,
    lpszMenuName: ?[*:0]const u16 = null,
    lpszClassName: [*:0]const u16,
    hIconSm: ?HICON = null,
};

pub const MSG = extern struct {
    hwnd: ?HWND,
    message: UINT,
    wParam: WPARAM,
    lParam: LPARAM,
    time: DWORD,
    pt: POINT,
};

pub const CREATESTRUCTW = extern struct {
    lpCreateParams: ?*anyopaque,
    // remaining fields unused
};

pub const MINMAXINFO = extern struct {
    ptReserved: POINT,
    ptMaxSize: POINT,
    ptMaxPosition: POINT,
    ptMinTrackSize: POINT,
    ptMaxTrackSize: POINT,
};

// Window messages
pub const WM_DESTROY = 0x0002;
pub const WM_SIZE = 0x0005;
pub const WM_SETFOCUS = 0x0007;
pub const WM_KILLFOCUS = 0x0008;
pub const WM_CLOSE = 0x0010;
pub const WM_QUIT = 0x0012;
pub const WM_ERASEBKGND = 0x0014;
pub const WM_GETMINMAXINFO = 0x0024;
pub const WM_NCCREATE = 0x0081;
pub const WM_KEYDOWN = 0x0100;
pub const WM_KEYUP = 0x0101;
pub const WM_CHAR = 0x0102;
pub const WM_SYSKEYDOWN = 0x0104;
pub const WM_SYSKEYUP = 0x0105;
pub const WM_MOUSEMOVE = 0x0200;
pub const WM_LBUTTONDOWN = 0x0201;
pub const WM_LBUTTONUP = 0x0202;
pub const WM_RBUTTONDOWN = 0x0204;
pub const WM_RBUTTONUP = 0x0205;
pub const WM_MBUTTONDOWN = 0x0207;
pub const WM_MBUTTONUP = 0x0208;
pub const WM_MOUSEWHEEL = 0x020A;
pub const WM_XBUTTONDOWN = 0x020B;
pub const WM_XBUTTONUP = 0x020C;
pub const WM_MOUSEHWHEEL = 0x020E;
pub const WM_DPICHANGED = 0x02E0;

pub const SIZE_MINIMIZED = 1;
pub const XBUTTON1 = 0x0001;

// Styles
pub const WS_OVERLAPPED: DWORD = 0x00000000;
pub const WS_CAPTION: DWORD = 0x00C00000;
pub const WS_SYSMENU: DWORD = 0x00080000;
pub const WS_THICKFRAME: DWORD = 0x00040000;
pub const WS_MINIMIZEBOX: DWORD = 0x00020000;
pub const WS_MAXIMIZEBOX: DWORD = 0x00010000;
pub const WS_OVERLAPPEDWINDOW: DWORD = WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_THICKFRAME | WS_MINIMIZEBOX | WS_MAXIMIZEBOX;
pub const WS_EX_APPWINDOW: DWORD = 0x00040000;

pub const CS_VREDRAW: UINT = 0x0001;
pub const CS_HREDRAW: UINT = 0x0002;
pub const CS_OWNDC: UINT = 0x0020;

pub const CW_USEDEFAULT: INT = @bitCast(@as(u32, 0x80000000));
pub const SW_SHOW: INT = 5;
pub const PM_REMOVE: UINT = 0x0001;
pub const GWLP_USERDATA: INT = -21;

pub const IDC_ARROW: [*:0]align(1) const u16 = @ptrFromInt(32512);
pub const IDI_APPLICATION: [*:0]align(1) const u16 = @ptrFromInt(32512);

pub const DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2: DPI_AWARENESS_CONTEXT =
    @ptrFromInt(@as(usize, @bitCast(@as(isize, -4))));

pub const SWP_NOZORDER: UINT = 0x0004;
pub const SWP_NOACTIVATE: UINT = 0x0010;

// user32
pub extern "user32" fn RegisterClassExW(*const WNDCLASSEXW) callconv(WINAPI) ATOM;
pub extern "user32" fn UnregisterClassW(lpClassName: [*:0]const u16, hInstance: ?HINSTANCE) callconv(WINAPI) BOOL;
pub extern "user32" fn CreateWindowExW(
    dwExStyle: DWORD,
    lpClassName: [*:0]const u16,
    lpWindowName: [*:0]const u16,
    dwStyle: DWORD,
    X: INT,
    Y: INT,
    nWidth: INT,
    nHeight: INT,
    hWndParent: ?HWND,
    hMenu: ?HMENU,
    hInstance: ?HINSTANCE,
    lpParam: ?*anyopaque,
) callconv(WINAPI) ?HWND;
pub extern "user32" fn DestroyWindow(HWND) callconv(WINAPI) BOOL;
pub extern "user32" fn ShowWindow(HWND, nCmdShow: INT) callconv(WINAPI) BOOL;
pub extern "user32" fn DefWindowProcW(HWND, UINT, WPARAM, LPARAM) callconv(WINAPI) LRESULT;
pub extern "user32" fn PeekMessageW(*MSG, ?HWND, UINT, UINT, UINT) callconv(WINAPI) BOOL;
pub extern "user32" fn TranslateMessage(*const MSG) callconv(WINAPI) BOOL;
pub extern "user32" fn DispatchMessageW(*const MSG) callconv(WINAPI) LRESULT;
pub extern "user32" fn LoadCursorW(?HINSTANCE, [*:0]align(1) const u16) callconv(WINAPI) ?HCURSOR;
pub extern "user32" fn LoadIconW(?HINSTANCE, [*:0]align(1) const u16) callconv(WINAPI) ?HICON;
pub extern "user32" fn AdjustWindowRectEx(*RECT, DWORD, BOOL, DWORD) callconv(WINAPI) BOOL;
pub extern "user32" fn AdjustWindowRectExForDpi(*RECT, DWORD, BOOL, DWORD, UINT) callconv(WINAPI) BOOL;
pub extern "user32" fn GetClientRect(HWND, *RECT) callconv(WINAPI) BOOL;
pub extern "user32" fn SetWindowTextW(HWND, [*:0]const u16) callconv(WINAPI) BOOL;
pub extern "user32" fn SetWindowPos(HWND, ?HWND, INT, INT, INT, INT, UINT) callconv(WINAPI) BOOL;
pub extern "user32" fn SetCapture(HWND) callconv(WINAPI) ?HWND;
pub extern "user32" fn ReleaseCapture() callconv(WINAPI) BOOL;
pub extern "user32" fn SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT) callconv(WINAPI) BOOL;
pub extern "user32" fn GetDpiForWindow(HWND) callconv(WINAPI) UINT;

pub fn getWindowUserData(hwnd: HWND) isize {
    return if (@sizeOf(usize) == 8) GetWindowLongPtrW(hwnd, GWLP_USERDATA) else GetWindowLongW(hwnd, GWLP_USERDATA);
}
pub fn setWindowUserData(hwnd: HWND, value: isize) void {
    _ = if (@sizeOf(usize) == 8) SetWindowLongPtrW(hwnd, GWLP_USERDATA, value) else SetWindowLongW(hwnd, GWLP_USERDATA, value);
}
// Only the variant matching the pointer size is ever referenced (lazy analysis).
pub extern "user32" fn GetWindowLongPtrW(HWND, INT) callconv(WINAPI) isize;
pub extern "user32" fn SetWindowLongPtrW(HWND, INT, isize) callconv(WINAPI) isize;
pub extern "user32" fn GetWindowLongW(HWND, INT) callconv(WINAPI) isize;
pub extern "user32" fn SetWindowLongW(HWND, INT, isize) callconv(WINAPI) isize;

// kernel32
pub extern "kernel32" fn GetModuleHandleW(?[*:0]const u16) callconv(WINAPI) ?HMODULE;
pub extern "kernel32" fn Sleep(dwMilliseconds: DWORD) callconv(WINAPI) void;
pub extern "kernel32" fn QueryPerformanceCounter(*i64) callconv(WINAPI) BOOL;
pub extern "kernel32" fn QueryPerformanceFrequency(*i64) callconv(WINAPI) BOOL;

// files (used for asset hot reload)
pub const HANDLE = *opaque {};
pub const INVALID_HANDLE_VALUE: usize = std.math.maxInt(usize);
pub const GENERIC_READ: DWORD = 0x80000000;
pub const FILE_SHARE_READ: DWORD = 0x1;
pub const FILE_SHARE_WRITE: DWORD = 0x2;
pub const FILE_SHARE_DELETE: DWORD = 0x4;
pub const OPEN_EXISTING: DWORD = 3;
pub const FILE_ATTRIBUTE_NORMAL: DWORD = 0x80;
pub const FILETIME = extern struct { dwLowDateTime: DWORD, dwHighDateTime: DWORD };
pub const WIN32_FILE_ATTRIBUTE_DATA = extern struct {
    dwFileAttributes: DWORD,
    ftCreationTime: FILETIME,
    ftLastAccessTime: FILETIME,
    ftLastWriteTime: FILETIME,
    nFileSizeHigh: DWORD,
    nFileSizeLow: DWORD,
};
pub extern "kernel32" fn CreateFileW(
    lpFileName: [*:0]const u16,
    dwDesiredAccess: DWORD,
    dwShareMode: DWORD,
    lpSecurityAttributes: ?*anyopaque,
    dwCreationDisposition: DWORD,
    dwFlagsAndAttributes: DWORD,
    hTemplateFile: ?HANDLE,
) callconv(WINAPI) usize;
pub extern "kernel32" fn ReadFile(HANDLE, [*]u8, DWORD, ?*DWORD, ?*anyopaque) callconv(WINAPI) BOOL;
pub extern "kernel32" fn GetFileSizeEx(HANDLE, *i64) callconv(WINAPI) BOOL;
pub extern "kernel32" fn CloseHandle(HANDLE) callconv(WINAPI) BOOL;
pub extern "kernel32" fn GetFileAttributesExW([*:0]const u16, INT, *WIN32_FILE_ATTRIBUTE_DATA) callconv(WINAPI) BOOL;

fn widePath(buf: []u16, path: []const u8) ?[*:0]const u16 {
    if (path.len >= buf.len) return null;
    const n = std.unicode.utf8ToUtf16Le(buf[0 .. buf.len - 1], path) catch return null;
    for (buf[0..n]) |*c| if (c.* == '/') {
        c.* = '\\';
    };
    buf[n] = 0;
    return buf[0..n :0].ptr;
}

/// Last-write time of a file (100ns ticks), or null if it can't be read.
pub fn fileModTime(path: []const u8) ?u64 {
    var buf: [1024]u16 = undefined;
    const wpath = widePath(&buf, path) orelse return null;
    var data: WIN32_FILE_ATTRIBUTE_DATA = undefined;
    if (GetFileAttributesExW(wpath, 0, &data) == 0) return null;
    return (@as(u64, data.ftLastWriteTime.dwHighDateTime) << 32) | data.ftLastWriteTime.dwLowDateTime;
}

pub extern "kernel32" fn GetModuleFileNameW(?HMODULE, [*]u16, DWORD) callconv(WINAPI) DWORD;

/// Directory containing the running .exe (UTF-8, no trailing separator).
pub fn exeDirAlloc(gpa: std.mem.Allocator) ![]u8 {
    var wbuf: [2048]u16 = undefined;
    const n = GetModuleFileNameW(null, &wbuf, wbuf.len);
    if (n == 0 or n >= wbuf.len) return error.ExePathUnavailable;
    var end: usize = n;
    while (end > 0 and wbuf[end - 1] != '\\' and wbuf[end - 1] != '/') end -= 1;
    if (end > 0) end -= 1;
    var buf: [2048 * 3]u8 = undefined;
    const len = try std.unicode.utf16LeToUtf8(&buf, wbuf[0..end]);
    return gpa.dupe(u8, buf[0..len]);
}

/// Read a whole file into a buffer with the given alignment. Shares read/write
/// so it works while an editor or `zig build --watch` holds the file.
pub fn readFileAlloc(gpa: std.mem.Allocator, path: []const u8, comptime alignment: std.mem.Alignment) ![]align(alignment.toByteUnits()) u8 {
    var buf: [1024]u16 = undefined;
    const wpath = widePath(&buf, path) orelse return error.BadPath;
    const h_raw = CreateFileW(wpath, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, null, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, null);
    if (h_raw == INVALID_HANDLE_VALUE) return error.FileNotFound;
    const h: HANDLE = @ptrFromInt(h_raw);
    defer _ = CloseHandle(h);
    var size: i64 = 0;
    if (GetFileSizeEx(h, &size) == 0) return error.ReadFailed;
    const out = try gpa.alignedAlloc(u8, alignment, @intCast(size));
    errdefer gpa.free(out);
    var done: usize = 0;
    while (done < out.len) {
        var got: DWORD = 0;
        const want: DWORD = @intCast(@min(out.len - done, 1 << 30));
        if (ReadFile(h, out[done..].ptr, want, &got, null) == 0 or got == 0) return error.ReadFailed;
        done += got;
    }
    return out;
}

// helpers
pub inline fn loword(x: anytype) u16 {
    return @truncate(@as(usize, @bitCast(x)));
}
pub inline fn hiword(x: anytype) u16 {
    return @truncate(@as(usize, @bitCast(x)) >> 16);
}
/// GET_X_LPARAM / GET_Y_LPARAM (signed, for multi-monitor coords).
pub inline fn getXLParam(lp: LPARAM) i32 {
    return @as(i16, @bitCast(loword(lp)));
}
pub inline fn getYLParam(lp: LPARAM) i32 {
    return @as(i16, @bitCast(hiword(lp)));
}

pub inline fn SUCCEEDED(hr: HRESULT) bool {
    return hr >= 0;
}
pub inline fn FAILED(hr: HRESULT) bool {
    return hr < 0;
}
