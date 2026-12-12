pub const Window = @import("Window.zig");
pub const Gfx = @import("Gfx.zig");
pub const Renderer = @import("Renderer.zig");
pub const Timer = @import("Timer.zig");
pub const d3d11 = @import("d3d11.zig");
pub const Text = @import("Text.zig");
pub const win32 = @import("win32.zig");

comptime {
    if (@import("builtin").os.tag != .windows) @compileError("this application supports windows targets only.");
}
