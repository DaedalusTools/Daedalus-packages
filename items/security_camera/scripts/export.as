namespace math {
    import double radians_per_degree() from "math";
    import double degrees_per_radian() from "math";
}

namespace security_camera {
    enum ExportConstants {
        QUARTER_CELL_UNITS = 32,
        TARGET_REACH_UNITS = 512,
        MOUNTING_PATCH_HALF_SIZE = 16,
        COLLISION_CONTENTS_SOLID = 1,
        CAMERA_FOV_DEGREES = 60,
        BASE_INSTANCE = 0,
        YAW_INSTANCE = 1,
        PITCH_INSTANCE = 2
    }

    string clean_style() { return "BEE2_CLEAN"; }
    string p1_style() { return "BEE2_PORTAL_1"; }
    string retro_style() { return "BEE2_1950s"; }
    string overgrown_style() { return "BEE2_OVERGROWN"; }
    string monitor_type() { return "security_camera.monitor"; }
    bool is_monitor(const editor::Item &in item) {
        return item.type == monitor_type() && item.child == "monitor";
    }

    bool is_authoritative_monitor(const editor::ExportInput &in input) {
        if (!is_monitor(input.item)) return false;
        for (uint index = 0; index < input.spatial_items.length(); ++index)
            if (is_monitor(input.spatial_items[index].item) &&
                input.spatial_items[index].item.identity < input.item.identity) return false;
        return true;
    }
    string camera_template() { return "security_camera:camera_mounting_template"; }

    class CameraOffsets {
        editor::Vector yaw, pitch, camera;
    }

    class CameraView {
        editor::Item item;
        editor::Vector origin, angles, yaw_position, pitch_position, yaw_angles, pitch_angles;
        bool starts_enabled = false;
        double base_yaw = 0;
    }

    double radians(double degrees) {
        return degrees * math::radians_per_degree();
    }

    editor::Vector phase_offset(const editor::Pose &in pose) {
        return editor::Vector(pose.phase_x * QUARTER_CELL_UNITS,
                              pose.phase_y * QUARTER_CELL_UNITS,
                              pose.phase_z * QUARTER_CELL_UNITS);
    }

    editor::Vector rotate_yaw(const editor::Vector &in value, double yaw_degrees) {
        double cosine = cos(radians(yaw_degrees));
        double sine = sin(radians(yaw_degrees));
        return editor::Vector(value.x * cosine - value.y * sine,
                              value.x * sine + value.y * cosine, value.z);
    }

    editor::Vector rotate_angles(const editor::Vector &in value, double pitch_degrees, double yaw_degrees) {
        double pitch_cosine = cos(radians(pitch_degrees));
        double pitch_sine = sin(radians(pitch_degrees));
        double yaw_cosine = cos(radians(yaw_degrees));
        double yaw_sine = sin(radians(yaw_degrees));
        return editor::Vector(
            value.x * pitch_cosine * yaw_cosine - value.y * yaw_sine +
                value.z * pitch_sine * yaw_cosine,
            value.x * pitch_cosine * yaw_sine + value.y * yaw_cosine +
                value.z * pitch_sine * yaw_sine,
            -value.x * pitch_sine + value.z * pitch_cosine);
    }

    editor::Vector direction_angles(const editor::Vector &in direction) {
        double horizontal = sqrt(direction.x * direction.x + direction.y * direction.y);
        return editor::Vector(atan2(-direction.z, horizontal) * math::degrees_per_radian(),
                              atan2(direction.y, direction.x) * math::degrees_per_radian(), 0);
    }

    string camera_instance_resource(const string &in style, uint part) {
        if (style == clean_style()) {
            if (part == BASE_INSTANCE) return "camera_base_clean";
            if (part == YAW_INSTANCE) return "camera_yaw_clean";
            if (part == PITCH_INSTANCE) return "camera_pitch_clean";
        } else if (style == p1_style()) {
            if (part == BASE_INSTANCE) return "camera_base_p1";
            if (part == YAW_INSTANCE) return "camera_yaw_p1";
            if (part == PITCH_INSTANCE) return "camera_pitch_p1";
        } else if (style == retro_style()) {
            if (part == BASE_INSTANCE) return "camera_base_1950s";
            if (part == YAW_INSTANCE) return "camera_yaw_1950s";
            if (part == PITCH_INSTANCE) return "camera_pitch_1950s";
        } else if (style == overgrown_style()) {
            if (part == BASE_INSTANCE) return "camera_base_overgrown";
            if (part == YAW_INSTANCE) return "camera_yaw_overgrown";
            if (part == PITCH_INSTANCE) return "camera_pitch_overgrown";
        }
        return "";
    }

    CameraOffsets clean_offsets() {
        CameraOffsets result;
        // Values are selected from cam_clean.cfg in the BEE2 monitors package.
        result.yaw = editor::Vector(-37.53, 0, -8.9777);
        result.pitch = editor::Vector(0, 0, -5.5);
        result.camera = editor::Vector(18, 9.66, -0.75);
        return result;
    }

    CameraOffsets camera_offsets(const string &in style) {
        // cam_p1.cfg and cam_retro.cfg; Overgrown shares cam_clean.cfg.
        if (style == p1_style()) {
            CameraOffsets result;
            result.yaw = editor::Vector(-31.818362, -0.25, 12);
            result.pitch = editor::Vector(0, 0, -25.5);
            result.camera = editor::Vector(18, 0.5, -0.5);
            return result;
        }
        if (style == retro_style()) {
            CameraOffsets result;
            result.yaw = editor::Vector(-40, 0, 0);
            result.pitch = editor::Vector();
            result.camera = editor::Vector(22, 0, 6);
            return result;
        }
        return clean_offsets();
    }

    editor::Vector vector_from_text(const string &in text, bool &out is_valid) {
        is_valid = false;
        int first = text.findFirst(" ");
        if (first < 0) return editor::Vector();
        int second = text.findFirst(" ", first + 1);
        if (second < 0) return editor::Vector();
        string x_text = text.substr(0, first);
        string y_text = text.substr(first + 1, second - first - 1);
        string z_text = text.substr(second + 1);
        if (x_text == "" || y_text == "" || z_text == "") return editor::Vector();
        is_valid = true;
        return editor::Vector(parseFloat(x_text), parseFloat(y_text), parseFloat(z_text));
    }

    editor::Vector cell_center_world(const editor::Pose &in pose) {
        return (pose.cell + pose.offset + editor::Vector(0.5, 0.5, 0.5)) * editor::CELL_SIZE;
    }

    editor::Vector aim_target_position(const editor::Item &in target) {
        return cell_center_world(target.pose) + phase_offset(target.pose) +
               target.pose.normal * editor::HALF_CELL;
    }

    bool valid_start_enabled(const editor::Item &in item, bool &out starts_enabled) {
        string value = item.property("StartEnabled", "1");
        if (value != "0" && value != "1") return false;
        starts_enabled = value == "1";
        return true;
    }

    CameraView camera_layout(const editor::Item &in item, const editor::Item &in target,
                             const editor::Vector &in base_origin, const string &in style,
                             string &out diagnostic) {
        CameraView result;
        result.item = item;
        if (!valid_start_enabled(item, result.starts_enabled)) {
            diagnostic = "Security camera StartEnabled must be zero or one.";
            return result;
        }
        if (abs(item.pose.normal.z) > 0.1) return result;

        result.base_yaw = atan2(item.pose.normal.y, item.pose.normal.x) * math::degrees_per_radian();
        if (result.base_yaw < 0) result.base_yaw += 360;
        CameraOffsets offsets = camera_offsets(style);
        result.yaw_position = base_origin + phase_offset(item.pose) +
                              rotate_yaw(offsets.yaw, result.base_yaw);

        editor::Vector target_position = target.identity == 0
            ? base_origin + phase_offset(item.pose) + item.pose.normal * TARGET_REACH_UNITS
            : aim_target_position(target);
        editor::Vector aim = direction_angles(target_position - result.yaw_position);
        result.yaw_angles = editor::Vector(0, aim.y, 0);
        result.pitch_angles = editor::Vector(aim.x, aim.y, 0);
        result.pitch_position = result.yaw_position +
                                rotate_yaw(offsets.pitch, aim.y + result.base_yaw);
        result.origin = result.pitch_position + rotate_angles(offsets.camera, aim.x, aim.y);
        result.angles = direction_angles(target_position - result.origin);
        return result;
    }

    editor::Item paired_target(const editor::Item &in camera, const editor::ExportInput &in input,
                               const array<editor::Item> &in related) {
        if (camera.identity == input.item.identity && input.partner.child == "aim_target")
            return input.partner;
        for (uint index = 0; index < related.length(); ++index)
            if (related[index].child == "aim_target") return related[index];
        return editor::Item();
    }

    uint standard_input_count(const editor::ExportInput &in input) {
        uint count = 0;
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] == "CONNECTION_STANDARD") ++count;
        return count;
    }

    bool has_unsupported_input(const editor::ExportInput &in input) {
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] != "CONNECTION_STANDARD") return true;
        return false;
    }

    bool has_packaged_monitor(const editor::ExportInput &in input, bool &out unsupported) {
        unsupported = false;
        bool found = input.item.type == monitor_type() && input.item.child == "monitor";
        for (uint index = 0; index < input.spatial_items.length(); ++index) {
            const editor::Item item = input.spatial_items[index].item;
            if (item.type != monitor_type()) continue;
            found = true;
            if (item.child != "monitor") unsupported = true;
        }
        return found && !unsupported;
    }

    bool monitor_uses_cooperative_transition(const editor::ExportInput &in input) {
        if (is_monitor(input.item))
            return input.item.property("CoopMode", "0") == "1";
        for (uint index = 0; index < input.spatial_items.length(); ++index) {
            const editor::Item item = input.spatial_items[index].item;
            if (is_monitor(item)) return item.property("CoopMode", "0") == "1";
        }
        return false;
    }

    void append_current_spatial_item(array<editor::SpatialItem> &inout items,
                                     const editor::ExportInput &in input) {
        for (uint index = 0; index < items.length(); ++index)
            if (items[index].item.identity == input.item.identity) return;
        editor::SpatialItem current;
        current.item = input.item;
        current.related = input.related;
        current.target = input.target;
        items.insertLast(current);
    }

    bool is_camera_item(const editor::Item &in item) {
        return item.type == "security_camera.camera" && item.child == "camera";
    }

    bool camera_views(const editor::ExportInput &in input, array<CameraView> &out views,
                      string &out diagnostic) {
        if (camera_instance_resource(input.content.style, BASE_INSTANCE) == "") return false;
        array<editor::SpatialItem> cameras = input.spatial_items;
        append_current_spatial_item(cameras, input);
        for (uint index = 0; index < cameras.length(); ++index) {
            const editor::SpatialItem spatial = cameras[index];
            const editor::Item camera = spatial.item;
            if (!is_camera_item(camera)) continue;
            editor::Item target = paired_target(camera, input, spatial.related);
            CameraView view = camera_layout(camera, target,
                                            cell_center_world(camera.pose), input.content.style, diagnostic);
            if (diagnostic != "") return false;
            if (abs(camera.pose.normal.z) > 0.1) continue;

            uint insert_at = views.length();
            while (insert_at > 0) {
                const CameraView previous = views[insert_at - 1];
                bool comes_before = view.origin.x < previous.origin.x ||
                    (view.origin.x == previous.origin.x && view.origin.y < previous.origin.y) ||
                    (view.origin.x == previous.origin.x && view.origin.y == previous.origin.y &&
                     view.origin.z < previous.origin.z) ||
                    (view.origin.x == previous.origin.x && view.origin.y == previous.origin.y &&
                     view.origin.z == previous.origin.z &&
                     view.item.identity < previous.item.identity);
                if (!comes_before) break;
                insert_at--;
            }
            views.insertAt(insert_at, view);
        }
        return true;
    }

    editor::Vector marker_normal(const editor::Vector &in angles) {
        double pitch = radians(angles.x);
        double yaw = radians(angles.y);
        double roll = radians(angles.z);
        double pitch_cosine = cos(pitch);
        double pitch_sine = sin(pitch);
        double yaw_cosine = cos(yaw);
        double yaw_sine = sin(yaw);
        double roll_cosine = cos(roll);
        double roll_sine = sin(roll);
        return editor::Vector(round(roll_cosine * pitch_sine * yaw_cosine + yaw_sine * roll_sine),
                              round(roll_cosine * pitch_sine * yaw_sine - yaw_cosine * roll_sine),
                              round(pitch_cosine * roll_cosine));
    }

    string mounting_template_error(const editor::ExportInput &in input) {
        if (input.templates.length() != 1 || input.templates[0].resource != camera_template() ||
            input.templates[0].solids.length() != 0)
            return "Security camera mounting template requires marker-only geometry.";

        const editor::SourceTemplate source = input.templates[0];
        uint tile_setter_count = 0;
        for (uint index = 0; index < source.markers.length(); ++index) {
            const editor::SourceMarker marker = source.markers[index];
            if (marker.class_name == "bee2_template_conf") continue;
            if (marker.class_name != "bee2_template_tilesetter")
                return "Security camera mounting template contains an unsupported entity.";
            if (marker.field("skin") != "4")
                return "Security camera mounting template requires nodraw tile setters.";
            bool valid_angles;
            editor::Vector angles = vector_from_text(marker.field("angles"), valid_angles);
            if (!valid_angles || abs(angles.x) > 360 || abs(angles.y) > 360 ||
                abs(angles.z) > 360 ||
                angles.x != round(angles.x / 90) * 90 ||
                angles.y != round(angles.y / 90) * 90 ||
                angles.z != round(angles.z / 90) * 90)
                return "Security camera mounting setters require cardinal angles.";
            ++tile_setter_count;
        }
        if (tile_setter_count == 0)
            return "Security camera mounting template has no tile setters.";
        return "";
    }

    void append_mounting_patches(editor::ExportPlan &inout plan,
                                 const editor::ExportInput &in input) {
        const editor::SourceTemplate source = input.templates[0];
        double base_yaw = atan2(input.item.pose.normal.y, input.item.pose.normal.x) *
            math::degrees_per_radian();
        if (base_yaw < 0) base_yaw += 360;
        for (uint index = 0; index < source.markers.length(); ++index) {
            const editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "bee2_template_tilesetter") continue;
            bool valid_angles;
            editor::Vector angles = vector_from_text(marker.field("angles"), valid_angles);
            editor::Vector normal = rotate_yaw(marker_normal(angles), base_yaw);
            normal = editor::Vector(round(normal.x), round(normal.y), round(normal.z));
            int axis = abs(normal.x) > 0.5 ? 0 : abs(normal.y) > 0.5 ? 1 : 2;
            editor::Vector center = input.origin + rotate_yaw(marker.position, base_yaw);
            editor::SurfacePatch patch;
            patch.minimum = center - editor::Vector(MOUNTING_PATCH_HALF_SIZE,
                                                      MOUNTING_PATCH_HALF_SIZE,
                                                      MOUNTING_PATCH_HALF_SIZE);
            patch.maximum = center + editor::Vector(MOUNTING_PATCH_HALF_SIZE,
                                                      MOUNTING_PATCH_HALF_SIZE,
                                                      MOUNTING_PATCH_HALF_SIZE);
            if (axis == 0) {
                patch.minimum.x = center.x;
                patch.maximum.x = center.x;
            } else if (axis == 1) {
                patch.minimum.y = center.y;
                patch.maximum.y = center.y;
            } else {
                patch.minimum.z = center.z;
                patch.maximum.z = center.z;
            }
            patch.normal = normal;
            plan.nodraw_patches.insertLast(patch);

            editor::SurfaceClaim claim;
            claim.axis = axis;
            claim.minimum = patch.minimum;
            claim.maximum = patch.maximum;
            plan.claims.insertLast(claim);
        }
    }

    string source_error(const editor::ExportInput &in input) {
        if (camera_instance_resource(input.content.style, BASE_INSTANCE) == "" ||
            camera_instance_resource(input.content.style, YAW_INSTANCE) == "" ||
            camera_instance_resource(input.content.style, PITCH_INSTANCE) == "")
            return "Security camera requires its packaged base, yaw and pitch instances.";
        if (mounting_template_error(input) != "")
            return mounting_template_error(input);
        return "";
    }

    void append_collision_reservations(editor::ExportPlan &inout plan,
                                       const editor::ExportInput &in input) {
        editor::CollisionSource source;
        source.origin = input.origin;
        source.forward = input.item.pose.forward;
        source.normal = input.item.pose.normal;

        editor::CollisionShape wall_mount;
        wall_mount.minimum = editor::Vector(-32, -32, -64);
        wall_mount.maximum = editor::Vector(32, 32, -56);
        wall_mount.contents = COLLISION_CONTENTS_SOLID;
        source.shapes.insertLast(wall_mount);

        editor::CollisionShape camera_housing;
        camera_housing.minimum = editor::Vector(-16, -16, -56);
        camera_housing.maximum = editor::Vector(16, 16, -22);
        camera_housing.contents = COLLISION_CONTENTS_SOLID;
        source.shapes.insertLast(camera_housing);

        plan.collision_sources.insertLast(source);
        plan.known_collision_reservation_contents = 511;
    }

    editor::SpatialQueries export_spatial_queries(const editor::ExportInput &in input) {
        editor::SpatialQueries result;
        result.item_types = {"security_camera.camera", monitor_type(), "laser.emitter_center",
                             "laser.emitter_offset", "ITEM_LASER_EMITTER"};
        result.item_relationships = true;
        return result;
    }

    editor::ResourceRequests export_templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        if (input.item.child == "camera") result.resources = {camera_template()};
        return result;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_contents = 511;

        if (input.item.child == "aim_target") return result;
        if (camera_instance_resource(input.content.style, BASE_INSTANCE) == "") {
            result.required_evidence.insertLast("Security camera requires a packaged base instance for its style.");
            return result;
        }
        append_collision_reservations(result, input);
        string error = source_error(input);
        if (error != "") {
            result.diagnostic = error;
            return result;
        }
        if (abs(input.item.pose.normal.z) > 0.1) {
            result.required_evidence.insertLast("Security camera must be mounted on a wall.");
            return result;
        }
        bool starts_enabled;
        if (!valid_start_enabled(input.item, starts_enabled)) {
            result.diagnostic = "Security camera StartEnabled must be zero or one.";
            return result;
        }
        append_mounting_patches(result, input);

        bool unsupported_monitor;
        bool monitor_present = has_packaged_monitor(input, unsupported_monitor);
        if (!monitor_present && unsupported_monitor) {
            result.required_evidence.insertLast(
                "Security-camera inputs require the packaged monitor capability.");
            return result;
        }
        if (!monitor_present) return result;
        array<CameraView> views;
        string view_error;
        if (!camera_views(input, views, view_error)) {
            if (view_error != "") result.diagnostic = view_error;
            return result;
        }
        if (views.length() == 0) {
            result.required_evidence.insertLast(
                "Monitors with no valid security cameras require the monitor-owned fallback service.");
            return result;
        }
        if (has_unsupported_input(input))
            result.required_evidence.insertLast("Security camera only supports standard enable inputs.");
        result.required_resources.insertLast(resource::engine_path("security_camera:monitor_camera_script"));
        return result;
    }

    void orient(InstanceDraft@ instance, const editor::Vector &in angles) {
        instance.angles(angles.x, angles.y, angles.z);
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (input.item.child == "aim_target") return;
        string base_resource = camera_instance_resource(input.content.style, BASE_INSTANCE);
        if (base_resource == "") {
            builder.reject_export("Security camera requires a packaged base instance for its style.");
            return;
        }
        string error = source_error(input);
        if (error != "") {
            builder.reject_export(error);
            return;
        }
        if (abs(input.item.pose.normal.z) > 0.1) return;

        string layout_error;
        editor::Item target = paired_target(input.item, input, input.related);
        CameraView layout = camera_layout(input.item, target, input.origin, input.content.style, layout_error);
        if (layout_error != "") {
            builder.reject_export(layout_error);
            return;
        }
        InstanceDraft@ base = builder.instance(
            "security_camera:" + camera_instance_resource(input.content.style, BASE_INSTANCE), input.target,
            input.origin.x, input.origin.y, input.origin.z);
        orient(base, editor::Vector(0, layout.base_yaw, 0));

        editor::Vector phase = phase_offset(input.item.pose);
        InstanceDraft@ yaw = builder.instance(
            "security_camera:" + camera_instance_resource(input.content.style, YAW_INSTANCE), input.target,
            layout.yaw_position.x - phase.x,
            layout.yaw_position.y - phase.y,
            layout.yaw_position.z - phase.z);
        orient(yaw, layout.yaw_angles);
        InstanceDraft@ pitch = builder.instance(
            "security_camera:" + camera_instance_resource(input.content.style, PITCH_INSTANCE), input.target,
            layout.pitch_position.x - phase.x,
            layout.pitch_position.y - phase.y,
            layout.pitch_position.z - phase.z);
        orient(pitch, layout.pitch_angles);
        export_camera_service(builder, input);
    }

    void append_camera_setter(EntityBuilder@ builder,
                              const editor::Vector &in origin, const string &in variable,
                              const string &in value, const string &in mode = "const",
                              const editor::Vector &in angles = editor::Vector()) {
        EntityDraft@ setter = builder.shared("setter:" + variable, "comp_scriptvar_setter", "",
            origin.x, origin.y, origin.z);
        setter.angles(angles.x, angles.y, angles.z);
        setter.keyvalue("target", "@camera");
        setter.keyvalue("variable", variable);
        setter.keyvalue("mode", mode);
        setter.keyvalue("const", value);
    }

    bool is_authoritative_camera(const array<CameraView> &in views, uint identity) {
        if (views.length() == 0) return false;
        uint lowest_identity = views[0].item.identity;
        for (uint index = 1; index < views.length(); ++index)
            if (views[index].item.identity < lowest_identity)
                lowest_identity = views[index].item.identity;
        return identity == lowest_identity;
    }

    void export_camera_service(EntityBuilder@ builder, const editor::ExportInput &in input) {
        bool unsupported_monitor;
        if (!has_packaged_monitor(input, unsupported_monitor) || unsupported_monitor) return;
        string error;
        array<CameraView> views;
        if (!camera_views(input, views, error)) return;
        if (views.length() > 0 ? input.item.child != "camera" ||
            !is_authoritative_camera(views, input.item.identity) : !is_authoritative_monitor(input)) return;
        // These coordinates place the monitor's idle transition view.
        double idle_coordinate = monitor_uses_cooperative_transition(input) ? -3000 : -2500;
        const editor::Vector idle_position(idle_coordinate, idle_coordinate, 0);
        const editor::Vector idle_angles(0, 90, 0);

        uint active_count = 0;
        int initial_index = -1;
        for (uint index = 0; index < views.length(); ++index) {
            if (!views[index].starts_enabled) continue;
            ++active_count;
            if (initial_index < 0) initial_index = int(index);
        }
        editor::Vector initial_position = initial_index < 0
            ? idle_position : views[initial_index].origin;
        editor::Vector initial_angles = initial_index < 0
            ? idle_angles : views[initial_index].angles;

        EntityDraft@ camera = builder.shared("monitor_camera_service", "point_camera", "@camera",
            initial_position.x, initial_position.y, initial_position.z);
        camera.angles(initial_angles.x, initial_angles.y, initial_angles.z);
        camera.keyvalue("spawnflags", "0");
        camera.keyvalue("fov", "" + CAMERA_FOV_DEGREES);
        camera.keyvalue("fogEnable", "0");
        if (views.length() == 0) return;
        camera.keyvalue("vscripts", resource::vscript_name("security_camera:monitor_camera_script"));
        camera.keyvalue("thinkfunction", "Think");

        const editor::Vector setter_origin = initial_position + editor::Vector(0, 0, -16);
        append_camera_setter(builder, setter_origin, "CAM_NUM", "" + views.length());
        append_camera_setter(builder, setter_origin, "CAM_ACTIVE_NUM", "" + active_count);
        append_camera_setter(builder, idle_position, "CAM_IDLE", "", "pos");
        for (uint index = 0; index < views.length(); ++index) {
            const CameraView view = views[index];
            string indexed = "[" + index + "]";
            append_camera_setter(builder, view.origin, "CAM_LOC" + indexed, "", "pos", view.angles);
            append_camera_setter(builder, view.origin, "CAM_ANGLES" + indexed, "", "ang", view.angles);
            append_camera_setter(builder, view.origin + editor::Vector(0, 0, 8),
                                 "CAM_ACTIVE" + indexed, view.starts_enabled ? "1" : "0");
        }
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.item.child != "camera" ||
            camera_instance_resource(input.content.style, BASE_INSTANCE) == "" ||
            input.incoming_channels.length() == 0) return;

        bool unsupported_monitor;
        if (!has_packaged_monitor(input, unsupported_monitor) || unsupported_monitor) return;
        array<CameraView> views;
        string error;
        if (!camera_views(input, views, error)) return;
        for (uint index = 0; index < views.length(); ++index) {
            if (views[index].item.identity != input.item.identity) continue;
            string camera_index = "" + index;
            if (standard_input_count(input) > 0) {
                builder.bind_input("CONNECTION_STANDARD", true, "@camera", "RunScriptCode",
                                   "CamEnable(" + camera_index + ")");
                builder.bind_input("CONNECTION_STANDARD", false, "@camera", "RunScriptCode",
                                   "CamDisable(" + camera_index + ")");
            }
            return;
        }
    }
}
