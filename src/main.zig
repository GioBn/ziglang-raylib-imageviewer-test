const std = @import("std");
const rl = @import("raylib");

fn focusCamera(camera: *rl.Camera2D) void {
    const mouse_position = rl.getMousePosition();
    camera.target = rl.getScreenToWorld2D(mouse_position, camera.*);
    camera.offset = mouse_position;
}

pub fn main() !void {
    rl.setConfigFlags(rl.ConfigFlags{ .window_resizable = true });
    rl.initWindow(1280, 720, "2dollarcigar image viewer");
    defer rl.closeWindow();

    var arena = std.heap.ArenaAllocator.init(std.heap.c_allocator);
    defer arena.deinit();
    const allocator = arena.allocator();

    var textures = std.ArrayList(rl.Texture2D){
        .items = &[_]rl.Texture2D{},
        .capacity = 0,
    };

    defer {
        for (textures.items) |texture| {
            rl.unloadTexture(texture);
        }
        textures.deinit(allocator);
    }

    const reset_key = rl.KeyboardKey.r;
    const filter_switching_key = rl.KeyboardKey.y;
    const rotation_reset_key = rl.MouseButton.right;
    const zoom_reset_key = rl.MouseButton.middle;
    const zoom_sensitivity: f32 = 0.0625;
    const rotation_sensitivity: f32 = -2;
    const deg2rad: f32 = std.math.pi / 180.0;

    var filterMode: c_int = 0;

    var camera = rl.Camera2D{
        .offset = rl.Vector2{ .x = 0, .y = 0 },
        .target = rl.Vector2{ .x = 0, .y = 0 },
        .rotation = 0,
        .zoom = 1,
    };

    //Main logic
    while (!rl.windowShouldClose()) {
        if (rl.isFileDropped()) {
            const dropped_files = rl.loadDroppedFiles();
            defer rl.unloadDroppedFiles(dropped_files);

            for (dropped_files.paths[0..dropped_files.count]) |dropped_file_path| {
                const path: [:0]u8 = std.mem.span(dropped_file_path);
                var texture = try rl.loadTexture(path);
                rl.genTextureMipmaps(&texture);
                if (texture.mipmaps == 1) {
                    std.debug.print("{s}", .{"Mipmap failed to generate\n"});
                }
                rl.setTextureFilter(texture, rl.TextureFilter.point);
                try textures.append(allocator, texture);
            }
        }

        if (rl.isKeyPressed(reset_key)) {
            textures.clearRetainingCapacity();
            for (textures.items) |texture| {
                rl.unloadTexture(texture);
            }
        }
        /////Fix the angle rotation later - got streams to watch rn.
        if (rl.isMouseButtonDown(rl.MouseButton.left)) {
            focusCamera(&camera);
            const translation = rl.math.vector2Negate(rl.math.vector2Scale(rl.getMouseDelta(), 1 / camera.zoom));
            camera.target = rl.math.vector2Add(rl.math.vector2Rotate(translation, camera.rotation * -deg2rad), camera.target);
        }

        if (rl.isKeyPressed(filter_switching_key)) {
            var texture_filter: rl.TextureFilter = undefined;
            switch (filterMode) {
                0 => texture_filter = rl.TextureFilter.bilinear,
                1 => texture_filter = rl.TextureFilter.trilinear,
                2 => texture_filter = rl.TextureFilter.anisotropic_4x,
                3 => texture_filter = rl.TextureFilter.anisotropic_8x,
                4 => texture_filter = rl.TextureFilter.anisotropic_16x,
                5 => texture_filter = rl.TextureFilter.point,
                else => unreachable,
            }
            filterMode = @mod(filterMode + 1, 6);
            for (textures.items) |texture| {
                rl.setTextureFilter(texture, texture_filter);
            }
            std.debug.print("{d}", .{filterMode});
        }

        if (rl.getMouseWheelMove() != 0) {
            const mouse_wheel_move = rl.getMouseWheelMove();
            focusCamera(&camera);
            if (rl.isKeyDown(rl.KeyboardKey.left_shift)) {
                camera.rotation += mouse_wheel_move * rotation_sensitivity;
            } else {
                camera.zoom += mouse_wheel_move * zoom_sensitivity;
            }
        }

        if (rl.isMouseButtonDown(zoom_reset_key)) {
            focusCamera(&camera);
            camera.zoom = 1;
        }
        if (rl.isMouseButtonDown(rotation_reset_key)) {
            focusCamera(&camera);
            camera.rotation = 0;
        }

        if (camera.zoom < 0.125) {
            camera.zoom = 0.125;
        }
        if (camera.zoom > 64) {
            camera.zoom = 64;
        }

        rl.beginDrawing();
        rl.beginMode2D(camera);
        defer rl.endDrawing();
        defer rl.endMode2D();

        var photo_placement: i32 = 0;

        for (textures.items) |texture| {
            rl.drawTexture(texture, photo_placement, 0, rl.Color.white);
            photo_placement += texture.width;
        }

        rl.clearBackground(rl.Color.black);
    }
}
