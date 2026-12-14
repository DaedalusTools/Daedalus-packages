namespace math {
    import double vector_length(const editor::Vector &in value) from "math";
    import double horizontal_length(const editor::Vector &in value) from "math";
    import double component(const editor::Vector &in value, int axis) from "math";
    import void set_component(editor::Vector &inout value, int axis, double coordinate) from "math";
}

namespace paint {
    bool dropper(const editor::Item &in item) { return item.child == "dropper"; }
    bool enabled(const editor::Item &in item) { return item.property("DropperEnabled", "1") != "0"; }
    bool emitting(const editor::Item &in item) { return dropper(item) == enabled(item); }
    int flow(const editor::Item &in item) { return paint_flow_index(item.property("PaintFlowType", "medium")); }
    int engine_type(const editor::Item &in item) {
        int type = paint_type_index(item.property("PaintType", "bounce"));
        // Reflection paint
        return type == 4 ? int(parseInt(item.property("PaintExportType", "1"))) : type > 0 ? type + 1 : type;
    }
    editor::Vector center(const editor::Item &in item) {
        return (item.pose.cell + editor::Vector(0.5, 0.5, 0.5) - item.pose.normal * 0.5) * 128;
    }
    editor::Vector relative_target(const editor::ExportInput &in input) {
        return center(input.partner) +
            editor::Vector(input.partner.pose.phase_x - input.item.pose.phase_x,
                           input.partner.pose.phase_y - input.item.pose.phase_y,
                           input.partner.pose.phase_z - input.item.pose.phase_z) * 32;
    }
    double flight_speed(const editor::ExportInput &in input) {
        if (!input.item.enabled() || !input.partner.enabled())
            return parseFloat(input.item.saved("PaintSpeed", "1000"));
        editor::Vector mouth = center(input.item) + input.item.pose.normal * 48;
        editor::Vector delta = relative_target(input) - mouth;
        double duration = sqrt(delta.z * -2 / 600.0);
        return math::horizontal_length(delta) / duration;
    }
    string backing_evidence() { return "Clean paint nozzle requires complete static terrain backing and placement-helper eligibility."; }
    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        int type = engine_type(input.item), selected_flow = flow(input.item);
        if (type < 0 || type > 4 || selected_flow < 0 || selected_flow > 4 ||
            (input.item.property("PaintType") == "reflection" && type != 1))
            result.diagnostic = "Unsupported paint kind, reflection mapping, or flow.";
        if (input.item.child == "reflection" && type != 1)
            result.diagnostic = "Reflection splat requires reflection paint.";
        if (input.partner.identity == 0 ? enabled(input.item) :
            (enabled(input.item) != enabled(input.partner) || dropper(input.item) == dropper(input.partner)))
            result.diagnostic = "Enabled paint requires an agreeing dropper/splat pair.";
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_PAINT_DROPPER")
                result.diagnostic = "Paint items have no output signal ports.";
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (!dropper(input.item) || !enabled(input.item) || input.incoming_channels[index] != "CONNECTION_STANDARD")
                result.diagnostic = "Paint accepts only standard inputs on an enabled nozzle.";
        if (dropper(input.item)) result.required_evidence.insertLast(backing_evidence());
        result.known_collision_reservation_contents = 511;
        if (!emitting(input.item)) return result;
        // Stock scripts/editoritems.txt: generated dropper voxel or four splat mounting surfaces.
        editor::CollisionSource reservation;
        reservation.origin = input.origin;
        reservation.forward = input.item.pose.forward;
        reservation.normal = input.item.pose.normal;
        editor::CollisionShape shape;
        shape.minimum = dropper(input.item) ? editor::Vector(-64, -64, -64) : editor::Vector(-32, -32, -64);
        shape.maximum = dropper(input.item) ? editor::Vector(64, 64, 64) : editor::Vector(32, 32, -64);
        shape.contents = 253;
        shape.tag = "generated";
        reservation.shapes.insertLast(shape);
        result.collision_sources.insertLast(reservation);
        if (dropper(input.item) && selected_flow != 4) {
            editor::Vector delta = relative_target(input) - center(input.item) - input.item.pose.normal * 48;
            if (input.item.enabled() && input.partner.enabled() && delta.z >= 0)
                result.diagnostic = "Paint export has no finite launch trajectory.";
        }
        if (dropper(input.item) && selected_flow == 4 && input.item.pose.normal.z == 0 &&
            (relative_target(input) - center(input.item) - input.item.pose.normal * 48).z >= 0)
            result.diagnostic = "Bomb target must be below its launch mouth.";
        if (!dropper(input.item))
            result.required_evidence.insertLast("Clean paint splats require RotateToPanel surface alignment, cube prepaint cooperation, and @pre_paint_sprayer cleanup ownership.");
        if (input.incoming_channels.length() != 0 && !input.has_routed_endpoints)
            result.required_evidence.insertLast("Clean paint input connections require shared antline/indicator routing.");
        result.paint_kinds.insertLast(type);
        result.requires_paintmap = true;
        return result;
    }
    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        if (!emitting(input.item)) return result;
        int type = engine_type(input.item);
        array<string> first = {"BounceGel", "ReflectionGel", "SpeedGel", "PortalGel", "Water"};
        array<string> second = {"BlueGel", "GreyGel", "OrangeGel", "WhiteGel", "WaterGel"};
        result.features.insertLast("Gel");
        result.features.insertLast(first[type]); result.features.insertLast(second[type]);
        if (type == 4) result.features.insertLast("ClearGel");
        if (dropper(input.item)) result.features.insertLast("GelDropper");
        return result;
    }
    InstanceDraft@ instance(EntityBuilder@ builder, const string &in resource, const editor::ExportInput &in input,
                            const editor::Vector &in origin) {
        InstanceDraft@ result = builder.instance("paint:" + resource, input.target, origin.x, origin.y, origin.z);
        editor::Vector angles = input.item.angles + input.item.render_angles;
        result.angles(angles.x, angles.y, angles.z);
        return result;
    }
    void fixups(InstanceDraft@ entity, const editor::ExportInput &in input) {
        entity.fixup("$paint_type", "" + engine_type(input.item));
        entity.fixup("$paintflow", "" + flow(input.item));
        entity.fixup("$start_enabled", input.item.property("StartEnabled", "1"));
        entity.fixup("$connectioncount", "" + input.incoming_channels.length());
    }
    void transition(EntityDraft@ counter, SignalBuilder@ signals, const string &in event,
                    const string &in target, bool active, bool on, bool bomb) {
        string operation = bomb ? (on ? "Enable" : "Disable") : (on ? "Start" : "Stop");
        if (counter !is null) counter.output(event, target, operation, "", 0, -1);
        else signals.bind_input("CONNECTION_STANDARD", active, target, operation);
        if (bomb && on) {
            if (counter !is null) counter.output(event, target, "Trigger", "", 0.01, -1);
            else signals.bind_input("CONNECTION_STANDARD", active, target, "Trigger", "", 0.01);
        }
    }
    string counter_target(const editor::ExportInput &in input) { return "@daedalus_paint_and_" + input.item.identity; }
    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (!enabled(input.item)) return;
        if (input.incoming_channels.length() > 1) {
            builder.bind_input("CONNECTION_STANDARD", true, counter_target(input), "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, counter_target(input), "Subtract", "1");
        } else {
            string target = input.target + (flow(input.item) == 4 ? "-rl" : "-sprayer");
            bool starts = input.item.property("StartEnabled", "1") != "0";
            transition(null, builder, "", target, true, !starts, flow(input.item) == 4);
            transition(null, builder, "", target, false, starts, flow(input.item) == 4);
        }
    }
    void bomb_catapult(EntityBuilder@ builder, const editor::ExportInput &in input) {
        // Use gravity 300 and a 32-unit trigger at the dropper mouth.
        editor::Vector mouth = center(input.item) + input.item.pose.normal * 48;
        editor::Vector target = relative_target(input), delta = target - mouth;
        double speed = math::vector_length(delta) / sqrt(delta.z * -2 / 300.0);
        builder.create("info_target", input.target + "-target", target.x, target.y, target.z);
        mouth = editor::Vector(round(mouth.x), round(mouth.y), round(mouth.z));
        EntityDraft@ catapult = builder.create("trigger_catapult", input.target + "-catapult", mouth.x, mouth.y, mouth.z);
        catapult.keyvalue("spawnflags", "4105"); catapult.keyvalue("StartDisabled", "0"); catapult.keyvalue("Visible", "0");
        catapult.keyvalue("launchTarget", input.target + "-target");
        catapult.keyvalue("physicsSpeed", "" + speed); catapult.keyvalue("playerSpeed", "" + speed);
        PlacementFrame placement;
        catapult.box(placement, mouth.x - 16, mouth.y - 16, mouth.z - 16,
                     mouth.x + 16, mouth.y + 16, mouth.z + 16, resource::material_name("tool_materials:trigger"));
    }
    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        bool nozzle = dropper(input.item);
        if (nozzle) {
            editor::Vector front = center(input.item);
            EntityDraft@ helper = builder.create("info_placement_helper", "", front.x, front.y, front.z);
            editor::Vector up = input.item.pose.normal.z != 0 ? editor::Vector(1, 0, 0) : editor::Vector(0, 0, 1);
            helper.orientation(int(input.item.pose.normal.x), int(input.item.pose.normal.y), int(input.item.pose.normal.z),
                               int(up.x), int(up.y), int(up.z));
            helper.keyvalue("force_placement", "0"); helper.keyvalue("snap_to_helper_angles", "0"); helper.keyvalue("radius", "64");
        }
        if (!emitting(input.item)) return;
        bool bomb = flow(input.item) == 4;
        InstanceDraft@ primary = instance(builder, nozzle ? (bomb ? "bomb" : "stream") :
                                                   input.item.child == "reflection" ? "splat_reflect" : "splat", input, input.origin);
        fixups(primary, input);
        if (nozzle) {
            if (bomb) primary.fixup("$start_disabled", input.item.property("StartEnabled", "1") == "0" ? "1" : "0");
            else {
                int selected = flow(input.item);
                array<int> rates = {5, 10, 20, 1};
                primary.fixup("$max_blob_speed", "" + flight_speed(input));
                primary.fixup("$streak_time", input.item.property("AllowStreak", "1") == "0" ? "0" : "0.35");
                primary.fixup("$blobs_per_second", "" + rates[selected]);
                primary.fixup("$spread_angle", selected == 3 ? "0" : "8");
                primary.fixup("$render_mode", selected == 3 ? "1" : "0");
                primary.fixup("$ambient_sound", selected == 3 ? "1" : selected == 2 ? "3" : "2");
                primary.fixup("$angled_blobs_per_second", selected == 3 ? "0" : "3");
            }
            primary.input_port(bomb ? "rl" : "sprayer", bomb ? "Enable" : "Start");
            primary.input_port(bomb ? "rl" : "sprayer", bomb ? "Disable" : "Stop");
            if (bomb) primary.input_port("rl", "Trigger");
            InstanceDraft@ model = instance(builder, engine_type(input.item) == 1 ? "model_reflect" : "model", input, input.origin);
            fixups(model, input);
            bool block = false;
            for (uint index = 0; index < input.options.length(); ++index)
                if (input.options[index].name == "blockplayergelbomb") block = input.options[index].value != "0";
            if (bomb && block) {
                InstanceDraft@ trigger = instance(builder, "bomb_trigger", input, input.origin - input.item.pose.normal * 16);
                fixups(trigger, input);
            }
            if (bomb && input.item.pose.normal.z == 0) bomb_catapult(builder, input);
            if (input.incoming_channels.length() > 1) {
                EntityDraft@ counter = builder.create("math_counter", counter_target(input), input.origin.x, input.origin.y, input.origin.z);
                counter.keyvalue("min", "0"); counter.keyvalue("max", "" + input.incoming_channels.length());
                counter.keyvalue("startvalue", "0");
                string target = input.target + (bomb ? "-rl" : "-sprayer");
                bool starts = input.item.property("StartEnabled", "1") != "0";
                transition(counter, null, "OnHitMax", target, true, !starts, bomb);
                transition(counter, null, "OnChangedFromMax", target, false, starts, bomb);
            }
        } else {
            EntityDraft@ lifecycle = builder.shared("prepaint-lifecycle", "logic_auto", "", 0, 0, 0);
            lifecycle.keyvalue("spawnflags", "1");
            lifecycle.output("OnMapSpawn", "@pre_paint_sprayer", "Start", "", 0, 1);
            lifecycle.output("OnMapSpawn", "@pre_paint_sprayer", "Stop", "", 1.5, 1);
        }
        if (engine_type(input.item) == 1)
            builder.shared_instance("reflection-precache", "paint:reflection_precache", "ref_precache", 0, 0, 0);
    }
}
