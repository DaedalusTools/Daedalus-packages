namespace door {
    editor::Vector corridor_origin(const editor::ExportInput &in input) {
        // exporting/corridors.py::_resolve_corridor_content centers the stock export offset.
        return input.origin + editor::Vector(0, 0, 64);
    }

    bool option(const editor::ExportInput &in input, const string &in name) {
        return field(input.options, "VALVE_MANDATORY:" + name) == "1";
    }

    editor::Vector rotate(const editor::Vector &in value, double yaw) {
        double radians = yaw * math::radians_per_degree();
        return editor::Vector(value.x * cos(radians) - value.y * sin(radians),
                              value.x * sin(radians) + value.y * cos(radians), value.z);
    }

    editor::TemplateApplication application(const editor::ExportInput &in input, const string &in resource) {
        editor::TemplateApplication result;
        result.resource = "door:" + lower(resource);
        result.origin = corridor_origin(input);
        result.angles = corridor_angles(input.item);
        return result;
    }

    string stair_resource(const string &in value) {
        return value == "UP" ? "stair_up" : value == "DOWN" ? "stair_down" : "stair_flat";
    }

    string travel_resource(const string &in value) {
        return value == "UP" ? "logic_up" : "logic_down";
    }

    void append_lights(editor::ExportPlan &inout result, const editor::ExportInput &in input,
                       const CorridorSelection &in selection) {
        string selector = field(selection.fixups, "$light_temp");
        if (selector == "") return;
        int separator = selector.findFirst(":");
        if (separator <= 0) {
            result.diagnostic = "The selected corridor has an invalid light template.";
            return;
        }
        editor::TemplateApplication lights = application(input, selector.substr(0, separator));
        lights.groups = {selector.substr(separator + 1)};
        string temperature = field(selection.fixups, "$temperature");
        string material = resource::material_name(temperature == "WARM" ? "door:light_warm" :
                          temperature == "NEUTRAL" ? "door:light_neutral" : "door:light_cool");
        lights.material_replacements = {editor::Field(resource::material_name("door:light_neutral"), material)};
        result.template_applications.insertLast(lights);
    }

    bool same_surface(const editor::ExportInput &in input, int first_x, int last_x, int first_y, int last_y) {
        bool white = false, black = false;
        for (int x = first_x; x <= last_x; ++x)
            for (int y = first_y; y <= last_y; ++y) {
                uint index = uint(x * 4 + y);
                if (index >= input.surfaces.length() || !input.surfaces[index].exists) continue;
                if (input.surfaces[index].white) white = true;
                else black = true;
            }
        return white != black;
    }

    void append_dropper_section(editor::ExportPlan &inout result, const editor::ExportInput &in input,
                                const string &in group, int offset_x, int yaw) {
        editor::TemplateApplication piece = application(input, "COOP_SPAWN_CLEAN_DROPPER_UP");
        piece.groups = {group};
        piece.offset = editor::Vector(offset_x, 0, 0);
        piece.rotation = editor::Vector(0, yaw, 0);
        piece.colorpickers = true;
        piece.texture_sources = {editor::Field("METAL/BLACK_FLOOR_METAL_001A", "4x4")};
        result.template_applications.insertLast(piece);
    }

    void append_corner(editor::ExportPlan &inout result, const editor::ExportInput &in input,
                       int first_x, int first_y, int offset_x, int yaw) {
        append_dropper_section(result, input,
            same_surface(input, first_x, first_x + 1, first_y, first_y + 1) ? "single_corner" : "multi_corner",
            offset_x, yaw);
    }

    void append_dropper(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        // clean_style/items/coop_spawn/corr_up_dropper.cfg, selected 32-unit surface regions.
        append_corner(result, input, 0, 2, 0, 0);
        append_corner(result, input, 0, 0, 0, 90);
        append_corner(result, input, 6, 2, 128, 270);
        append_corner(result, input, 6, 0, 128, 180);
        if (same_surface(input, 2, 5, 2, 3))
            append_dropper_section(result, input, "single_double", 0, 0);
        else {
            append_corner(result, input, 2, 2, 0, 270);
            append_corner(result, input, 4, 2, 128, 0);
        }
        if (same_surface(input, 2, 5, 0, 1))
            append_dropper_section(result, input, "single_double", 128, 180);
        else {
            append_corner(result, input, 2, 0, 0, 180);
            append_corner(result, input, 4, 0, 128, 90);
        }
        editor::TemplateApplication clear = application(input, "CLEAR_COOP_SPAWN");
        clear.groups = {"attach_down"};
        clear.clear_source_sheet = true;
        result.template_applications.insertLast(clear);
    }

    editor::SurfaceProbes export_probes(const editor::ExportInput &in input) {
        editor::SurfaceProbes result;
        if (input.content.style != "BEE2_CLEAN" || input.item.child != "coop_entry" ||
            attachment(input.item) != "floor" || !input.item.enabled()) return result;
        for (int x = -48; x <= 176; x += 32)
            for (int y = -48; y <= 48; y += 32) {
                editor::SurfaceProbe probe;
                probe.position = corridor_origin(input) + rotate(editor::Vector(x, y, -64), corridor_angles(input.item).y);
                probe.normal = editor::Vector(0, 0, 1);
                result.probes.insertLast(probe);
            }
        return result;
    }

    void append_reservations(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        // editoritems.py::generate_collisions: retain the original occupied mount planes,
        // before corridor.py replaces the PeTI instance and changes its orientation.
        editor::CollisionSource reservation;
        reservation.origin = corridor_origin(input);
        reservation.forward = input.item.pose.forward;
        reservation.normal = input.item.pose.normal;
        editor::CollisionShape mount;
        mount.minimum = editor::Vector(-64, -64, -64);
        mount.maximum = editor::Vector(is_cooperative(input.item) ? 192 : 64, 64, -64);
        mount.contents = 253;
        mount.tag = "generated";
        if (input.item.child == "coop_exit") mount.maximum.x = 64;
        reservation.shapes.insertLast(mount);
        if (input.item.child == "coop_exit") {
            mount.minimum = editor::Vector(64, -32, -64);
            mount.maximum = editor::Vector(96, 32, -64);
            reservation.shapes.insertLast(mount);
        }
        result.collision_sources.insertLast(reservation);
        result.known_collision_reservation_contents = 511;
    }

    void configure_clean_plan(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        if (input.content.style != "BEE2_CLEAN") {
            result.diagnostic = "Door package has no corridor adapter for the selected style.";
            return;
        }
        CorridorSelection selection = select_corridor(input.content, input.item, input.options);
        if (selection.diagnostic != "") {
            result.diagnostic = selection.diagnostic;
            return;
        }
        append_reservations(result, input);
        if (is_entry(input.item)) {
            string family = input.item.child == "entry" ? "clean_sp_entrance_event" : "clean_coop_entrance_event";
            if (selection.candidate.event_family != family) {
                result.diagnostic = "The selected entrance has no supported entrance-event source.";
                return;
            }
            result.entrance_event.enabled = true;
            result.entrance_event.source = selection.candidate.instance;
            result.entrance_event.overlay = selection.candidate.event_overlay;
            result.entrance_event.fixups = selection.fixups;
        }
        if (input.item.child == "entry" || input.item.child == "exit") {
            string frame = field(selection.fixups, "$frame");
            if (frame == "door" || frame == "door_wcam") {
                editor::TemplateApplication sheet = application(input,
                    frame == "door" ? "DOOR_FRAME_CLEAN" : "DOOR_FRAME_CLEAN_WITHCAM");
                sheet.replace_source_sheet = true;
                result.template_applications.insertLast(sheet);
            } else if (frame == "remove") {
                editor::TemplateApplication sheet = application(input, "CLEAR_VOXEL");
                sheet.clear_source_sheet = true;
                sheet.groups = {selection.attachment == "floor" ? "neg_z" :
                                selection.attachment == "ceiling" ? "pos_z" : "neg_x"};
                result.template_applications.insertLast(sheet);
            } else {
                result.diagnostic = "The selected corridor has an unsupported frame declaration.";
                return;
            }
            append_lights(result, input, selection);
        } else if (input.item.child == "coop_exit" && field(selection.fixups, "$door") == "testchamber") {
            editor::TemplateApplication sheet = application(input, "DOOR_FRAME_CLEAN_WITHCAM");
            sheet.replace_source_sheet = true;
            result.template_applications.insertLast(sheet);
        } else if (input.item.child == "coop_entry" && selection.attachment == "floor") {
            append_dropper(result, input);
        } else if (input.item.child == "coop_entry" && field(selection.fixups, "$frame") == "remove") {
            editor::TemplateApplication clear = application(input, "CLEAR_COOP_SPAWN");
            clear.groups = {"attach_" + field(selection.fixups, "$attach")};
            clear.clear_source_sheet = true;
            result.template_applications.insertLast(clear);
        }
        if (input.item.child == "entry" &&
            field(selection.fixups, "$light_temp") == "CLEAN_SP_ENTRY_CORR_LIGHTS:corr_right_tubes") {
            array<int> kinds = {3, 2, 0};
            array<string> variants = {"white_gel", "orange_gel", "blue_gel"};
            for (uint index = 0; index < kinds.length(); ++index) {
                editor::PaintChoice choice;
                choice.kind = kinds[index];
                choice.variant = variants[index];
                result.paint_choices.insertLast(choice);
            }
        }
        if (input.item.child == "exit" && input.item.property("StartOpen", "1") == "1" &&
            (has_standard_sp_exit_overlay(selection.candidate.instance) ||
             lower(selection.candidate.instance) == lower(resource::engine_path("door:sp_exit_down_square")) ||
             lower(selection.candidate.instance) == lower(resource::engine_path("door:sp_exit_up_stair")))) {
            editor::MapSpawnInput command;
            command.target = "@exit_door";
            command.input = "Open";
            result.map_spawn_inputs.insertLast(command);
        }
    }

    InstanceDraft@ clean_instance(EntityBuilder@ builder, const string &in source, const string &in target,
                                  const editor::Vector &in origin, const editor::Vector &in angles,
                                  const array<editor::Field> &in fixups) {
        InstanceDraft@ result = builder.engine_instance(source, target, origin.x, origin.y, origin.z);
        set_instance_angles(result, angles);
        apply_fixups(result, fixups);
        return result;
    }

    InstanceDraft@ clean_overlay(EntityBuilder@ builder, const editor::ExportInput &in input,
                                 const CorridorSelection &in selection, const string &in source) {
        return clean_instance(builder, source, input.target, corridor_origin(input), corridor_angles(input.item),
                              selection.fixups);
    }

    bool has_standard_sp_exit_overlay(const string &in source) {
        for (int index = 1; index <= 4; ++index)
            if (lower(source) == lower(resource::engine_path("door:sp_exit_corridor_" + index))) return true;
        return false;
    }

    void append_elevator(EntityBuilder@ builder, const string &in target,
                         const editor::Vector &in origin, const array<editor::Field> &in fixups,
                         bool entrance, bool should_spawn_players, bool should_quick_start) {
        string prefix = entrance ? "door:sp_entry_elevator_" : "door:sp_exit_elevator_";
        InstanceDraft@ common = clean_instance(builder, resource::engine_path(prefix + "common"), target, origin,
                                               editor::Vector(), fixups);
        if (entrance) common.fixup("$no_player_start", should_quick_start ? "0" : "1");
        clean_instance(builder, resource::engine_path(prefix + stair_resource(field(fixups, "$stair_dir"))), target, origin,
                       editor::Vector(), fixups);
        string logic = entrance && !should_spawn_players ? "logic_no_spawn" : travel_resource(field(fixups, "$travel_dir"));
        clean_instance(builder, resource::engine_path(prefix + logic), target, origin, editor::Vector(), fixups);
    }

    void export_clean_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        CorridorSelection selection = select_corridor(input.content, input.item, input.options);
        if (selection.diagnostic != "") {
            builder.reject_export(selection.diagnostic);
            return;
        }
        array<editor::Field> primary_fixups = selection.fixups;
        if (input.item.child == "entry")
            set_field(primary_fixups, "$no_player_start", quick_start(input) ? "0" : "1");
        if (input.item.child == "exit")
            set_field(primary_fixups, "$start_open", input.item.property("StartOpen", "1"));
        if (input.item.child == "coop_exit")
            set_field(primary_fixups, "$start_locked", input.item.property("StartLocked", "0"));
        string temperature = field(primary_fixups, "$temperature");
        if (field(primary_fixups, "$light_temp") != "")
            set_field(primary_fixups, "$strip_skin", temperature == "WARM" ? "1" : temperature == "NEUTRAL" ? "2" : "0");
        string exit_folder = field(primary_fixups, "$exit_folder");
        string sign_folder = field(primary_fixups, "$exit_sign_folder");
        string fizzler_resource = field(primary_fixups, "$exit_fizzler_resource");
        string sign_resource = field(primary_fixups, "$exit_sign_resource");
        string no_sign_resource = field(primary_fixups, "$exit_no_sign_resource");
        if (input.item.child == "exit" && exit_folder != "" && fizzler_resource == "") {
            builder.reject_export("The selected corridor has no declared exit fizzler resource.");
            return;
        }
        if (input.item.child == "exit" && option(input, "exitsignage") && sign_folder != "" &&
            (sign_resource == "" || no_sign_resource == "")) {
            builder.reject_export("The selected corridor has no declared exit signage resources.");
            return;
        }
        array<editor::Field> retained;
        for (uint index = 0; index < primary_fixups.length(); ++index)
            if (fixup_key(primary_fixups[index].name) != "exit_folder" &&
                fixup_key(primary_fixups[index].name) != "exit_fizzler_resource" &&
                fixup_key(primary_fixups[index].name) != "exit_sign_resource" &&
                fixup_key(primary_fixups[index].name) != "exit_no_sign_resource" &&
                (option(input, "exitsignage") || fixup_key(primary_fixups[index].name) != "exit_sign_folder"))
                retained.insertLast(primary_fixups[index]);
        InstanceDraft@ primary = clean_instance(builder, selection.candidate.instance, input.target, corridor_origin(input),
                                                corridor_angles(input.item), retained);
        if (input.item.child == "exit" && !has_standard_sp_exit_overlay(selection.candidate.instance)) {
            primary.input_port("io", "TurnOn");
            primary.input_port("io", "TurnOff");
        }
        selection.fixups = primary_fixups;
        if (input.item.child == "entry") {
            append_elevator(builder, "elev_entry",
                            editor::Vector(-2000, 2000, 0), primary_fixups, true, input.should_spawn_players,
                            quick_start(input));
            int active_exit = -1;
            for (uint index = 0; index < input.spatial_items.length(); ++index)
                if (input.spatial_items[index].item.enabled()) {
                    if (active_exit >= 0) {
                        builder.reject_export("Clean entry requires at most one enabled exit elevator.");
                        return;
                    }
                    active_exit = int(index);
                }
            if (active_exit >= 0) {
                CorridorSelection exit_selection = select_corridor(input.content, input.spatial_items[active_exit].item,
                                                                    input.options);
                if (exit_selection.diagnostic != "") {
                    builder.reject_export(exit_selection.diagnostic);
                    return;
                }
                append_elevator(builder, "elev_exit",
                                editor::Vector(-2000, -2000, 0), exit_selection.fixups, false, false, false);
            }
            if (input.entity_variant != "") {
                string gel = input.entity_variant == "white_gel" ? "door:sp_entry_right_tubes_white_gel" :
                             input.entity_variant == "orange_gel" ? "door:sp_entry_right_tubes_orange_gel" :
                                                                    "door:sp_entry_right_tubes_blue_gel";
                clean_overlay(builder, input, selection, resource::engine_path(gel));
                clean_overlay(builder, input, selection, resource::engine_path("door:sp_entry_right_tubes_tube"));
            }
        } else if (input.item.child == "coop_entry") {
            clean_overlay(builder, input, selection, resource::engine_path("door:coop_atlas_spawn"));
            clean_instance(builder, resource::engine_path("door:coop_exit_elevator"), "",
                           editor::Vector(-2000, -2000, 0), editor::Vector(), {});
        }
        if (is_entry(input.item)) {
            editor::Vector origin = input.item.child == "entry" ? editor::Vector(-2500, -2500, 0) :
                                                                 editor::Vector(-3000, -3000, 0);
            clean_instance(builder, resource::engine_path("door:arrival_departure_transition"), "", origin,
                           editor::Vector(), {editor::Field("$arrival_video", "???"),
                                              editor::Field("$departure_video", "???")});
        }
        if ((input.item.child == "entry" || input.item.child == "exit") &&
            field(primary_fixups, "$horiz_cam") == "1" && option(input, "doorcameras"))
            clean_overlay(builder, input, selection, resource::engine_path("door:door_camera"));
        if (input.item.child == "exit") {
            if (has_standard_sp_exit_overlay(selection.candidate.instance)) {
                InstanceDraft@ receiver =
                    clean_overlay(builder, input, selection, resource::engine_path("door:sp_exit_door"));
                receiver.input_port("io", "TurnOn");
                receiver.input_port("io", "TurnOff");
            }
            if (exit_folder != "")
                clean_overlay(builder, input, selection, resource::engine_path(fizzler_resource));
            if (option(input, "exitsignage") && sign_folder != "") {
                string overlay_resource = exit_sign_endpoints(input.endpoints).length() == 0 ? sign_resource :
                                                                                              no_sign_resource;
                clean_overlay(builder, input, selection, resource::engine_path(overlay_resource));
            }
            if (input.should_spawn_players && option(input, "restartonexit"))
                clean_overlay(builder, input, selection, resource::engine_path("door:exit_preview"));
        } else if (input.item.child == "coop_exit") {
            // clean_style/items/coop_exit/vbsp_config.cfg: shared testchamber door and optional preview restart.
            if (field(primary_fixups, "$door") == "testchamber") {
                InstanceDraft@ receiver =
                    clean_overlay(builder, input, selection, resource::engine_path("door:coop_exit_door"));
                receiver.input_port("io_on", "Trigger");
                receiver.input_port("io_off", "Trigger");
                if (input.should_spawn_players && option(input, "restartonexit"))
                    clean_overlay(builder, input, selection, resource::engine_path("door:exit_preview"));
            }
        }
    }
}
