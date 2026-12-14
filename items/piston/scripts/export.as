namespace piston {
    bool moving(const editor::ExportInput &in input) {
        return input.incoming_channels.length() != 0 || input.item.property("AutoDrop") == "1";
    }

    int bottom(const editor::ExportInput &in input) {
        return int(parseInt(input.item.property(!moving(input) && input.item.property("StartUp") == "1" ?
                                              "TopLevel" : "BottomLevel")));
    }

    int top(const editor::ExportInput &in input) {
        return moving(input) ? int(parseInt(input.item.property("TopLevel"))) : bottom(input);
    }

    editor::Vector position(const editor::ExportInput &in input, double level) {
        return input.origin + input.item.pose.normal * (level * 128);
    }

    string speed(const editor::ExportInput &in input) {
        for (uint index = 0; index < input.options.length(); ++index)
            if (input.options[index].name == "pistonplatspeed") return input.options[index].value;
        return "150";
    }

    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result; result.resources = {"piston:sections"}; return result;
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result; result.features = {"pistonPlatform", "piston", "panel"}; return result;
    }

    string owned_diagnostic(const editor::Item &in parent, const array<editor::Item> &in related) {
        if (related.length() != 2) return "Piston export requires both authoritative owned extents.";
        editor::Item first = extent(related, 0), second = extent(related, 1);
        if (first.identity == 0 || second.identity == 0)
            return "Piston requires unambiguous owned extent slots.";
        array<editor::Item> children = {first, second};
        for (uint slot = 0; slot < children.length(); ++slot) {
            editor::Item child = children[slot];
            if (child.saved("EndHandle", "") != "" && parseInt(child.saved("EndHandle")) != int(slot))
                return "Piston extent has conflicting durable slot and EndHandle.";
            editor::Vector delta = child.pose.cell - parent.pose.cell;
            double distance = delta.dot(parent.pose.normal);
            if (child.pose.normal != parent.pose.normal || delta != parent.pose.normal * distance)
                return "Piston extents must share its mounting axis.";
            if (parseInt(parent.saved("ExtentOffset" + slot)) != distance)
                return "Piston saved extent offsets disagree with authoritative owned extents.";
        }
        double lower = (first.pose.cell - parent.pose.cell).dot(parent.pose.normal);
        double upper = (second.pose.cell - parent.pose.cell).dot(parent.pose.normal);
        bool start_up = upper < lower;
        if (!start_up) upper += 1;
        double low = math::min(lower, upper), high = math::max(lower, upper);
        if (low < 0 || high > 4 || low >= high)
            return "Piston owned levels must satisfy 0 <= BottomLevel < TopLevel <= 4.";
        if (parseInt(parent.property("BottomLevel")) != low || parseInt(parent.property("TopLevel")) != high ||
            (parent.property("StartUp") == "1") != start_up)
            return "Piston saved limits/StartUp disagree with authoritative owned extents.";
        return "";
    }

    void extent_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {}

    editor::ExportPlan extent_export(const editor::ExportInput &in input) {
        editor::ExportPlan result; result.embedded = false;
        result.known_collision_reservation_contents = 511;
        if (input.related.length() != 1 || input.related[0].type != "piston.platform")
            result.diagnostic = "Unowned piston extent requires exactly one supported owner.";
        else result.diagnostic = owned_diagnostic(input.related[0], input.partner_related);
        if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0)
            result.diagnostic = "Piston extent cannot have signal connections.";
        return result;
    }

    // Clean res_piston_plat (BEE2 precomp/conditions/piston_platform.py):
    // sections above TopLevel merge into its mover; only moving sections nest.
    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.known_collision_reservation_contents = 511;
        result.diagnostic = owned_diagnostic(input.item, input.related);
        string type = input.item.property("PlatformType");
        if (type != "glass")
            result.diagnostic = "Piston black/white panels require final-surface and moving helper transfer.";
        double velocity = parseFloat(speed(input));
        if (!(velocity > 0) || velocity > 1.7976931348623157e308)
            result.diagnostic = "Piston speed must be finite and positive.";
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] != "CONNECTION_STANDARD")
                result.diagnostic = "Piston accepts only standard input signals.";
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_BARRIER_ANCHOR_TO_EXTENT")
                result.diagnostic = "Piston has no output signal.";
        if (input.item.render_angles != editor::Vector())
            result.diagnostic = "Piston does not support render-angle overrides.";
        if (result.diagnostic != "" || !moving(input)) return result;
        result.required_resources = {resource::engine_path("piston:motion_script")};
        bool start_up = input.item.property("StartUp") == "1";
        editor::SourceTemplate source = input.templates[0];
        for (int section = 1; section <= 4; ++section) {
            bool is_static = section <= bottom(input);
            int level = is_static ? section : start_up ? math::min(section, top(input)) : bottom(input);
            editor::TemplateBrush brush;
            brush.resource = "piston:sections";
            brush.entity_target = input.target + (is_static ? "-static" : "-pist" + math::min(section, top(input)));
            brush.origin = position(input, level);
            brush.forward = input.item.pose.forward; brush.normal = input.item.pose.normal;
            string group = section == 4 ? "pist_glass" : "pist_" + section;
            for (uint index = 0; index < source.markers.length(); ++index)
                if (source.markers[index].class_name == "func_detail" && source.markers[index].group == group)
                    for (uint solid = 0; solid < source.markers[index].solids.length(); ++solid)
                        brush.solids.insertLast(source.markers[index].solids[solid]);
            if (brush.solids.length() == 0) result.diagnostic = "Piston template is missing its authored section.";
            result.brushes.insertLast(brush);
        }
        return result;
    }

    InstanceDraft@ instance(EntityBuilder@ builder, const editor::ExportInput &in input,
                            const string &in resource, const editor::Vector &in origin, const string &in parent = "") {
        InstanceDraft@ result = builder.instance("piston:" + resource, input.target, origin.x, origin.y, origin.z);
        result.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y), int(input.item.pose.forward.z),
                           int(input.item.pose.normal.x), int(input.item.pose.normal.y), int(input.item.pose.normal.z));
        result.fixup("$bottom_level", "" + bottom(input)); result.fixup("$top_level", "" + top(input));
        result.fixup("$start_up", input.item.property("StartUp"));
        result.fixup("$disable_autodrop", input.item.property("AutoDrop"));
        result.fixup("$connectioncount", "" + input.incoming_channels.length());
        result.fixup("$skin", "0"); result.fixup("$color", "glass"); result.fixup("$parent", parent);
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        instance(builder, input, "common", input.origin);
        instance(builder, input, bottom(input) > 0 ? "grate_high" : "grate_low", input.origin);
        if (!moving(input)) {
            instance(builder, input, "fullstatic_" + bottom(input), input.origin);
            if (bottom(input) != 0) instance(builder, input, "static_top", position(input, bottom(input)));
            return;
        }
        bool start_up = input.item.property("StartUp") == "1";
        for (int section = 1; section <= 4; ++section) {
            bool is_static = section <= bottom(input);
            int level = is_static ? section : start_up ? math::min(section, top(input)) : bottom(input);
            instance(builder, input, (is_static ? "static_" : "dynamic_") + section, position(input, level),
                     is_static ? "" : "pist" + math::min(section, top(input)));
            if (is_static || section > top(input)) continue;
            editor::Vector origin = position(input, level - 1);
            EntityDraft@ mover = builder.create("func_movelinear", input.target + "-pist" + section,
                                                origin.x, origin.y, origin.z);
            mover.keyvalue("startposition", start_up ? "1" : "0");
            mover.keyvalue("movedistance", "128"); mover.keyvalue("speed", speed(input));
            editor::Vector angles = math::frame_angles(input.item.pose.normal, input.item.pose.forward);
            mover.keyvalue("movedir", "" + angles.x + " " + angles.y + " " + angles.z);
            if (section > bottom(input) + 1) mover.keyvalue("parentname", input.target + "-pist" + (section - 1));
        }
        if (bottom(input) > 0)
            builder.create("func_brush", input.target + "-static", input.origin.x, input.origin.y, input.origin.z);
        editor::Vector origin = position(input, -0.5);
        EntityDraft@ controller = builder.create("func_rotating", input.target + "-script", origin.x, origin.y, origin.z);
        controller.keyvalue("vscripts", resource::vscript_name("piston:motion_script"));
        controller.keyvalue("vscript_init_code", "SPAWN_UP <- " + (start_up ? "true" : "false") +
                            "; DN_FIZZ_NAME <- ``; STOP_SND <- `World.PlatformStop`");
        controller.keyvalue("thinkfunction", "Think"); controller.keyvalue("message", "World.PlatformStart");
        controller.keyvalue("health", "10"); controller.keyvalue("spawnflags", "64");
        controller.keyvalue("parentname", input.target + "-platform");
        PlacementFrame box(origin.x, origin.y, origin.z + 4, 1, 0, 0, 0, 0, 1);
        controller.box(box, -8, -8, -8, 8, 8, 8, resource::material_name("piston:sound_brush_material"));
        controller.output("OnUser1", "!self", "RunScriptCode", "moveto(" + (start_up ? top(input) : bottom(input)) + ")", 0, -1);
        controller.output("OnUser2", "!self", "RunScriptCode", "moveto(" + (start_up ? bottom(input) : top(input)) + ")", 0, -1);
        bool automatic = input.item.property("AutoDrop") == "1";
        InstanceDraft@ logic = instance(builder, input,
            automatic ? (input.incoming_channels.length() == 0 ? "logic_trig" : "logic_both") : "logic_manual",
            position(input, start_up ? top(input) : bottom(input)), "pist" + top(input));
        if (input.incoming_channels.length() != 0) {
            logic.input_port("counter", "Add"); logic.input_port("counter", "Subtract");
        }
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.incoming_channels.length() == 0) return;
        builder.bind_input("CONNECTION_STANDARD", true, input.target, "instance:counter;Add", "1");
        builder.bind_input("CONNECTION_STANDARD", false, input.target, "instance:counter;Subtract", "1");
    }
}
