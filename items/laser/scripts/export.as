namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) from "math";
    import editor::Vector minimum(const editor::Vector &in first, const editor::Vector &in second) from "math";
    import editor::Vector maximum(const editor::Vector &in first, const editor::Vector &in second) from "math";
    import double radians_per_degree() from "math";
}

namespace laser {
    bool is_axis(const editor::Vector &in value) {
        int nonzero = 0;
        if (value.x != 0) { if (value.x != 1 && value.x != -1) return false; ++nonzero; }
        if (value.y != 0) { if (value.y != 1 && value.y != -1) return false; ++nonzero; }
        if (value.z != 0) { if (value.z != 1 && value.z != -1) return false; ++nonzero; }
        return nonzero == 1;
    }

    editor::Vector lateral(const editor::Vector &in forward, const editor::Vector &in normal) {
        return normal.cross(forward);
    }

    editor::Vector rotated_forward(const editor::Pose &in pose, int yaw) {
        editor::Vector side = lateral(pose.forward, pose.normal);
        if (yaw == 90) return side;
        if (yaw == 180) return pose.forward * -1;
        if (yaw == 270) return side * -1;
        return pose.forward;
    }

    int emitter_orientation(const editor::ExportInput &in input) {
        return orientation_index(input.item.property("EmitterOrientation", "default"));
    }

    int model_yaw(int subtype) {
        const array<int> yaws = {0, 180, 90, 0, 270};
        return subtype >= 0 && subtype < int(yaws.length()) ? yaws[subtype] : 0;
    }

    bool is_offset_model(bool offset, int subtype) {
        return offset && subtype != 0;
    }

    editor::Vector body_origin(const editor::ExportInput &in input, bool offset) {
        return offset ? input.origin + input.item.pose.forward * -32 : input.origin;
    }

    editor::Region recess_cavity(const editor::ExportInput &in input, bool offset, double depth) {
        editor::Vector normal = input.item.pose.normal;
        editor::Vector forward = input.item.pose.forward;
        editor::Vector center = body_origin(input, offset) - normal * (64 + depth * 0.5);
        editor::Vector diagonal = forward * 32 + lateral(forward, normal) * 32 + normal * (depth * 0.5);
        editor::Region cavity;
        cavity.minimum = math::minimum(center - diagonal, center + diagonal);
        cavity.maximum = math::maximum(center - diagonal, center + diagonal);
        return cavity;
    }

    void add_recess_lining(editor::ExportPlan &inout result, const editor::Vector &in center,
                           const editor::Vector &in forward, const editor::Vector &in normal,
                           double depth, double negative_forward_inset) {
        // Line inside the authored shell so corner terrain stays sealed.
        editor::Vector middle = center - normal * (depth * 0.5);
        array<editor::Vector> sides = {forward, forward * -1, lateral(forward, normal),
                                       lateral(forward, normal) * -1};
        for (uint index = 0; index < sides.length(); ++index) {
            editor::SurfaceSlab slab;
            // Offset instances have a thicker authored side at local -X.
            double inset = index == 1 ? negative_forward_inset : 31;
            slab.center = middle + sides[index] * inset;
            slab.forward = normal;
            slab.normal = sides[index] * -1;
            slab.half_width = 32;
            slab.half_height = depth * 0.5;
            slab.depth = 1;
            slab.material = resource::material_name("laser:black_noportal_nofog");
            result.slabs.insertLast(slab);
        }
        editor::SurfaceSlab back;
        back.center = center - normal * (depth - 1);
        back.forward = forward;
        back.normal = normal;
        back.half_width = 32;
        back.half_height = 32;
        back.depth = 1;
        back.material = resource::material_name("laser:black_noportal_nofog");
        result.slabs.insertLast(back);
    }

    editor::Vector light_origin(const editor::ExportInput &in input, bool offset, int subtype) {
        editor::Vector position = body_origin(input, offset);
        if (is_offset_model(offset, subtype))
            position = position + rotated_forward(input.item.pose, model_yaw(subtype)) * 14;
        return position;
    }

    string option(const editor::ExportInput &in input, const string &in key, const string &in fallback) {
        for (uint index = 0; index < input.options.length(); ++index)
            if (input.options[index].name == key)
                return input.options[index].value;
        return fallback;
    }

    bool option_enabled(const editor::ExportInput &in input, const string &in key, bool fallback) {
        return option(input, key, fallback ? "1" : "0") == "1";
    }

    editor::ProfileOptionQueries profile_queries(const editor::ExportInput &in input) {
        editor::ProfileOptionQueries result;
        result.keys = {
            "VALVE_TEST_ELEM:laserbending",
            "VALVE_TEST_ELEM:lasercollision",
            "VALVE_TEST_ELEM:useplacementhelpers"
        };
        return result;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input, bool offset) {
        editor::ExportPlan result;
        result.embedded = true;
        string starts_enabled = input.item.property("StartEnabled", "1");
        string orientation_value = input.item.property("EmitterOrientation", "default");
        int subtype = emitter_orientation(input);
        if ((starts_enabled != "0" && starts_enabled != "1") ||
            orientation_index(orientation_value) < 0) {
            result.diagnostic = "Laser emitter requires valid StartEnabled and EmitterOrientation properties.";
            return result;
        }
        if (offset && input.item.subtype >= 0 && input.item.subtype != subtype) {
            result.diagnostic = "Offset laser emitter orientation does not match its selected subtype.";
            return result;
        }
        if (!is_axis(input.item.pose.forward) || !is_axis(input.item.pose.normal) ||
            input.item.pose.forward.dot(input.item.pose.normal) != 0 ||
            input.item.render_angles.x != 0 || input.item.render_angles.y != 0 || input.item.render_angles.z != 0) {
            result.diagnostic = "Laser emitter export requires a cardinal mounted orientation.";
            return result;
        }
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] != "CONNECTION_STANDARD") {
                result.diagnostic = "Laser emitter requires standard signal inputs.";
                return result;
            }
        if (input.outgoing_channels.length() != 0) {
            result.diagnostic = "Laser emitter does not provide output signal ports.";
            return result;
        }
        if (option(input, "VALVE_TEST_ELEM:laserbending", "1") != "0" &&
            option(input, "VALVE_TEST_ELEM:laserbending", "1") != "1") {
            result.diagnostic = "Laser Auto-Aim setting must be a scalar boolean.";
            return result;
        }
        if (option(input, "VALVE_TEST_ELEM:lasercollision", "1") != "0" &&
            option(input, "VALVE_TEST_ELEM:lasercollision", "1") != "1") {
            result.diagnostic = "Laser Collision setting must be a scalar boolean.";
            return result;
        }
        if (option(input, "VALVE_TEST_ELEM:useplacementhelpers", "1") != "0" &&
            option(input, "VALVE_TEST_ELEM:useplacementhelpers", "1") != "1") {
            result.diagnostic = "Portal Magnet setting must be a scalar boolean.";
            return result;
        }

        // Keep terrain subdivisions around the mount instead of replacing its entire backing voxel.
        result.embedded = false;
        double depth = input.item.pose.normal.z == 1 ? 64 : 32;
        result.cutouts.insertLast(recess_cavity(input, offset, depth));
        add_recess_lining(result, body_origin(input, offset) - input.item.pose.normal * 64,
                          input.item.pose.forward, input.item.pose.normal, depth, offset ? 26 : 31);

        // dis_beams/items/emitter/editoritems.txt: center and offset Collisions BBox.
        editor::CollisionSource reservation;
        reservation.origin = input.origin;
        reservation.forward = input.item.pose.forward;
        reservation.normal = input.item.pose.normal;
        editor::CollisionShape mount;
        mount.minimum = editor::Vector(offset ? -63 : -32, -32, -96);
        mount.maximum = editor::Vector(offset ? 0 : 32, 32, -64);
        mount.contents = 129;
        reservation.shapes.insertLast(mount);
        result.collision_sources.insertLast(reservation);
        result.known_collision_reservation_contents = 511;

        if (input.incoming_channels.length() != 0 && !input.has_routed_endpoints)
            result.required_evidence.insertLast("Laser emitter input connections require shared indicator and antline routing.");
        return result;
    }

    editor::ExportPlan center_export_plan(const editor::ExportInput &in input) {
        return export_plan(input, false);
    }

    editor::ExportPlan offset_export_plan(const editor::ExportInput &in input) {
        return export_plan(input, true);
    }

    void declare_laser_inputs(InstanceDraft@ instance) {
        instance.input_port("laser", "TurnOn");
        instance.input_port("laser", "TurnOff");
    }

    void declare_light_inputs(InstanceDraft@ instance) {
        instance.input_port("light", "TurnOn");
        instance.input_port("light", "TurnOff");
    }

    void set_instance_fixups(InstanceDraft@ body, const editor::ExportInput &in input,
                             bool offset, int subtype, bool autoaim) {
        bool starts_enabled = input.item.property("StartEnabled", "1") != "0";
        body.fixup("$connectioncount", "" + input.incoming_channels.length());
        // portal2.fgd env_portal_laser StartState: 1=off, 0=on. Resolve authored !$start_enabled numerically.
        body.fixup("$start_disabled", starts_enabled ? "0" : "1");
        body.fixup("$autoaim", autoaim ? "1" : "0");
        if (offset) {
            body.fixup("$yaw", "" + model_yaw(subtype));
            body.fixup("$offset_mdl", is_offset_model(offset, subtype) ? "1" : "0");
        }
    }

    string counter_target(const editor::ExportInput &in input) {
        return "@daedalus_laser_and_" + input.item.identity;
    }

    void add_counter(EntityBuilder@ builder, const editor::ExportInput &in input,
                     const editor::Vector &in origin, const string &in light_target) {
        bool starts_enabled = input.item.property("StartEnabled", "1") != "0";
        bool activate = !starts_enabled;
        string laser_on = "instance:laser;" + (activate ? "TurnOn" : "TurnOff");
        string laser_off = "instance:laser;" + (activate ? "TurnOff" : "TurnOn");
        string light_on = "instance:light;" + (activate ? "TurnOn" : "TurnOff");
        string light_off = "instance:light;" + (activate ? "TurnOff" : "TurnOn");
        EntityDraft@ counter = builder.create("math_counter", counter_target(input),
                                               origin.x, origin.y, origin.z);
        counter.keyvalue("min", "0");
        counter.keyvalue("max", "" + input.incoming_channels.length());
        counter.keyvalue("startvalue", "0");
        counter.keyvalue("StartDisabled", "0");
        counter.output("OnUser2", "!self", "Add", "1", 0, -1);
        counter.output("OnUser1", "!self", "Subtract", "1", 0, -1);
        counter.output("OnHitMax", input.target, laser_on, "", 0, -1);
        counter.output("OnHitMax", light_target, light_on, "", 0, -1);
        counter.output("OnChangedFromMax", input.target, laser_off, "", 0, -1);
        counter.output("OnChangedFromMax", light_target, light_off, "", 0, -1);
    }

    void add_collision_setting(EntityBuilder@ builder, const editor::ExportInput &in input) {
        EntityDraft@ command = builder.shared("laser_player_collision_command", "point_servercommand",
                                               "@daedalus_laser_collision_command",
                                               input.logic_origin.x, input.logic_origin.y, input.logic_origin.z);
        EntityDraft@ automatic = builder.shared("laser_player_collision_auto", "logic_auto", "",
                                                 input.logic_origin.x, input.logic_origin.y, input.logic_origin.z);
        automatic.keyvalue("spawnflags", "0");
        automatic.output("OnMapSpawn", "@daedalus_laser_collision_command", "Command",
                         "sv_player_collide_with_laser 0", 0, 1);
        automatic.output("OnLoadGame", "@daedalus_laser_collision_command", "Command",
                         "sv_player_collide_with_laser 0", 0, -1);
    }

    void add_placement_helper_setting(EntityBuilder@ builder, const editor::ExportInput &in input) {
        EntityDraft@ setter = builder.shared("laser_disable_placement_helpers", "comp_kv_setter", "",
                                              input.logic_origin.x, input.logic_origin.y, input.logic_origin.z);
        setter.angles(0, 0, 0);
        setter.keyvalue("conv_ang", "0");
        setter.keyvalue("ctrl_type", "0");
        setter.keyvalue("ctrl_value", "1");
        setter.keyvalue("invert", "0");
        setter.keyvalue("kv_name", "NoPlacementHelper");
        setter.keyvalue("kv_value_global", "1");
        setter.keyvalue("kv_value_mode", "global");
        setter.keyvalue("mode", "kv");
        setter.keyvalue("rotate", "0");
        setter.keyvalue("target", "env_portal_laser");
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input, bool offset) {
        int subtype = emitter_orientation(input);
        int yaw = model_yaw(subtype);
        bool autoaim = option_enabled(input, "VALVE_TEST_ELEM:laserbending", true);
        editor::Vector body_position = body_origin(input, offset);
        string body_resource = offset ? "laser:emitter_offset" : "laser:emitter_center";
        if (input.item.pose.normal.z == 1)
            body_resource += "_floor";
        InstanceDraft@ body = builder.instance(body_resource, input.target,
                                                body_position.x, body_position.y, body_position.z);
        body.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y), int(input.item.pose.forward.z),
                         int(input.item.pose.normal.x), int(input.item.pose.normal.y), int(input.item.pose.normal.z));
        set_instance_fixups(body, input, offset, subtype, autoaim);
        declare_laser_inputs(body);

        editor::Vector light_position = light_origin(input, offset, subtype);
        editor::Vector light_forward = rotated_forward(input.item.pose,
                                                       offset && is_offset_model(offset, subtype) ? yaw : 0);
        string light_target = input.target + "_laser_light";
        InstanceDraft@ light = builder.instance("laser:laser_light", light_target,
                                                 light_position.x, light_position.y, light_position.z);
        light.orientation(int(light_forward.x), int(light_forward.y), int(light_forward.z),
                          int(input.item.pose.normal.x), int(input.item.pose.normal.y), int(input.item.pose.normal.z));
        light.fixup("$start_disabled", input.item.property("StartEnabled", "1") == "1" ? "0" : "1");
        declare_light_inputs(light);

        if (input.incoming_channels.length() > 1)
            add_counter(builder, input, body_position, light_target);
        if (!option_enabled(input, "VALVE_TEST_ELEM:lasercollision", true))
            add_collision_setting(builder, input);
        if (!option_enabled(input, "VALVE_TEST_ELEM:useplacementhelpers", true))
            add_placement_helper_setting(builder, input);
    }

    void center_export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        export_entities(builder, input, false);
    }

    void offset_export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        export_entities(builder, input, true);
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        uint input_count = input.incoming_channels.length();
        if (input_count == 0)
            return;
        if (input_count > 1) {
            builder.bind_input("CONNECTION_STANDARD", true, counter_target(input), "FireUser2");
            builder.bind_input("CONNECTION_STANDARD", false, counter_target(input), "FireUser1");
            return;
        }

        bool starts_enabled = input.item.property("StartEnabled", "1") == "1";
        string activate = starts_enabled ? "TurnOff" : "TurnOn";
        string deactivate = starts_enabled ? "TurnOn" : "TurnOff";
        builder.bind_input("CONNECTION_STANDARD", true, input.target, "instance:laser;" + activate);
        builder.bind_input("CONNECTION_STANDARD", true, input.target + "_laser_light", "instance:light;" + activate);
        builder.bind_input("CONNECTION_STANDARD", false, input.target, "instance:laser;" + deactivate);
        builder.bind_input("CONNECTION_STANDARD", false, input.target + "_laser_light", "instance:light;" + deactivate);
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        result.features.insertLast("LaserEmitter");
        result.features.insertLast("Laser");
        result.features.insertLast("Deadly");
        return result;
    }
}
