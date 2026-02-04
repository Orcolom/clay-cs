const std = @import("std");

// list of targets to build

const TargetType = enum {
    dll,
    lib,
    dylib,
    so,
};

const TargetData = struct {
    target: std.Target.Query,
    target_type: TargetType,
};

const TARGETS = [_]TargetData{
    .{ .target = .{ .cpu_arch = .x86_64, .os_tag = .windows }, .target_type = .dll },
    .{ .target = .{ .cpu_arch = .x86_64, .os_tag = .windows }, .target_type = .lib },
    .{ .target = .{ .cpu_arch = .aarch64, .os_tag = .macos }, .target_type = .dylib },
    .{ .target = .{ .cpu_arch = .x86_64, .os_tag = .macos }, .target_type = .dylib },
    .{ .target = .{ .cpu_arch = .x86_64, .os_tag = .linux }, .target_type = .so },
};

pub fn build(b: *std.Build) void {

    // Standard optimization options allow the person running `zig build` to select
    // between Debug, ReleaseSafe, ReleaseFast, and ReleaseSmall. Here we do not
    // set a preferred release mode, allowing the user to decide how to optimize.
    const optimize = b.standardOptimizeOption(.{});

    for (TARGETS) |TARGETDATA| {
        const name = std.fmt.allocPrint(b.allocator, "{s}-{s}-{s}-Clay", .{
            @tagName(TARGETDATA.target.cpu_arch.?),
            @tagName(TARGETDATA.target.os_tag.?),
            getTargetTypeName(TARGETDATA.target_type),
        }) catch |err| {
            std.debug.print("Failed to allocate memory {}\n", .{err});
            return;
        };

        const resolvedTarget = b.resolveTargetQuery(TARGETDATA.target);

        const flags = [_][]const u8{
            "-std=c99",
            "-fdeclspec",
        };

        var lib: *std.Build.Step.Compile = undefined;

        if (isTargetTypeDynamic(TARGETDATA.target_type)) {
            lib = b.addLibrary(.{
                .name = name,
                .linkage = .dynamic,
                .root_module = b.createModule(.{
                    .target = resolvedTarget,
                    .optimize = optimize,
                }),
            });
        } else {
            lib = b.addLibrary(.{
                .name = name,
                .linkage = .static,
                .root_module = b.createModule(.{
                    .target = resolvedTarget,
                    .optimize = optimize,
                }),
            });
        }

        lib.linkLibC();
        lib.addIncludePath(b.path("src/clay/clay.h"));
        lib.addCSourceFile(.{ .file = b.path("src/clay.c"), .flags = &flags });
        if (isTargetTypeDynamic(TARGETDATA.target_type)) {
            lib.root_module.addCMacro("CLAY_DLL", "1");
        }

        b.installArtifact(lib);
    }
}

fn getTargetTypeName(target_type: TargetType) []const u8 {
    return switch (target_type) {
        .dll => "dll",
        .lib => "lib",
        .dylib => "dylib",
        .so => "so",
    };
}

fn isTargetTypeDynamic(target_type: TargetType) bool {
    return switch (target_type) {
        .dll => true,
        .dylib => true,
        .so => true,
        else => false,
    };
}
