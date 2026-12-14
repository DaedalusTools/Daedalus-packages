namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) from "math";
}

namespace light_bridge {
    editor::ProfileOptionQueries profile_queries(const editor::ExportInput &in input) {
        editor::ProfileOptionQueries result;
        result.keys = {"VALVE_TEST_ELEM:useplacementhelpers"};
        return result;
    }

    string helper_option(const editor::ExportInput &in input) {
        for (uint index = 0; index < input.options.length(); ++index)
            if (input.options[index].name == "VALVE_TEST_ELEM:useplacementhelpers")
                return input.options[index].value;
        return "";
    }

    bool quarter_center(double position) {
        double cell_center = floor(position / 128) * 128 + 64;
        double quarter = round((position - cell_center + 48) * 1000000) / 1000000 / 32;
        return quarter == floor(quarter);
    }

    void offset_tiles(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        // valve/test_elements/items/bridge.cfg: offsetDist != 0, SetTiles Offset 0 48 0 and four "4" rows.
        editor::Vector phase(input.item.pose.phase_x * 32, input.item.pose.phase_y * 32, input.item.pose.phase_z * 32);
        editor::Vector final_origin = input.origin + phase;
        if (final_origin.x == floor(final_origin.x / 128) * 128 + 64 &&
            final_origin.y == floor(final_origin.y / 128) * 128 + 64 &&
            final_origin.z == floor(final_origin.z / 128) * 128 + 64)
            return;
        editor::TilePatternPatch patch;
        patch.normal = input.item.pose.normal;
        patch.pattern = "4x4";
        bool has_bounds = false;
        for (int row = 0; row < 4; ++row) {
            editor::Vector center =
                input.origin + math::rotate_local(editor::Vector(0, 48 - row * 32, -64), input.item.pose);
            editor::Vector final_center = center + phase;
            if ((patch.normal.x == 0 && !quarter_center(final_center.x)) ||
                (patch.normal.y == 0 && !quarter_center(final_center.y)) ||
                (patch.normal.z == 0 && !quarter_center(final_center.z)))
                return;
            for (int x = -16; x <= 16; x += 32)
                for (int y = -16; y <= 16; y += 32) {
                    editor::Vector corner = center + math::rotate_local(editor::Vector(x, y, 0), input.item.pose);
                    if (!has_bounds) {
                        patch.minimum = patch.maximum = corner;
                        has_bounds = true;
                    } else {
                        patch.minimum = editor::Vector(patch.minimum.x < corner.x ? patch.minimum.x : corner.x,
                                                       patch.minimum.y < corner.y ? patch.minimum.y : corner.y,
                                                       patch.minimum.z < corner.z ? patch.minimum.z : corner.z);
                        patch.maximum = editor::Vector(patch.maximum.x > corner.x ? patch.maximum.x : corner.x,
                                                       patch.maximum.y > corner.y ? patch.maximum.y : corner.y,
                                                       patch.maximum.z > corner.z ? patch.maximum.z : corner.z);
                    }
                }
        }
        result.tile_patches.insertLast(patch);
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        if (helper_option(input) != "0" && helper_option(input) != "1") {
            result.diagnostic = "VALVE_TEST_ELEM:useplacementhelpers requires a saved scalar boolean.";
            return result;
        }
        string start = input.item.property("StartEnabled", "1");
        if (start != "0" && start != "1") {
            result.diagnostic = "Light bridge StartEnabled must be zero or one.";
            return result;
        }
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] != "CONNECTION_STANDARD") {
                result.diagnostic = "Light bridge accepts only standard input signals.";
                return result;
            }
        if (input.outgoing_channels.length() != 0) {
            result.diagnostic = "Light bridge has no outgoing signal.";
            return result;
        }
        if (input.item.render_angles != editor::Vector()) {
            result.diagnostic = "Light bridge requires a cardinal mounted orientation.";
            return result;
        }
        if (input.occupied_voxels.length() == 0)
            result.required_evidence.insertLast("Light bridge requires its visible projected field occupancy.");
        else {
            // Emit the mount voxel before the contiguous field voxels.
            if (input.occupied_voxels.length() < 2) {
                result.diagnostic = "Light bridge requires its mounting record then ordered field cells.";
                return result;
            }
            for (uint index = 0; index < input.occupied_voxels.length(); ++index) {
                editor::OccupancyFact voxel = input.occupied_voxels[index];
                editor::Vector expected = input.item.pose.cell + input.item.pose.normal * (index == 0 ? 0 : index - 1);
                if (voxel.embedded || voxel.anchor != (index == 0) || voxel.position != expected) {
                    result.diagnostic = "Light bridge requires its mounting record then ordered field cells.";
                    return result;
                }
            }
        }
        if (input.incoming_channels.length() != 0 && !input.has_routed_endpoints)
            result.required_evidence.insertLast("Light bridge requires antline routing.");

        // editoritems OccupiedVoxels Surface normal +Z; editoritems.py::generate_collisions makes this plane.
        editor::CollisionSource reservation;
        reservation.origin = input.origin;
        reservation.forward = input.item.pose.forward;
        reservation.normal = input.item.pose.normal;
        editor::CollisionShape mount;
        mount.minimum = editor::Vector(-64, -64, -64);
        mount.maximum = editor::Vector(64, 64, -64);
        mount.contents = 253;
        mount.tag = "generated";
        reservation.shapes.insertLast(mount);
        result.collision_sources.insertLast(reservation);
        result.known_collision_reservation_contents = 511;
        offset_tiles(result, input);
        result.required_resources = {
            resource::engine_path("light_bridge.emitter:wall_emitter_model"), resource::engine_path("light_bridge.emitter:wall_emitter_vertices"),
            resource::engine_path("light_bridge.emitter:wall_emitter_mesh"), resource::engine_path("light_bridge.emitter:wall_emitter_legacy_mesh"), resource::engine_path("light_bridge.emitter:wall_emitter_physics"),
            resource::engine_path("light_bridge.emitter:wall_emitter_material"), resource::engine_path("light_bridge.emitter:wall_emitter_texture"),
            resource::engine_path("light_bridge.emitter:wall_emitter_destroyed_material"), resource::engine_path("light_bridge.emitter:wall_emitter_destroyed_texture"),
            resource::engine_path("light_bridge.emitter:projected_wall_particles"), resource::engine_path("light_bridge.emitter:glow_material"),
            resource::engine_path("light_bridge.emitter:glow_texture"), resource::engine_path("light_bridge.emitter:visual_effect_sounds"),
            resource::engine_path("light_bridge.emitter:bridge_glow_sound"), resource::engine_path("light_bridge.emitter:music_sounds"), resource::engine_path("light_bridge.emitter:null_sound"),
            resource::engine_path("light_bridge.emitter:music_dlc2_sounds"), resource::engine_path("light_bridge.emitter:bridge_outro_sound")
        };
        return result;
    }

    string counter_target(const editor::ExportInput &in input) {
        return "@daedalus_light_bridge_counter_" + input.item.identity;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        InstanceDraft@ body = builder.instance("light_bridge.emitter:body", input.target,
                                                input.origin.x, input.origin.y, input.origin.z);
        body.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y), int(input.item.pose.forward.z),
                         int(input.item.pose.normal.x), int(input.item.pose.normal.y), int(input.item.pose.normal.z));
        body.fixup("$connectioncount", "" + input.incoming_channels.length());
        body.fixup("$start_enabled", input.item.property("StartEnabled", "1"));
        body.input_port("bridge", "Enable");
        body.input_port("bridge", "Disable");
        bool starts_enabled = input.item.property("StartEnabled", "1") == "1";
        if (input.incoming_channels.length() > 1) {
            EntityDraft@ counter = builder.create("math_counter", counter_target(input),
                                                    input.origin.x, input.origin.y, input.origin.z);
            counter.keyvalue("min", "0");
            counter.keyvalue("max", "" + input.incoming_channels.length());
            counter.keyvalue("startvalue", "0");
            counter.keyvalue("StartDisabled", "0");
            counter.output("OnHitMax", input.target, "instance:bridge;" + (starts_enabled ? "Disable" : "Enable"),
                           "", 0, -1);
            counter.output("OnChangedFromMax", input.target, "instance:bridge;" + (starts_enabled ? "Enable" : "Disable"),
                           "", 0, -1);
        }
        if (!starts_enabled) {
            EntityDraft@ precache = builder.shared("impact_precache", "info_particle_system", "", 0, 0, 0);
            precache.keyvalue("effect_name", "projected_wall_impact");
            precache.keyvalue("start_active", "0");
        }
        if (helper_option(input) == "0") {
            EntityDraft@ setter = builder.shared("disable_placement_helpers", "comp_kv_setter", "", 0, 0, -32);
            setter.angles(0, 0, 0);
            setter.keyvalue("conv_ang", "0");
            setter.keyvalue("ctrl_type", "0");
            setter.keyvalue("ctrl_value", "1");
            setter.keyvalue("invert", "0");
            setter.keyvalue("kv_name", "DisableHelper");
            setter.keyvalue("kv_value_global", "1");
            setter.keyvalue("kv_value_mode", "global");
            setter.keyvalue("mode", "kv");
            setter.keyvalue("rotate", "0");
            setter.keyvalue("target", "prop_wall_projector");
        }
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.incoming_channels.length() == 0)
            return;
        if (input.incoming_channels.length() > 1) {
            builder.bind_input("CONNECTION_STANDARD", true, counter_target(input), "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, counter_target(input), "Subtract", "1");
        } else {
            bool starts_enabled = input.item.property("StartEnabled", "1") == "1";
            builder.bind_input("CONNECTION_STANDARD", true, input.target,
                               "instance:bridge;" + (starts_enabled ? "Disable" : "Enable"));
            builder.bind_input("CONNECTION_STANDARD", false, input.target,
                               "instance:bridge;" + (starts_enabled ? "Enable" : "Disable"));
        }
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        result.features = {"Bridge", "HardLight"};
        return result;
    }
}
