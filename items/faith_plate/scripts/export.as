namespace faith_plate {
    editor::Vector export_origin(const editor::ExportInput &in input) {
        return input.item.pose.cell * editor::CELL_SIZE + editor::Vector(64, 64, 64);
    }
    bool helper_trigger(const editor::ExportInput &in input) {
        return input.item.pose.normal.z == -1 ||
               (aligned(input.item) && input.item.pose.normal.z == 1 && height(input.item) * editor::CELL_SIZE >= 56);
    }
    bool upward_helper(const editor::ExportInput &in input) {
        return input.item.pose.normal.z == 1 && helper_trigger(input);
    }
    editor::Vector trigger_origin(const editor::ExportInput &in input, bool helper) {
        editor::Vector point = surface(input.item) * editor::CELL_SIZE + input.item.pose.normal * (helper ? 56 : 4);
        return editor::Vector(round(point.x), round(point.y), round(point.z));
    }
    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result; result.embedded = false;
        if (input.partner.identity == 0) { result.diagnostic = "Faith plate requires its paired endpoint."; return result; }
        result.complete_regions.insertLast(mounting_face(input.item));
        result.required_evidence = {"Faith plate final surface binding."};
        if (is_target(input.item)) {
            if (emits_helper(input)) {
                if (input.templates.length() != 1 || input.templates[0].solids.length() != 0 ||
                    input.templates[0].markers.length() != 1 ||
                    input.templates[0].markers[0].class_name != "info_placement_helper" ||
                    input.templates[0].markers[0].solids.length() != 0) {
                    result.diagnostic = "Faith target helper source must contain exactly one point placement helper.";
                    return result;
                }
                for (uint index = 0; index < input.templates[0].markers[0].fields.length(); ++index) {
                    string name = input.templates[0].markers[0].fields[index].name;
                    if (name == "model" || name == "modelname" || name == "modelindex") {
                        result.diagnostic = "Faith target helper source must have known-empty compiler collision.";
                        return result;
                    }
                }
                editor::TileEntitySource source;
                source.resource = "faith_plate:target_helper"; source.class_name = "info_placement_helper";
                source.normal = editor::Vector(1, 0, 0);
                result.tile_entity_sources.insertLast(source);
            }
            result.known_collision_contents = result.known_collision_reservation_contents = 511;
            return result;
        }
        // faith/editoritems.txt OccupiedVoxels Surface +Z; editoritems.py::generate_collisions.
        editor::CollisionSource reservation;
        reservation.origin = input.origin; reservation.forward = input.item.pose.forward;
        reservation.normal = input.item.pose.normal;
        editor::CollisionShape mount;
        mount.minimum = editor::Vector(-64, -64, -64); mount.maximum = editor::Vector(64, 64, -64);
        mount.contents = 1; mount.tag = "generated";
        reservation.shapes.insertLast(mount); result.collision_sources.insertLast(reservation);
        result.known_collision_reservation_contents = 511;
        if (large(input.item)) {
            for (int helper = 0; helper < (helper_trigger(input) ? 2 : 1); ++helper) {
                editor::TemplateBrush brush;
                brush.resource = "faith_plate:large_trigger";
                brush.entity_target = input.target + (helper == 1 ? "-helperTrigger" : "-trigger");
                brush.origin = trigger_origin(input, helper == 1);
                brush.forward = input.item.pose.forward; brush.normal = input.item.pose.normal;
                for (uint source = 0; source < input.templates.length(); ++source)
                    if (input.templates[source].resource == brush.resource)
                        for (uint solid = 0; solid < input.templates[source].solids.length(); ++solid)
                            brush.solids.insertLast(input.templates[source].solids[solid].identity);
                if (brush.solids.length() == 0) {
                    result.diagnostic = "Large faith plate requires its authored trigger solids."; return result;
                }
                result.brushes.insertLast(brush);
            }
        }
        return result;
    }
    void orient(InstanceDraft@ instance, const editor::Vector &in forward, const editor::Vector &in normal) {
        instance.orientation(int(forward.x), int(forward.y), int(forward.z),
                             int(normal.x), int(normal.y), int(normal.z));
    }
    string input_port(bool enable) { return enable ? "instance:input_on;Trigger" : "instance:input_off;Trigger"; }
    void body_fixups(InstanceDraft@ body, const editor::ExportInput &in input) {
        bool starts_enabled = input.incoming_channels.length() == 0 || input.item.property("StartEnabled", "1") != "0";
        body.fixup("$connectioncount", "" + input.incoming_channels.length());
        body.fixup("$start_enabled", starts_enabled ? "1" : "0");
        body.fixup("$start_disabled", starts_enabled ? "0" : "1");
        body.fixup("$used_skins", input.incoming_channels.length() == 0 ? "0" : "1 0");
        body.fixup("$skin_blue", "0"); body.fixup("$skin_oran", "1");
        body.fixup("$animation", helper_trigger(input) ? "straightup" : "angled");
    }
    void emit_trigger(EntityBuilder@ builder, const editor::ExportInput &in input, bool helper) {
        editor::Vector point = trigger_origin(input, helper), normal = input.item.pose.normal;
        editor::Vector forward = input.item.pose.forward;
        string target = input.target + (helper ? "-helperTrigger" : "-trigger");
        EntityDraft@ entity = builder.create("trigger_catapult", target, point.x, point.y, point.z);
        bool starts_enabled = input.incoming_channels.length() == 0 || input.item.property("StartEnabled", "1") != "0";
        entity.keyvalue("spawnflags", "4105"); entity.keyvalue("Visible", "0");
        entity.keyvalue("StartDisabled", helper || !starts_enabled ? "1" : "0");
        editor::Vector delta = position(input.partner) - position(input.item);
        entity.keyvalue("physicsSpeed", "" + math::max(1.0f, speed(delta, height(input.item), aligned(input.item), int(normal.z), true)));
        entity.keyvalue("playerSpeed", "" + math::max(1.0f, speed(delta, height(input.item), aligned(input.item), int(normal.z))));
        if (helper && upward_helper(input)) {
            entity.keyvalue("useExactVelocity", "0");
            entity.keyvalue("launchDirection", "-90 " +
                            (atan2(forward.y, forward.x) * math::degrees_per_radian()) + " 0");
        } else {
            entity.keyvalue("launchTarget", input.target + (!helper && upward_helper(input) ? "-helperTrigger" : "-target"));
            if (helper) {
                entity.keyvalue("useExactVelocity", "1");
                entity.keyvalue("AirCtrlSupressionTime", "0");
            }
        }
        if (helper) entity.output("OnCatapulted", target, "Disable", "", 0, -1);
        else if (upward_helper(input)) entity.output("OnCatapulted", input.target + "-helperTrigger", "Enable", "", 0, -1);
        if (!large(input.item)) {
            PlacementFrame placement(point.x, point.y, point.z, int(forward.x), int(forward.y), int(forward.z),
                                     int(normal.x), int(normal.y), int(normal.z));
            entity.box(placement, -8, -24, -4, 8, 24, 4, resource::material_name("tool_materials:trigger"));
        }
    }
    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (is_target(input.item)) {
            if (emits_helper(input)) {
                editor::Vector center = surface(input.item) * editor::CELL_SIZE;
                InstanceDraft@ helper = builder.instance("faith_plate:target_helper", "", center.x, center.y, center.z);
                orient(helper, input.item.pose.normal, target_up(input.item));
            }
            return;
        }
        editor::Vector center = export_origin(input);
        string size = large(input.item) ? "large" : "small";
        InstanceDraft@ body = builder.instance("faith_plate:" + size, input.target, center.x, center.y, center.z);
        orient(body, input.item.pose.forward, input.item.pose.normal); body_fixups(body, input);
        if (input.incoming_channels.length() != 0) {
            InstanceDraft@ io = builder.instance("faith_plate:" + size + "_io", input.target, center.x, center.y, center.z);
            orient(io, input.item.pose.forward, input.item.pose.normal); body_fixups(io, input);
            io.input_port("input_on", "Trigger"); io.input_port("input_off", "Trigger");
            if (input.incoming_channels.length() > 1) {
                EntityDraft@ counter = builder.create("math_counter", "@daedalus_catapult_counter_" + input.item.identity,
                                                       center.x, center.y, center.z);
                counter.keyvalue("min", "0"); counter.keyvalue("max", "" + input.incoming_channels.length());
                counter.keyvalue("startvalue", "0"); counter.keyvalue("StartDisabled", "0");
                bool enabled = input.item.property("StartEnabled", "1") != "0";
                counter.output("OnHitMax", input.target, input_port(!enabled), "", 0, -1);
                counter.output("OnChangedFromMax", input.target, input_port(enabled), "", 0, -1);
            }
        }
        if (!upward_helper(input)) {
            editor::Vector destination = surface(input.partner) + phase(input.partner.pose) - phase(input.item.pose);
            if (aligned(input.item) && input.item.pose.normal.z == 1)
                destination = surface(input.item) + input.item.pose.normal * height(input.item);
            destination = destination * editor::CELL_SIZE;
            EntityDraft@ target = builder.create("info_target", input.target + "-target",
                                                  destination.x, destination.y, destination.z);
            target.keyvalue("spawnflags", "3");
        }
        if (helper_trigger(input)) emit_trigger(builder, input, true);
        emit_trigger(builder, input, false);
    }
    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.incoming_channels.length() == 0) return;
        bool enabled = input.item.property("StartEnabled", "1") != "0";
        if (input.incoming_channels.length() > 1) {
            string counter = "@daedalus_catapult_counter_" + input.item.identity;
            builder.bind_input("CONNECTION_STANDARD", true, counter, "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, counter, "Subtract", "1");
        } else {
            builder.bind_input("CONNECTION_STANDARD", true, input.target, input_port(!enabled));
            builder.bind_input("CONNECTION_STANDARD", false, input.target, input_port(enabled));
        }
    }
}
