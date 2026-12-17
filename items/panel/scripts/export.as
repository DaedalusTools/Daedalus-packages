namespace panel {
    bool panel_nonnegative_integer(const string &in value) {
        uint consumed = 0;
        int64 number = parseInt(value, 10, consumed);
        return value != "" && consumed == value.length() && number >= 0;
    }

    string panel_saved_settings_diagnostic(const editor::Item &in item, bool is_flip) {
        for (uint index = 0; index < item.properties.length(); ++index) {
            string name = item.properties[index].name;
            if (item.child == "angled" &&
                ((name == "ForcePlacement" && item.properties[index].value == "0") ||
                 (name == "HelperRadius" && item.properties[index].value == "64") ||
                 (name == "UseHelperAngles" && item.properties[index].value == "0")))
                continue;
            bool supported = name == "ConnectionCount" ||
                (is_flip ? name == "StartReversed" :
                 name == "AngledPanelType" || name == "StartDeployed" ||
                 name == "Portalable" || name == "AngledPanelAnimation");
            if (!supported)
                return "Panel has unsupported saved setting: " + name;
        }
        for (uint index = 0; index < item.state.length(); ++index)
            if (item.state[index].name != "errors" ||
                !panel_nonnegative_integer(item.state[index].value))
                return "Panel has unsupported saved behavior settings.";
        if (!panel_nonnegative_integer(item.property("ConnectionCount", "0")))
            return "Panel ConnectionCount must be a nonnegative integer.";
        return "";
    }

    editor::ResourceRequests panel_templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        result.resources = {
            "panel:templates_angled_pan_90",
            "panel:templates_angled_pan_coll"
        };
        return result;
    }

    array<string> overlay_free_instance_resources() {
        return {
            "panel:instances_clean_items_panel_angled",
            "panel:instances_clean_items_panel_clear",
            "panel:instances_clean_items_panel_flip",
            "panel:instances_clean_static_panel_00_glass",
            "panel:instances_clean_static_panel_30_glass",
            "panel:instances_clean_static_panel_30_surf",
            "panel:instances_clean_static_panel_45_glass",
            "panel:instances_clean_static_panel_45_surf",
            "panel:instances_clean_static_panel_60_glass",
            "panel:instances_clean_static_panel_60_surf",
            "panel:instances_clean_static_panel_90_glass",
            "panel:instances_clean_static_panel_90_surf"
        };
    }

    editor::ExportPlan angled_export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.overlay_free_sources = overlay_free_instance_resources();
        result.diagnostic = panel_saved_settings_diagnostic(input.item, false);
        if (result.diagnostic != "")
            return result;
        if (input.item.property("ConnectionCount", "0") != "" + input.incoming_channels.length())
            result.diagnostic = "Panel ConnectionCount must match its standard input connections.";
        else if (input.content.style != "BEE2_CLEAN")
            result.diagnostic = "Angled panels require the selected Clean panel resources.";
        else if (input.item.subtype != -1 && input.item.subtype != 0)
            result.diagnostic = "Angled panels have no alternate subtype.";
        else if (input.item.render_angles != editor::Vector())
            result.diagnostic = "Angled panels do not support render-angle overrides.";
        else if (input.outgoing_channels.length() != 0)
            result.diagnostic = "Angled panels have no output signal.";
        else {
            for (uint index = 0; index < input.incoming_channels.length(); ++index)
                if (input.incoming_channels[index] != "CONNECTION_STANDARD")
                    result.diagnostic = "Angled panels accept only standard input signals.";
            string deployed = input.item.property("StartDeployed", "1");
            string angle = input.item.property("AngledPanelType", "angle_45");
            if (deployed != "0" && deployed != "1")
                result.diagnostic = "Angled panel StartDeployed must be zero or one.";
            if (input.item.property("Portalable", "1") != "0" &&
                input.item.property("Portalable", "1") != "1")
                result.diagnostic = "Angled panel Portalable must be zero or one.";
            if (angle_index(angle) < 0)
                result.diagnostic = "Angled panel angle must be one of angle_90, angle_60, angle_45, or angle_30.";
            if (result.diagnostic == "" &&
                (input.incoming_channels.length() != 0 || deployed == "1")) {
                array<string> degrees = {"90", "60", "45", "30"};
                string group = input.incoming_channels.length() == 0 ? "static_" : "dynamic_";
                string diagnostic = append_panel_collision(result, input, group + degrees[angle_index(angle)]);
                if (diagnostic != "")
                    result.diagnostic = diagnostic;
            }
        }
        return result;
    }

    editor::ExportPlan clear_export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        // PanelExport::build uses EmbeddedGeometry::OMIT for both solid and glass panels.
        result.embedded = false;
        result.overlay_free_sources = overlay_free_instance_resources();
        result.diagnostic = panel_saved_settings_diagnostic(input.item, false);
        if (result.diagnostic != "")
            return result;
        if (input.item.property("ConnectionCount", "0") != "" + input.incoming_channels.length())
            result.diagnostic = "Panel ConnectionCount must match its standard input connections.";
        else if (input.content.style != "BEE2_CLEAN")
            result.diagnostic = "Clear panels require the selected Clean static-panel resources.";
        else if (input.item.subtype != -1 && input.item.subtype != 0)
            result.diagnostic = "Clear panels have no alternate subtype.";
        else if (input.item.render_angles != editor::Vector())
            result.diagnostic = "Clear panels do not support render-angle overrides.";
        else if (input.outgoing_channels.length() != 0)
            result.diagnostic = "Clear panels have no output signal.";
        else {
            for (uint index = 0; index < input.incoming_channels.length(); ++index)
                if (input.incoming_channels[index] != "CONNECTION_STANDARD")
                    result.diagnostic = "Clear panels accept only standard input signals.";
            if (input.item.property("StartDeployed", "1") != "0" &&
                input.item.property("StartDeployed", "1") != "1")
                result.diagnostic = "Clear panel StartDeployed must be zero or one.";
            if (input.item.property("Portalable", "1") != "0" &&
                input.item.property("Portalable", "1") != "1")
                result.diagnostic = "Clear panel Portalable must be zero or one.";
            string angle = input.item.property("AngledPanelType", "angle_45");
            if (angle_index(angle) < 0)
                result.diagnostic = "Clear panel angle must be one of angle_90, angle_60, angle_45, or angle_30.";
            if (result.diagnostic == "" &&
                (input.incoming_channels.length() != 0 || input.item.property("StartDeployed", "1") == "1")) {
                array<string> degrees = {"90", "60", "45", "30"};
                string group = input.incoming_channels.length() == 0 ? "static_" : "dynamic_";
                string diagnostic = append_panel_collision(result, input, group + degrees[angle_index(angle)]);
                if (diagnostic != "")
                    result.diagnostic = diagnostic;
            }
        }
        return result;
    }

    editor::ExportPlan flip_export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.overlay_free_sources = overlay_free_instance_resources();
        result.diagnostic = panel_saved_settings_diagnostic(input.item, true);
        if (result.diagnostic != "")
            return result;
        if (input.content.style != "BEE2_CLEAN")
            result.diagnostic = "Flip panels require the selected Clean panel resources.";
        else if (input.item.subtype != -1 && input.item.subtype != 0)
            result.diagnostic = "Flip panels have no alternate subtype.";
        else if (input.item.render_angles != editor::Vector())
            result.diagnostic = "Flip panels do not support render-angle overrides.";
        else if (input.outgoing_channels.length() != 0)
            result.diagnostic = "Flip panels have no output signal.";
        else if (input.item.property("StartReversed", "0") != "0" &&
                 input.item.property("StartReversed", "0") != "1")
            result.diagnostic = "Flip panel StartReversed must be zero or one.";
        else {
            for (uint index = 0; index < input.incoming_channels.length(); ++index)
                if (input.incoming_channels[index] != "CONNECTION_STANDARD")
                    result.diagnostic = "Flip panels accept only standard input signals.";
            if (input.item.property("ConnectionCount", "0") != "" + input.incoming_channels.length())
                result.diagnostic = "Flip panel ConnectionCount must match its standard input connections.";
        }
        return result;
    }

    editor::FinalTileQueries angled_tile_queries(const editor::ExportInput &in input) {
        return angled_source_tile_queries(input);
    }

    editor::FinalTileQueries flip_tile_queries(const editor::ExportInput &in input) {
        return flip_source_tile_queries(input);
    }

    editor::FinalTileEdits angled_finish_tiles(const editor::FinalTileInput &in input) {
        string angle = input.item.property("AngledPanelType", "angle_45");
        if (angle_index(angle) < 0) {
            editor::FinalTileEdits result;
            result.diagnostic = "Angled panel final tiles require a supported semantic angle.";
            return result;
        }
        array<int> degrees = {90, 60, 45, 30};
        return panel_finish_tiles(input, false, input.item.property("ConnectionCount", "0") != "0",
                                  degrees[angle_index(angle)], input.item.property("StartDeployed", "1") != "0");
    }

    editor::FinalTileEdits flip_finish_tiles(const editor::FinalTileInput &in input) {
        return panel_finish_tiles(input, true, input.item.property("ConnectionCount", "0") != "0",
                                  0, true);
    }

    void orient(InstanceDraft@ instance, const editor::ExportInput &in input) {
        instance.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y),
                             int(input.item.pose.forward.z), int(input.item.pose.normal.x),
                             int(input.item.pose.normal.y), int(input.item.pose.normal.z));
    }

    void add_panel_instance(EntityBuilder@ builder, const editor::ExportInput &in input,
                            const string &in resource, bool is_moving) {
        InstanceDraft@ instance = builder.instance("panel:" + resource, input.target,
                                                   input.origin.x, input.origin.y, input.origin.z);
        orient(instance, input);
        if (!is_moving)
            return;
        instance.fixup("$connectioncount", "" + input.incoming_channels.length());
        instance.fixup("$start_deployed", input.item.property("StartDeployed", "1"));
        array<string> animations = {
            "ramp_90_deg_open", "ramp_60_deg_open", "ramp_45_deg_open", "ramp_30_deg_open"
        };
        string angle = input.item.property("AngledPanelType", "angle_45");
        if (angle_index(angle) >= 0)
            instance.fixup("$animation", animations[angle_index(angle)]);
        // The saved angle selects the animation whose Clean motion defines the arms.
        EntityDraft@ startup = builder.create("logic_auto", "", input.origin.x, input.origin.y, input.origin.z);
        startup.keyvalue("spawnflags", "1");
        startup.output("OnMapSpawn", input.target, "instance:model_arms;SetAnimation",
                       animations[angle_index(angle)], 0, 1);
        if (input.item.property("StartDeployed", "1") == "0")
            // Selected angled_pan/glass_pan Motion and GlobalInput defer playback until animation selection.
            startup.output("OnMapSpawn", input.target, "instance:model_arms;SetPlaybackRate", "-1", 0.01, 1);
        if (input.incoming_channels.length() > 1) {
            bool starts_deployed = input.item.property("StartDeployed", "1") == "1";
            EntityDraft@ counter = builder.create("math_counter", input.target + "-input_counter",
                                                  input.origin.x, input.origin.y, input.origin.z);
            counter.keyvalue("min", "0");
            counter.keyvalue("max", "" + input.incoming_channels.length());
            counter.keyvalue("startvalue", "0");
            counter.keyvalue("StartDisabled", "0");
            counter.output("OnHitMax", input.target, starts_deployed ?
                           "instance:model_arms;FireUser1" : "instance:model_arms;FireUser2", "", 0, -1);
            counter.output("OnChangedFromMax", input.target, starts_deployed ?
                           "instance:model_arms;FireUser2" : "instance:model_arms;FireUser1", "", 0, -1);
        }
    }

    void add_panel_surface_entity(EntityBuilder@ builder, const editor::ExportInput &in input,
                                  bool is_moving, int angle_degrees) {
        string target = input.target + "-panel_surface";
        editor::Vector entity_origin = input.origin;
        bool is_rotated = is_moving && input.item.property("StartDeployed", "1") == "1";
        if (is_rotated)
            entity_origin = entity_origin + panel_local_vector(input.item, editor::Vector(-64, 0, -64));
        EntityDraft@ surface = builder.create(is_moving ? "func_brush" : "func_detail", target,
                                              entity_origin.x, entity_origin.y, entity_origin.z);
        if (!is_moving)
            return;
        surface.keyvalue("parentname", input.target + "-model_arms");
        surface.keyvalue("parent_attachment_point", "panel_attach");
        if (!is_rotated)
            return;
        editor::Vector rotation_axis = input.item.pose.normal.cross(input.item.pose.forward) * -1;
        editor::Vector angles = panel_inverse_angles(rotation_axis, angle_degrees);
        surface.angles(angles.x, angles.y, angles.z);
    }

    void clear_export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (input.content.style != "BEE2_CLEAN")
            return;
        string resource = "instances_clean_items_panel_clear";
        bool is_moving = input.incoming_channels.length() != 0;
        if (!is_moving) {
            if (input.item.property("StartDeployed", "1") == "0") {
                resource = "instances_clean_static_panel_00_glass";
            } else {
                array<string> static_resources = {
                    "instances_clean_static_panel_90_glass", "instances_clean_static_panel_60_glass",
                    "instances_clean_static_panel_45_glass", "instances_clean_static_panel_30_glass"
                };
                string angle = input.item.property("AngledPanelType", "angle_45");
                if (angle_index(angle) < 0)
                    return;
                resource = static_resources[angle_index(angle)];
            }
        }
        add_panel_instance(builder, input, resource, is_moving);
    }

    void angled_export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (input.content.style != "BEE2_CLEAN")
            return;
        bool is_moving = input.incoming_channels.length() != 0;
        bool is_deployed = input.item.property("StartDeployed", "1") != "0";
        string angle = input.item.property("AngledPanelType", "angle_45");
        if (angle_index(angle) < 0)
            return;
        array<int> degrees = {90, 60, 45, 30};
        string resource = "instances_clean_items_panel_angled";
        if (!is_moving) {
            if (!is_deployed) {
                add_panel_surface_entity(builder, input, false, 0);
                return;
            }
            array<string> static_resources = {
                "instances_clean_static_panel_90_surf", "instances_clean_static_panel_60_surf",
                "instances_clean_static_panel_45_surf", "instances_clean_static_panel_30_surf"
            };
            resource = static_resources[angle_index(angle)];
        }
        add_panel_instance(builder, input, resource, is_moving);
        if (is_moving || is_deployed)
            add_panel_surface_entity(builder, input, is_moving, degrees[angle_index(angle)]);
    }

    void flip_export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        string target = input.target + "-flipping_panel";
        string reverse_target = input.target + "-flipping_panel_reverse";
        editor::Vector center = input.origin + panel_local_vector(input.item, editor::Vector(0, 0, -64));
        editor::Vector pivot = input.origin + panel_local_vector(input.item, editor::Vector(0, 0, -68));
        editor::Vector side = input.item.pose.normal.cross(input.item.pose.forward);
        bool starts_reversed = input.item.property("StartReversed", "0") == "1";
        int axis_flag = side.x != 0 ? 64 : side.y != 0 ? 128 : 0;
        int spawn_flags = 32 + axis_flag + (starts_reversed ? 2 : 0);

        InstanceDraft@ body = builder.instance("panel:instances_clean_items_panel_flip", input.target,
                                               input.origin.x, input.origin.y, input.origin.z);
        orient(body, input);
        body.fixup("$connectioncount", "" + input.incoming_channels.length());
        body.fixup("$start_reversed", starts_reversed ? "1" : "0");

        EntityDraft@ door = builder.create("func_door_rotating", target, pivot.x, pivot.y, pivot.z);
        door.keyvalue("speed", "380");
        door.keyvalue("noise1", "World.a3JumpIntroRotatingPanelTravel");
        door.keyvalue("noise2", "World.a3JumpIntroRotatingPanelArrive");
        door.keyvalue("wait", "-1");
        door.keyvalue("distance", "180");
        door.keyvalue("spawnflags", "" + spawn_flags);

        editor::Vector reverse_angles = panel_inverse_angles(side * -1, 180);
        EntityDraft@ reverse = builder.create("func_brush", reverse_target, pivot.x, pivot.y, pivot.z);
        reverse.angles(reverse_angles.x, reverse_angles.y, reverse_angles.z);
        reverse.keyvalue("parentname", target);

        editor::Vector helper_up = input.item.pose.normal.z != 0 ? editor::Vector(1, 0, 0) :
                                                                   editor::Vector(0, 0, 1);
        EntityDraft@ helper = builder.create("info_placement_helper", input.target + "-placement_helper",
                                             center.x, center.y, center.z);
        helper.orientation(int(input.item.pose.normal.x), int(input.item.pose.normal.y),
                           int(input.item.pose.normal.z), int(helper_up.x), int(helper_up.y), int(helper_up.z));
        helper.keyvalue("force_placement", "0");
        helper.keyvalue("snap_to_helper_angles", "0");
        helper.keyvalue("radius", "64");
        helper.keyvalue("attach_target_name", target);

        if (input.incoming_channels.length() > 1) {
            EntityDraft@ counter = builder.create("math_counter", input.target + "-input_counter",
                                                  pivot.x, pivot.y, pivot.z);
            counter.keyvalue("min", "0");
            counter.keyvalue("max", "" + input.incoming_channels.length());
            counter.keyvalue("startvalue", "0");
            counter.keyvalue("StartDisabled", "0");
            counter.output("OnUser2", "!self", "Add", "1", 0, -1);
            counter.output("OnUser1", "!self", "Subtract", "1", 0, -1);
            counter.output("OnHitMax", target, "Open", "", 0, -1);
            counter.output("OnChangedFromMax", target, "Close", "", 0, -1);
        }
    }

    void panel_export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.incoming_channels.length() == 0)
            return;
        bool starts_deployed = input.item.property("StartDeployed", "1") != "0";
        if (input.incoming_channels.length() > 1) {
            builder.bind_input("CONNECTION_STANDARD", true, input.target + "-input_counter", "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, input.target + "-input_counter", "Subtract", "1");
            return;
        }
        builder.bind_input("CONNECTION_STANDARD", true, input.target,
                           starts_deployed ? "instance:model_arms;FireUser1" : "instance:model_arms;FireUser2");
        builder.bind_input("CONNECTION_STANDARD", false, input.target,
                           starts_deployed ? "instance:model_arms;FireUser2" : "instance:model_arms;FireUser1");
    }

    void flip_export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.incoming_channels.length() == 0)
            return;
        if (input.incoming_channels.length() > 1) {
            builder.bind_input("CONNECTION_STANDARD", true, input.target + "-input_counter", "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, input.target + "-input_counter", "Subtract", "1");
        } else {
            builder.bind_input("CONNECTION_STANDARD", true, input.target + "-flipping_panel", "Open");
            builder.bind_input("CONNECTION_STANDARD", false, input.target + "-flipping_panel", "Close");
        }
    }
}
