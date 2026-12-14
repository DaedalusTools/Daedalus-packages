namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) from "math";
    import double min(double first, double second) from "math";
    import double max(double first, double second) from "math";
    import double degrees_per_radian() from "math";
}

namespace neurotoxin {
    class CoverRectangle {
        int minimum_u = 0, minimum_v = 0, maximum_u = 0, maximum_v = 0;
        string kind, tile_size;
    }

    class CoverBounds {
        int minimum_u = 0, minimum_v = 0, maximum_u = 0, maximum_v = 0;
    }

    editor::FeaturePlan map_features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        if (input.item.child == "timer") {
            result.features = {"Deadly", "Neurotoxin", "NeurotoxinTimer"};
        } else if (input.item.child == "vent") {
            result.features = {"Deadly", "Neurotoxin", "NeurotoxinVent"};
        }
        return result;
    }

    editor::ContentQueries content_queries(const editor::ExportInput &in input) {
        editor::ContentQueries result;
        if (input.item.child == "timer") result.features = {"NeurotoxinVent"};
        return result;
    }

    editor::ProfileOptionQueries profile_queries(const editor::ExportInput &in input) {
        editor::ProfileOptionQueries result;
        if (input.item.child == "timer") result.timer_value_maps = {"BEE2_NEUROTOXIN:timervalue"};
        return result;
    }

    bool has_feature(const editor::ExportInput &in input, const string &in name) {
        for (uint index = 0; index < input.content.features.length(); ++index)
            if (input.content.features[index].name == name)
                return input.content.features[index].value == "1";
        return false;
    }

    bool parse_bounded_integer(const string &in text, int maximum, int &out value) {
        if (text.length() == 0) return false;
        int parsed = 0;
        for (uint index = 0; index < text.length(); ++index) {
            int digit = int(text[index]) - 48;
            if (digit < 0 || digit > 9 || parsed > (maximum - digit) / 10) return false;
            parsed = parsed * 10 + digit;
        }
        value = parsed;
        return true;
    }

    int configured_duration(const editor::ExportInput &in input, int delay, string &out diagnostic) {
        int duration = delay * 60;
        int matching_profiles = 0;
        for (uint index = 0; index < input.timer_value_maps.length(); ++index) {
            const editor::ProfileTimerValueMap profile = input.timer_value_maps[index];
            if (profile.key != "BEE2_NEUROTOXIN:timervalue") continue;
            ++matching_profiles;
            if (matching_profiles > 1) {
                diagnostic = "Clean neurotoxin TimerValue profile selection is invalid.";
                return -1;
            }
            if (!profile.is_configured) continue;
            if (!profile.is_map) {
                if (!parse_bounded_integer(profile.scalar_value, 1800, duration)) {
                    diagnostic = "Clean neurotoxin TimerValue must be an integer between 30 and 1800 seconds.";
                    return -1;
                }
                continue;
            }
            bool selected = false;
            for (uint value_index = 0; value_index < profile.values.length(); ++value_index) {
                const editor::ProfileTimerValue value = profile.values[value_index];
                if (value.timer != input.item.property("TimerDelay", "3")) continue;
                if (selected || !parse_bounded_integer(value.value, 1800, duration)) {
                    diagnostic = "Clean neurotoxin TimerValue must be an integer between 30 and 1800 seconds.";
                    return -1;
                }
                selected = true;
            }
        }
        if (duration < 30 || duration > 1800) {
            diagnostic = "Clean neurotoxin TimerValue must be between 30 and 1800 seconds.";
            return -1;
        }
        return duration;
    }

    bool has_only_standard_inputs(const editor::ExportInput &in input) {
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] != "CONNECTION_STANDARD") return false;
        return input.outgoing_channels.length() == 0;
    }

    // Mirrors CleanNeurotoxinTimerExport::build in src/items/neurotoxin/neurotoxin_export_registration.cpp.
    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        if (input.content.style != "BEE2_CLEAN") {
            result.diagnostic = "Neurotoxin package export supports the Clean style only.";
            return result;
        }
        if (input.item.child == "vent") {
            if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0)
                result.diagnostic = "Neurotoxin vent has no signal ports.";
            else
                append_collision(result, input);
            return result;
        }
        if (input.item.child != "timer") {
            result.diagnostic = "Unsupported neurotoxin item child.";
            return result;
        }
        if (!has_only_standard_inputs(input)) {
            result.diagnostic = "Clean neurotoxin accepts only standard input signals and has no outputs.";
            return result;
        }
        int delay = 0;
        if (!parse_bounded_integer(input.item.property("TimerDelay", "3"), 30, delay) || delay < 3) {
            result.diagnostic = "Clean neurotoxin TimerDelay must select a 3-to-30 minute source slot.";
            return result;
        }
        int duration = configured_duration(input, delay, result.diagnostic);
        if (duration < 0) return result;
        const string start_enabled = input.item.property("StartEnabled", "0");
        if (start_enabled != "0" && start_enabled != "1") {
            result.diagnostic = "Clean neurotoxin StartEnabled must be a boolean value.";
            return result;
        }
        if (!has_feature(input, "NeurotoxinVent")) {
            result.diagnostic = "Neurotoxin timer requires at least one Clean neurotoxin vent.";
            return result;
        }
        append_collision(result, input);
        return result;
    }

    editor::FinalTileQueries vent_overlay_queries(const editor::VolumeOverlayInput &in input) {
        return editor::FinalTileQueries();
    }

    editor::FloatPairRandomRequests vent_overlay_random_queries(const editor::VolumeOverlayInput &in input) {
        return editor::FloatPairRandomRequests();
    }

    // Matches vent_overlay() in src/items/neurotoxin/neurotoxin_export_registration.cpp:
    // the authored overlay is offset from the tile plane, not its supporting-side query.
    editor::VolumeOverlayPlan vent_overlay(const editor::VolumeOverlayInput &in input) {
        editor::VolumeOverlayPlan result;
        editor::Vector normal = input.item.pose.normal;
        editor::Vector forward = input.item.pose.forward;
        editor::Vector surface = (input.origin - normal * 64) * (1.0 / 128);
        editor::Vector half_extent = editor::Vector(
            1 - abs(normal.x), 1 - abs(normal.y), 1 - abs(normal.z)) * 0.5;
        editor::OverlayRegion region;
        region.minimum = surface - half_extent;
        region.maximum = surface + half_extent;
        editor::DetailedOverlay overlay;
        overlay.material = resource::material_name("neurotoxin.vent:overlay");
        overlay.origin = input.origin - normal * 56;
        overlay.normal = normal;
        overlay.basis_u = forward;
        overlay.basis_v = normal.cross(forward);
        overlay.uv = {
            editor::Vector(-64, -64, 0), editor::Vector(-64, 64, 0),
            editor::Vector(64, 64, 0), editor::Vector(64, -64, 0)
        };
        overlay.start_u = 0; overlay.end_u = 1;
        overlay.start_v = 1; overlay.end_v = 0;
        int axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        overlay.face = axis + (normal.x + normal.y + normal.z < 0 ? 3 : 0);
        overlay.regions.insertLast(region);
        result.overlays.insertLast(overlay);
        return result;
    }

    void orient(InstanceDraft@ instance, const editor::ExportInput &in input) {
        instance.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y),
                             int(input.item.pose.forward.z), int(input.item.pose.normal.x),
                             int(input.item.pose.normal.y), int(input.item.pose.normal.z));
    }

    void add_timer_relays(EntityBuilder@ builder, const editor::ExportInput &in input) {
        EntityDraft@ entrance = builder.create(
            "logic_relay", "@relay_spawn_on_entrance", input.origin.x, input.origin.y, input.origin.z);
        entrance.output("OnTrigger", input.target, "instance:cover_downdoor;Open", "", 0, -1);
        EntityDraft@ won = builder.create("logic_relay", "@map_won", input.origin.x, input.origin.y, input.origin.z);
        won.output("OnTrigger", input.target, "instance:manager;SetStateBFalse", "", 0, -1);
        won.output("OnTrigger", input.target, "instance:screen_door;Close", "", 0, -1);
    }

    void add_cover_control(EntityBuilder@ builder, const editor::ExportInput &in input, bool right) {
        editor::Vector local_origin = right ? editor::Vector(0, 128, -66) : editor::Vector(0, 0, -66);
        editor::Vector local_direction = right ? editor::Vector(0, 1, 0) : editor::Vector(0, -1, 0);
        editor::Vector world_direction = math::rotate_local(local_direction, input.item.pose);
        double horizontal = sqrt(world_direction.x * world_direction.x + world_direction.y * world_direction.y);
        double pitch = atan2(-world_direction.z, horizontal) * math::degrees_per_radian();
        double yaw = atan2(world_direction.y, world_direction.x) * math::degrees_per_radian();
        editor::Vector origin = input.origin + math::rotate_local(local_origin, input.item.pose);
        EntityDraft@ cover = builder.create(
            "func_movelinear", input.target + (right ? "-cover_r" : "-cover_l"),
            origin.x, origin.y, origin.z);
        cover.keyvalue("parentname", input.target + "-cover_downdoor");
        cover.keyvalue("movedir", "" + pitch + " " + yaw + " 0");
        cover.keyvalue("movedistance", "128");
        cover.keyvalue("speed", "150");
        cover.keyvalue("spawnflags", "0");
        cover.keyvalue("startposition", "0");
        cover.keyvalue("startsound", "World.PincerWallRevealDown");
        if (!right) cover.output("OnFullyOpen", input.target + "-screen_door", "Open", "", 0, -1);
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if ((input.item.child != "timer" && input.item.child != "vent") ||
            input.content.style != "BEE2_CLEAN") return;
        InstanceDraft@ primary = builder.instance(
            input.item.child == "timer" ? "neurotoxin:timer" : "neurotoxin:vent",
            input.target, input.origin.x, input.origin.y, input.origin.z);
        orient(primary, input);
        if (input.item.child == "vent") return;

        int delay = 0;
        string diagnostic;
        int duration = -1;
        if (parse_bounded_integer(input.item.property("TimerDelay", "3"), 30, delay) && delay >= 3)
            duration = configured_duration(input, delay, diagnostic);
        if (duration < 0 || !has_only_standard_inputs(input) || !has_feature(input, "NeurotoxinVent")) return;
        primary.fixup("$total_time", "" + duration);
        primary.fixup("$close_time", "" + (duration - 10));
        primary.fixup("$connectioncount", "" + input.incoming_channels.length());
        primary.fixup("$start_enabled", input.item.property("StartEnabled", "0") == "1" ? "1" : "0");
        InstanceDraft@ timer_case = builder.instance(
            "neurotoxin:timer_case", input.target, input.origin.x, input.origin.y, input.origin.z);
        orient(timer_case, input);
        add_cover_control(builder, input, false);
        add_cover_control(builder, input, true);
        add_timer_relays(builder, input);
        builder.shared_instance("clean_neurotoxin_globals", "neurotoxin:globals", "neuro", 0, 0, 0);

        int inputs = int(input.incoming_channels.length());
        string activate = input.item.property("StartEnabled", "0") == "1" ? "SetStateAFalse" : "SetStateATrue";
        string deactivate = input.item.property("StartEnabled", "0") == "1" ? "SetStateATrue" : "SetStateAFalse";
        if (inputs > 1) {
            string counter_target = "@daedalus_neurotoxin_input_" + input.target;
            EntityDraft@ counter = builder.create(
                "math_counter", counter_target, 0, 0, 0);
            counter.keyvalue("min", "0");
            counter.keyvalue("max", "" + inputs);
            counter.keyvalue("startvalue", "0");
            counter.output("OnHitMax", input.target, "instance:manager;" + activate, "", 0, -1);
            counter.output("OnChangedFromMax", input.target, "instance:manager;" + deactivate, "", 0, -1);
        }
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.item.child != "timer" || !has_only_standard_inputs(input)) return;
        bool starts_enabled = input.item.property("StartEnabled", "0") == "1";
        string active_input = starts_enabled ? "SetStateAFalse" : "SetStateATrue";
        string inactive_input = starts_enabled ? "SetStateATrue" : "SetStateAFalse";
        if (input.incoming_channels.length() > 1) {
            string counter_target = "@daedalus_neurotoxin_input_" + input.target;
            builder.bind_input("CONNECTION_STANDARD", true, counter_target, "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, counter_target, "Subtract", "1");
        } else {
            builder.bind_input("CONNECTION_STANDARD", true, input.target, "instance:manager;" + active_input);
            builder.bind_input("CONNECTION_STANDARD", false, input.target, "instance:manager;" + inactive_input);
        }
    }

    editor::Vector cover_position(const editor::ExportInput &in input, int panel, int u, int v) {
        const int offset_y = panel == 0 ? 0 : 128;
        return input.origin + math::rotate_local(editor::Vector(u, offset_y + v, -64), input.item.pose);
    }

    editor::FinalTileQueries export_tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        if (input.item.child != "timer") return result;
        for (int panel = 0; panel < 2; ++panel)
            for (int u = -48; u <= 48; u += 32)
                for (int v = -48; v <= 48; v += 32) {
                    editor::FinalTileProbe probe;
                    probe.position = cover_position(input, panel, u, v);
                    probe.normal = input.item.pose.normal;
                    result.probes.insertLast(probe);
                }
        return result;
    }

    int floor_div(int value, int divisor) {
        int quotient = value / divisor;
        return value % divisor < 0 ? quotient - 1 : quotient;
    }

    int rounded(double value) {
        return int(value < 0 ? value - 0.5 : value + 0.5);
    }

    double component(const editor::Vector &in value, int axis) {
        return axis == 0 ? value.x : axis == 1 ? value.y : value.z;
    }

    editor::Vector with_component(editor::Vector value, int axis, double coordinate) {
        if (axis == 0) value.x = coordinate;
        else if (axis == 1) value.y = coordinate;
        else value.z = coordinate;
        return value;
    }

    int tile_axis(const editor::Vector &in normal) {
        return normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
    }

    bool is_tile_kind(const string &in kind) {
        return kind == "white" || kind == "white_4x4" || kind == "black" ||
               kind == "black_4x4" || kind == "goo_side_white" || kind == "goo_side_black";
    }

    bool is_white(const string &in kind) {
        return kind == "white" || kind == "white_4x4" || kind == "goo_side_white";
    }

    string palette(const editor::Vector &in normal, bool white) {
        string face = normal.z > 0 ? "floor" : normal.z < 0 ? "ceiling" : "wall";
        return (white ? "white." : "black.") + face;
    }

    editor::Vector side_center(const editor::FinalTileTemplateSide &in side) {
        editor::Vector minimum = side.plane_points[0], maximum = minimum;
        for (uint index = 1; index < side.plane_points.length(); ++index) {
            editor::Vector point = side.plane_points[index];
            minimum = editor::Vector(math::min(minimum.x, point.x), math::min(minimum.y, point.y),
                                     math::min(minimum.z, point.z));
            maximum = editor::Vector(math::max(maximum.x, point.x), math::max(maximum.y, point.y),
                                     math::max(maximum.z, point.z));
        }
        return (minimum + maximum) * 0.5;
    }

    editor::Vector rotate_tile_template(const editor::Vector &in value, const editor::Vector &in normal) {
        if (normal.x > 0) return value;
        if (normal.x < 0) return editor::Vector(-value.x, -value.y, value.z);
        if (normal.y > 0) return editor::Vector(-value.y, value.x, value.z);
        if (normal.y < 0) return editor::Vector(value.y, -value.x, value.z);
        if (normal.z > 0) return editor::Vector(value.y, value.z, value.x);
        return editor::Vector(-value.z, -value.x, value.y);
    }

    double length(const editor::Vector &in value) {
        return sqrt(value.dot(value));
    }

    editor::Vector normalized(const editor::Vector &in value) {
        double magnitude = length(value);
        return magnitude == 0 ? editor::Vector() : value * (1.0 / magnitude);
    }

    editor::Vector rounded_direction(const editor::Vector &in value) {
        editor::Vector direction = normalized(value);
        return editor::Vector(rounded(direction.x), rounded(direction.y), rounded(direction.z));
    }

    int template_side(const editor::FinalTileTemplateGroup &in group, const editor::Vector &in normal, bool front) {
        int selected = -1;
        double selected_distance = front ? -1e30 : 1e30;
        for (uint index = 0; index < group.sides.length(); ++index) {
            editor::Vector center = rotate_tile_template(side_center(group.sides[index]), normal);
            double distance = center.dot(normal);
            if ((front && distance > selected_distance) || (!front && distance < selected_distance)) {
                selected_distance = distance;
                selected = int(index);
            }
        }
        return selected;
    }

    int edge_template_side(const editor::FinalTileTemplateGroup &in group, const editor::Vector &in normal,
                           int tangent_axis, int sign) {
        for (uint index = 0; index < group.sides.length(); ++index) {
            editor::Vector direction = rounded_direction(rotate_tile_template(side_center(group.sides[index]), normal));
            if (direction.dot(normal) == 0 && component(direction, tangent_axis) == sign) return int(index);
        }
        return -1;
    }

    void mod_axis(editor::FinalTileTextureAxis &inout axis, double offset, double period) {
        offset -= floor(offset / period) * period;
        axis.offset = offset;
    }

    void select_material(editor::FinalTileBrushSide &inout side, int kind,
                         const editor::Vector &in sample_position, const editor::Vector &in normal,
                         const string &in tile_palette = "", const string &in size = "") {
        if (kind == 1) side.material.kind = editor::FINAL_TILE_NORMAL_TILE_MATERIAL;
        else if (kind == 2) side.material.kind = editor::FINAL_TILE_PANEL_BACKING_MATERIAL;
        else side.material.kind = editor::FINAL_TILE_PANEL_EDGE_MATERIAL;
        side.material.sample_position = sample_position;
        if (kind == 1) {
            side.material.sample_normal = normal;
            side.material.palette = tile_palette;
            side.material.tile_size = size;
        }
    }

    void copy_rotated_side(const editor::FinalTileTemplateSide &in source, const editor::Vector &in normal,
                           editor::FinalTileBrushSide &out side) {
        for (uint index = 0; index < source.plane_points.length(); ++index)
            side.plane_points.insertLast(rotate_tile_template(source.plane_points[index], normal));
        side.u_axis = source.u_axis;
        side.v_axis = source.v_axis;
        side.u_axis.direction = rotate_tile_template(side.u_axis.direction, normal);
        side.v_axis.direction = rotate_tile_template(side.v_axis.direction, normal);
        side.rotation = source.rotation;
        side.lightmap_scale = source.lightmap_scale;
        side.smoothing_groups = source.smoothing_groups;
    }

    editor::Vector phase_offset(const editor::Pose &in pose) {
        return editor::Vector(pose.phase_x * 32, pose.phase_y * 32, pose.phase_z * 32);
    }

    void append_pattern_rectangle(array<CoverRectangle> &inout rectangles,
                                  array<string> &inout quarters,
                                  const CoverBounds &in bounds, const string &in tile_size) {
        string kind = quarters[bounds.minimum_u * 4 + bounds.minimum_v];
        if (kind == "void") return;
        for (int u = bounds.minimum_u; u < bounds.maximum_u; ++u)
            for (int v = bounds.minimum_v; v < bounds.maximum_v; ++v)
                if (quarters[u * 4 + v] != kind) return;
        for (int u = bounds.minimum_u; u < bounds.maximum_u; ++u)
            for (int v = bounds.minimum_v; v < bounds.maximum_v; ++v)
                quarters[u * 4 + v] = "void";
        CoverRectangle rectangle;
        rectangle.minimum_u = bounds.minimum_u;
        rectangle.minimum_v = bounds.minimum_v;
        rectangle.maximum_u = bounds.maximum_u;
        rectangle.maximum_v = bounds.maximum_v;
        rectangle.kind = kind;
        rectangle.tile_size = kind == "white_4x4" || kind == "black_4x4" ? "4x4" :
                              kind == "goo_side_white" || kind == "goo_side_black" ? "goo" : tile_size;
        rectangles.insertLast(rectangle);
    }

    // Matches make_normal_tile_pattern() in src/model/items/export/normal_tile_pattern.hpp.
    array<CoverRectangle> pattern_rectangles(array<string> &inout quarters, bool wall) {
        array<CoverRectangle> rectangles;
        CoverBounds bounds;
        bounds = CoverBounds();
        bounds.minimum_u = 0; bounds.minimum_v = 0; bounds.maximum_u = 4; bounds.maximum_v = 4;
        append_pattern_rectangle(rectangles, quarters, bounds, "1x1");
        if (wall) {
            for (int pattern = 0; pattern < 4; ++pattern) {
                bounds = CoverBounds();
                bounds.minimum_u = pattern == 1 ? 0 : pattern == 2 ? 2 : pattern == 3 ? 1 : 0;
                bounds.maximum_u = pattern == 1 ? 2 : pattern == 2 ? 4 : pattern == 3 ? 3 : 4;
                bounds.minimum_v = 0; bounds.maximum_v = 4;
                append_pattern_rectangle(rectangles, quarters, bounds, "2x1");
            }
        }
        array<CoverBounds> preferred;
        CoverBounds candidate;
        candidate.minimum_u = 0; candidate.minimum_v = 0; candidate.maximum_u = 2; candidate.maximum_v = 4;
        preferred.insertLast(candidate);
        candidate = CoverBounds(); candidate.minimum_u = 0; candidate.minimum_v = 0; candidate.maximum_u = 4; candidate.maximum_v = 2;
        preferred.insertLast(candidate);
        candidate = CoverBounds(); candidate.minimum_u = 0; candidate.minimum_v = 2; candidate.maximum_u = 4; candidate.maximum_v = 4;
        preferred.insertLast(candidate);
        candidate = CoverBounds(); candidate.minimum_u = 2; candidate.minimum_v = 0; candidate.maximum_u = 4; candidate.maximum_v = 4;
        preferred.insertLast(candidate);
        candidate = CoverBounds(); candidate.minimum_u = 1; candidate.minimum_v = 0; candidate.maximum_u = 3; candidate.maximum_v = 4;
        preferred.insertLast(candidate);
        candidate = CoverBounds(); candidate.minimum_u = 0; candidate.minimum_v = 1; candidate.maximum_u = 4; candidate.maximum_v = 3;
        preferred.insertLast(candidate);
        for (int index = 0; index < 4; ++index) {
            int minimum_u = (index % 2) * 2, minimum_v = (index / 2) * 2;
            candidate = CoverBounds(); candidate.minimum_u = minimum_u; candidate.minimum_v = minimum_v;
            candidate.maximum_u = minimum_u + 2; candidate.maximum_v = minimum_v + 2;
            preferred.insertLast(candidate);
        }
        candidate = CoverBounds(); candidate.minimum_u = 0; candidate.minimum_v = 1; candidate.maximum_u = 4; candidate.maximum_v = 3;
        preferred.insertLast(candidate);
        candidate = CoverBounds(); candidate.minimum_u = 1; candidate.minimum_v = 1; candidate.maximum_u = 3; candidate.maximum_v = 3;
        preferred.insertLast(candidate);
        candidate = CoverBounds(); candidate.minimum_u = 1; candidate.minimum_v = 0; candidate.maximum_u = 3; candidate.maximum_v = 2;
        preferred.insertLast(candidate);
        candidate = CoverBounds(); candidate.minimum_u = 1; candidate.minimum_v = 2; candidate.maximum_u = 3; candidate.maximum_v = 4;
        preferred.insertLast(candidate);
        candidate = CoverBounds(); candidate.minimum_u = 0; candidate.minimum_v = 1; candidate.maximum_u = 2; candidate.maximum_v = 3;
        preferred.insertLast(candidate);
        candidate = CoverBounds(); candidate.minimum_u = 2; candidate.minimum_v = 1; candidate.maximum_u = 4; candidate.maximum_v = 3;
        preferred.insertLast(candidate);
        for (uint index = 0; index < preferred.length(); ++index)
            append_pattern_rectangle(rectangles, quarters, preferred[index], "2x2");

        array<CoverBounds> strips;
        for (int position = 0; position < 4; ++position) {
            CoverBounds strip;
            strip.minimum_u = position; strip.minimum_v = 0; strip.maximum_u = position + 1; strip.maximum_v = 4;
            strips.insertLast(strip);
            strip = CoverBounds(); strip.minimum_u = 0; strip.minimum_v = position; strip.maximum_u = 4; strip.maximum_v = position + 1;
            strips.insertLast(strip);
            strip = CoverBounds(); strip.minimum_u = position; strip.minimum_v = 2; strip.maximum_u = position + 1; strip.maximum_v = 4;
            strips.insertLast(strip);
            strip = CoverBounds(); strip.minimum_u = 2; strip.minimum_v = position; strip.maximum_u = 4; strip.maximum_v = position + 1;
            strips.insertLast(strip);
            strip = CoverBounds(); strip.minimum_u = position; strip.minimum_v = 0; strip.maximum_u = position + 1; strip.maximum_v = 2;
            strips.insertLast(strip);
            strip = CoverBounds(); strip.minimum_u = 0; strip.minimum_v = position; strip.maximum_u = 2; strip.maximum_v = position + 1;
            strips.insertLast(strip);
            strip = CoverBounds(); strip.minimum_u = position; strip.minimum_v = 1; strip.maximum_u = position + 1; strip.maximum_v = 3;
            strips.insertLast(strip);
            strip = CoverBounds(); strip.minimum_u = 1; strip.minimum_v = position; strip.maximum_u = 3; strip.maximum_v = position + 1;
            strips.insertLast(strip);
        }
        for (uint index = 1; index < strips.length(); ++index) {
            CoverBounds value = strips[index];
            int cursor = int(index) - 1;
            while (cursor >= 0) {
                CoverBounds previous = strips[cursor];
                bool before = previous.minimum_u < value.minimum_u ||
                    (previous.minimum_u == value.minimum_u && previous.minimum_v < value.minimum_v) ||
                    (previous.minimum_u == value.minimum_u && previous.minimum_v == value.minimum_v &&
                     (previous.maximum_u > value.maximum_u ||
                      (previous.maximum_u == value.maximum_u && previous.maximum_v >= value.maximum_v)));
                if (before) break;
                strips[cursor + 1] = previous;
                --cursor;
            }
            strips[cursor + 1] = value;
        }
        for (uint index = 0; index < strips.length(); ++index)
            append_pattern_rectangle(rectangles, quarters, strips[index], "4x4");
        for (int u = 0; u < 4; ++u)
            for (int v = 0; v < 4; ++v) {
                bounds = CoverBounds(); bounds.minimum_u = u; bounds.minimum_v = v;
                bounds.maximum_u = u + 1; bounds.maximum_v = v + 1;
                append_pattern_rectangle(rectangles, quarters, bounds, "4x4");
            }
        return rectangles;
    }

    // Rebuilds the authored controls from moving_covers::resolve() and make_normal_tile_brush().
    void append_rectangle(editor::FinalTileEdits &inout result, const editor::FinalTileInput &in input,
                          const editor::FinalTileTemplateGroup &in flat, const editor::FinalTileTemplateGroup &in bevel,
                          const array<string> &in quarters, int panel, int source_u, int source_v,
                          int minimum_u, int minimum_v, int maximum_u, int maximum_v,
                          const string &in kind, const string &in size, int normal_axis, int first_axis,
                          int second_axis) {
        editor::Vector normal = input.item.pose.normal;
        editor::Vector center = input.origin - normal * 64;
        center = with_component(center, first_axis, source_u * 128 + (minimum_u + maximum_u) * 16);
        center = with_component(center, second_axis, source_v * 128 + (minimum_v + maximum_v) * 16);
        double width = (maximum_u - minimum_u) * 32;
        double height = (maximum_v - minimum_v) * 32;
        editor::Vector final_center = center + phase_offset(input.item.pose);
        array<bool> beveled(4, false);
        for (int v = minimum_v; v < maximum_v; ++v) {
            if (minimum_u == 0 || quarters[(minimum_u - 1) * 4 + v] == "void") beveled[0] = true;
            if (maximum_u == 4 || quarters[maximum_u * 4 + v] == "void") beveled[1] = true;
        }
        for (int u = minimum_u; u < maximum_u; ++u) {
            if (minimum_v == 0 || quarters[u * 4 + minimum_v - 1] == "void") beveled[2] = true;
            if (maximum_v == 4 || quarters[u * 4 + maximum_v] == "void") beveled[3] = true;
        }
        int bevel_bits = (beveled[0] ? 2 : 0) | (beveled[1] ? 1 : 0) |
                         (beveled[2] ? 4 : 0) | (beveled[3] ? 8 : 0);
        editor::FinalTileBrush brush;
        brush.destination = editor::FINAL_TILE_ENTITY_BRUSH;
        brush.entity_target = input.target + (panel == 0 ? "-cover_l" : "-cover_r");
        brush.collision_contents = 1;
        int front_index = template_side(flat, normal, true);
        int back_index = template_side(flat, normal, false);
        if (front_index < 0 || back_index < 0 || front_index == back_index) return;

        editor::FinalTileBrushSide front;
        copy_rotated_side(flat.sides[front_index], normal, front);
        editor::Vector front_shift = center - normal * 2;
        for (uint point = 0; point < front.plane_points.length(); ++point)
            front.plane_points[point] = front.plane_points[point] + front_shift;
        front.u_axis.offset -= front.u_axis.direction.dot(front_shift) / front.u_axis.scale;
        front.v_axis.offset -= front.v_axis.direction.dot(front_shift) / front.v_axis.scale;
        editor::Vector block_min(
            floor(final_center.x / 128) * 128, floor(final_center.y / 128) * 128, floor(final_center.z / 128) * 128);
        int tangent_u = normal_axis == 0 ? 1 : 0;
        int tangent_v = normal_axis == 2 ? 1 : 2;
        if (normal_axis == 1) tangent_v = 2;
        mod_axis(front.u_axis, 4 * (component(block_min, tangent_u) -
                   (component(final_center, tangent_u) - width / 2)), 512);
        mod_axis(front.v_axis, 4 * (component(block_min, tangent_v) -
                   (component(final_center, tangent_v) - height / 2)), 512);
        select_material(front, 1, center, normal, palette(normal, is_white(kind)), size);
        front.is_editable_tile = true;
        front.tile_surface_kind = kind == "white" ? editor::FINAL_TILE_WHITE :
            kind == "black" ? editor::FINAL_TILE_BLACK :
            kind == "white_4x4" ? editor::FINAL_TILE_WHITE_4X4 :
            kind == "black_4x4" ? editor::FINAL_TILE_BLACK_4X4 :
            kind == "goo_side_white" ? editor::FINAL_TILE_WHITE_GOO_SIDE :
            editor::FINAL_TILE_BLACK_GOO_SIDE;
        brush.sides.insertLast(front);

        editor::FinalTileBrushSide back;
        copy_rotated_side(flat.sides[back_index], normal, back);
        back.u_axis.offset = 0;
        back.v_axis.offset = 0;
        back.u_axis.scale = (beveled[0] && beveled[1] ? 120.0 : beveled[0] || beveled[1] ? 124.0 : 128.0) / 512.0;
        back.v_axis.scale = (beveled[2] && beveled[3] ? 120.0 : beveled[2] || beveled[3] ? 124.0 : 128.0) / 512.0;
        editor::Vector back_shift = center - normal * 4;
        back_shift = with_component(back_shift, tangent_u, component(back_shift, tangent_u) +
                                     (beveled[0] ? 4 : 0) - 64);
        back_shift = with_component(back_shift, tangent_v, component(back_shift, tangent_v) +
                                     (beveled[2] ? 4 : 0) - 64);
        for (uint point = 0; point < back.plane_points.length(); ++point)
            back.plane_points[point] = back.plane_points[point] + normal * 2 + back_shift;
        editor::Vector back_translation = normal * 2 + back_shift + phase_offset(input.item.pose);
        back.u_axis.offset -= back.u_axis.direction.dot(back_translation) / back.u_axis.scale;
        back.v_axis.offset -= back.v_axis.direction.dot(back_translation) / back.v_axis.scale;
        mod_axis(back.u_axis, back.u_axis.offset, 512);
        mod_axis(back.v_axis, back.v_axis.offset, 512);
        select_material(back, 2, center, normal);
        brush.sides.insertLast(back);

        array<int> edge_bits = {2, 1, 4, 8};
        array<int> edge_axes = {tangent_u, tangent_u, tangent_v, tangent_v};
        array<int> edge_signs = {-1, 1, -1, 1};
        array<double> extents = {-width / 2, width / 2, -height / 2, height / 2};
        string thickness = "norm";
        for (int edge_index = 0; edge_index < 4; ++edge_index) {
            bool is_beveled = (bevel_bits & edge_bits[edge_index]) != 0;
            string group_id = (is_beveled ? "bevel_" : "flat_") + thickness;
            editor::FinalTileTemplateGroup edge_group;
            if (group_id == "bevel_norm") edge_group = bevel;
            else edge_group = flat;
            int edge_index_in_group = edge_template_side(
                edge_group, normal, edge_axes[edge_index], edge_signs[edge_index]);
            if (edge_index_in_group < 0) return;
            editor::FinalTileBrushSide edge;
            copy_rotated_side(edge_group.sides[edge_index_in_group], normal, edge);
            editor::Vector edge_direction = rounded_direction(
                rotate_tile_template(side_center(edge_group.sides[edge_index_in_group]), normal));
            editor::Vector edge_shift = edge_direction * -16 - normal * 2;
            for (uint point = 0; point < edge.plane_points.length(); ++point)
                edge.plane_points[point] = edge.plane_points[point] + edge_shift + center +
                    editor::Vector(edge_axes[edge_index] == 0 ? extents[edge_index] : 0,
                                   edge_axes[edge_index] == 1 ? extents[edge_index] : 0,
                                   edge_axes[edge_index] == 2 ? extents[edge_index] : 0);
            editor::Vector translation = edge_shift + center;
            translation = with_component(translation, edge_axes[edge_index],
                                         component(translation, edge_axes[edge_index]) + extents[edge_index]);
            translation = translation + phase_offset(input.item.pose);
            edge.u_axis.offset -= edge.u_axis.direction.dot(translation) / edge.u_axis.scale;
            edge.v_axis.offset -= edge.v_axis.direction.dot(translation) / edge.v_axis.scale;
            mod_axis(edge.u_axis, edge.u_axis.offset, 512);
            edge.v_axis.offset = 0;
            select_material(edge, 3, center, normal);
            brush.sides.insertLast(edge);
        }
        for (uint side_index = 0; side_index < brush.sides.length(); ++side_index)
            for (uint point = 0; point < brush.sides[side_index].plane_points.length(); ++point)
                brush.sides[side_index].plane_points[point] =
                    brush.sides[side_index].plane_points[point] - phase_offset(input.item.pose);
        result.geometry_edits[0].added_brushes.insertLast(brush);

        editor::SurfaceClaim claim;
        claim.axis = normal_axis;
        claim.minimum = center;
        claim.maximum = center;
        claim.minimum = with_component(claim.minimum, tangent_u, component(center, tangent_u) - width / 2);
        claim.maximum = with_component(claim.maximum, tangent_u, component(center, tangent_u) + width / 2);
        claim.minimum = with_component(claim.minimum, tangent_v, component(center, tangent_v) - height / 2);
        claim.maximum = with_component(claim.maximum, tangent_v, component(center, tangent_v) + height / 2);
        result.claims.insertLast(claim);
    }

    editor::FinalTileEdits finish_tile_queries(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (input.item.child != "timer") return result;
        if (input.tiles.length() != 32 || !input.has_tiling_template ||
            input.tiling_template_groups.length() == 0) {
            result.diagnostic = "Neurotoxin covers require two complete panels and selected tiling geometry.";
            return result;
        }
        if (input.item.pose.phase_x < 0 || input.item.pose.phase_x >= 4 ||
            input.item.pose.phase_y < 0 || input.item.pose.phase_y >= 4 ||
            input.item.pose.phase_z < 0 || input.item.pose.phase_z >= 4) {
            result.diagnostic = "Neurotoxin covers require canonical grid phase.";
            return result;
        }
        int normal_axis = tile_axis(input.item.pose.normal);
        int first_axis = normal_axis == 0 ? 1 : 0;
        int second_axis = normal_axis == 2 ? 1 : 2;
        editor::FinalTileTemplateGroup flat, bevel;
        bool has_flat = false, has_bevel = false;
        for (uint index = 0; index < input.tiling_template_groups.length(); ++index) {
            if (input.tiling_template_groups[index].id == "flat_norm") {
                flat = input.tiling_template_groups[index];
                has_flat = true;
            }
        }
        if (!has_flat || flat.sides.length() != 6) {
            result.diagnostic = "Neurotoxin covers require the selected flat Normal tiling group.";
            return result;
        }
        for (uint index = 0; index < input.tiling_template_groups.length(); ++index)
            if (input.tiling_template_groups[index].id == "bevel_norm") {
                bevel = input.tiling_template_groups[index];
                has_bevel = true;
            }
        if (!has_bevel || bevel.sides.length() != 6) {
            result.diagnostic = "Neurotoxin covers require the selected bevel Normal tiling group.";
            return result;
        }
        editor::FinalTileGeometryEdit geometry;
        result.geometry_edits.insertLast(geometry);
        for (int panel = 0; panel < 2; ++panel) {
            array<string> source_quarters(16, "void");
            int source_u = 0, source_v = 0;
            array<bool> occupied(16, false);
            for (uint tile_index = uint(panel * 16); tile_index < uint((panel + 1) * 16); ++tile_index) {
                    const editor::FinalTileFact tile = input.tiles[tile_index];
                    if (!tile.presence_is_resolved || !is_tile_kind(tile.kind) || tile.faces.length() == 0) {
                        result.diagnostic = "Neurotoxin cover requires resolved selected mounting tile geometry.";
                        return result;
                    }
                    double lattice_u = (component(tile.position, first_axis) - 16) / 32;
                    double lattice_v = (component(tile.position, second_axis) - 16) / 32;
                    if (abs(lattice_u - rounded(lattice_u)) > 1e-6 || abs(lattice_v - rounded(lattice_v)) > 1e-6) {
                        result.diagnostic = "Neurotoxin cover probes must select source tile quarters.";
                        return result;
                    }
                    int global_u = rounded(lattice_u), global_v = rounded(lattice_v);
                    int tile_source_u = floor_div(global_u, 4), tile_source_v = floor_div(global_v, 4);
                    if (tile_index == uint(panel * 16)) {
                        source_u = tile_source_u; source_v = tile_source_v;
                    }
                    if (tile_source_u != source_u || tile_source_v != source_v) {
                        result.diagnostic = "Neurotoxin cover panels must fit within one source tile cell.";
                        return result;
                    }
                    int quarter_u = global_u - source_u * 4, quarter_v = global_v - source_v * 4;
                    int quarter_index = quarter_u * 4 + quarter_v;
                    if (occupied[quarter_index]) {
                        result.diagnostic = "Neurotoxin cover probes must uniquely select all source tile quarters.";
                        return result;
                    }
                    occupied[quarter_index] = true;
                    source_quarters[quarter_index] = tile.kind;
                    for (uint face_index = 0; face_index < tile.faces.length(); ++face_index) {
                        const editor::FinalTileFace face = tile.faces[face_index];
                        if (face.is_terrain || face.owner != uint(input.item.identity)) {
                            result.diagnostic = "Neurotoxin covers require family-owned native tile faces.";
                            return result;
                        }
                        bool known = false;
                        for (uint removed = 0; removed < result.geometry_edits[0].removed_source_brushes.length(); ++removed)
                            if (result.geometry_edits[0].removed_source_brushes[removed].brush == face.brush)
                                known = true;
                        if (!known) {
                            editor::FinalTileSourceBrush source;
                            source.owner = face.owner;
                            source.brush = face.brush;
                            result.geometry_edits[0].removed_source_brushes.insertLast(source);
                        }
                    }
            }
            for (uint index = 0; index < occupied.length(); ++index)
                if (!occupied[index]) {
                    result.diagnostic = "Neurotoxin cover queries must cover all source tile quarters.";
                    return result;
                }
            array<string> pattern_source = source_quarters;
            array<CoverRectangle> rectangles = pattern_rectangles(pattern_source, input.item.pose.normal.z == 0);
            for (uint index = 0; index < rectangles.length(); ++index) {
                CoverRectangle rectangle = rectangles[index];
                append_rectangle(result, input, flat, bevel, source_quarters, panel, source_u, source_v,
                                 rectangle.minimum_u, rectangle.minimum_v,
                                 rectangle.maximum_u, rectangle.maximum_v, rectangle.kind, rectangle.tile_size,
                                 normal_axis, first_axis, second_axis);
            }
        }
        return result;
    }
}
