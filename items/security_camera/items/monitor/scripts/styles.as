namespace security_camera_monitor {
    class MonitorStyle {
        string resource;
        bool has_sliding_covers = false;
        bool uses_floor_animation = false;
        bool can_shatter = false;
        bool supports_broken_start = false;
        bool uses_retro_cover = false;
    }

    MonitorStyle selected_style(const string &in style) {
        MonitorStyle result;
        if (style == "BEE2_CLEAN") {
            result.resource = "security_camera:monitor_clean";
            result.has_sliding_covers = result.uses_floor_animation = result.can_shatter = true;
        } else if (style == "BEE2_PORTAL_1") {
            result.resource = "security_camera:monitor_p1";
            result.has_sliding_covers = result.can_shatter = true;
        } else if (style == "BEE2_OVERGROWN") {
            result.resource = "security_camera:monitor_overgrown";
            result.supports_broken_start = true;
        } else if (style == "BEE2_1950s") {
            result.resource = "security_camera:monitor_retro";
            result.uses_retro_cover = true;
        }
        return result;
    }

    bool has_screen_camera(const editor::ExportInput &in input) {
        for (uint index = 0; index < input.spatial_items.length(); ++index)
            if (input.spatial_items[index].item.type == "security_camera.camera") return true;
        return false;
    }

    bool has_laser(const editor::ExportInput &in input) {
        for (uint index = 0; index < input.spatial_items.length(); ++index) {
            const string type = input.spatial_items[index].item.type;
            if (type == "laser.emitter_center" || type == "laser.emitter_offset" ||
                type == "ITEM_LASER_EMITTER") return true;
        }
        return false;
    }
}
