namespace door {
    int saved_variant(const editor::ExportInput &in input) {
        string value = input.item.saved("DoorInstanceID", "");
        return value == "" ? -1 : int(parseInt(value));
    }

    int primary_variant_count(const editor::ExportInput &in input) {
        if (input.item.child == "entry") return 7;
        if (input.item.child == "coop_entry") return 1;
        return 4;
    }

    int frame_instance_index(const editor::ExportInput &in input) {
        if (input.item.child == "coop_entry") return -1;
        int color_offset = input.backing_face_is_portalable ? 2 : 1;
        if (is_entry(input.item))
            return int(input.item.source_instances.length()) - color_offset - 3;
        return int(input.item.source_instances.length()) - color_offset;
    }

    void set_instance_angles(InstanceDraft@ instance, const editor::Vector &in angles) {
        instance.angles(angles.x, angles.y, angles.z);
    }

    InstanceDraft@ engine_instance(EntityBuilder@ builder, const editor::ExportInput &in input, int index,
                                   const editor::Vector &in origin, const string &in target = "") {
        return builder.engine_instance(input.item.source_instances[index], target, origin.x, origin.y, origin.z);
    }

    void append_frame(EntityBuilder@ builder, const editor::ExportInput &in input) {
        int index = frame_instance_index(input);
        if (index < 0) return;
        editor::Vector origin = input.item.pose.cell * 128 + editor::Vector(64, 64, 64);
        InstanceDraft@ frame = engine_instance(builder, input, index, origin);
        set_instance_angles(frame, input.item.angles);
    }

    bool quick_start(const editor::ExportInput &in input) {
        // Exports $no_player_start; the project controls the shortcut.
        return input.should_spawn_players && field(input.options, "quick_start", "0") == "1";
    }

    void append_auxiliary(EntityBuilder@ builder, const editor::ExportInput &in input, int index,
                          const editor::Vector &in origin, bool no_player_start, bool transition) {
        InstanceDraft@ auxiliary = engine_instance(builder, input, index, origin);
        if (no_player_start)
            auxiliary.fixup("$no_player_start", quick_start(input) ? "0" : "1");
        if (transition) {
            auxiliary.fixup("$arrival_video", "???");
            auxiliary.fixup("$departure_video", "???");
        }
    }

    string door_input(const editor::ExportInput &in input, bool active) {
        if (input.item.child == "coop_exit" && input.content.style == "BEE2_CLEAN")
            return active ? "instance:io_on;Trigger" : "instance:io_off;Trigger";
        return active ? "instance:io;TurnOn" : "instance:io;TurnOff";
    }

    void append_input_counter(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (!is_exit(input.item) || input.incoming_channels.length() <= 1) return;
        EntityDraft@ counter = builder.create("math_counter", input.target + "-input_counter",
                                              input.origin.x, input.origin.y, input.origin.z);
        counter.keyvalue("min", "0");
        counter.keyvalue("max", "" + input.incoming_channels.length());
        counter.keyvalue("startvalue", "0");
        counter.keyvalue("StartDisabled", "0");
        counter.output("OnHitMax", input.target, door_input(input, true), "", 0, -1);
        counter.output("OnChangedFromMax", input.target, door_input(input, false), "", 0, -1);
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        int selected = saved_variant(input);
        int count = int(input.item.source_instances.length());
        int expected_count = primary_variant_count(input);
        if (selected < 0 || selected >= expected_count) {
            result.diagnostic = "Door export requires a persistent, in-range DoorInstanceID.";
            return result;
        }
        int minimum_instances = is_entry(input.item) ? 12 : 6;
        if (input.item.child == "coop_entry") minimum_instances = 5;
        if (count < minimum_instances) {
            result.diagnostic = "Door export requires its complete ordered instance list.";
            return result;
        }
        for (uint index = 0; index < input.outgoing_channels.length(); ++index) {
            if (input.outgoing_channels[index] != pair_relationship()) {
                result.diagnostic = "Door items do not emit outgoing connections.";
                return result;
            }
        }
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (!is_exit(input.item) || input.incoming_channels[index] != "CONNECTION_STANDARD") {
                result.diagnostic = "Door inputs support only standard exit-door connections.";
                return result;
            }
        result.embedded = input.item.enabled();
        if (input.item.enabled() && input.item.child == "exit") {
            array<editor::GeneratedEndpoint> signs = exit_sign_endpoints(input.endpoints);
            editor::Vector phase(input.item.pose.phase_x * 32, input.item.pose.phase_y * 32,
                                 input.item.pose.phase_z * 32);
            for (uint index = 0; index < signs.length(); ++index) {
                editor::Overlay overlay;
                overlay.material = resource::material_name(index == 0 ? "door.exit:exit_sign" : "door.exit:exit_arrow");
                overlay.center = (signs[index].first + signs[index].second) * 64 - phase;
                overlay.normal = endpoint_surface_normal(signs[index]);
                overlay.forward = index == 0 ? surface_basis(overlay.normal)[1] : signs[index].normal * -1;
                overlay.dimensions = editor::Vector(32, 32, 0);
                overlay.start_v = 1;
                overlay.end_v = 0;
                result.overlays.insertLast(overlay);
            }
        }
        if (input.item.enabled() && input.content.style != "") configure_clean_plan(result, input);
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (!input.item.enabled()) return;
        if (input.content.style != "") {
            export_clean_entities(builder, input);
            append_input_counter(builder, input);
            return;
        }
        int selected = saved_variant(input);
        editor::Vector primary_angles = input.item.angles + input.item.render_angles;
        InstanceDraft@ primary = engine_instance(builder, input, selected, input.origin, input.target);
        set_instance_angles(primary, primary_angles);
        if (input.item.child == "entry")
            primary.fixup("$no_player_start", quick_start(input) ? "0" : "1");
        if (is_exit(input.item)) {
            if (input.item.child == "exit") primary.fixup("$start_open", input.item.property("StartOpen", "1"));
            else primary.fixup("$start_locked", input.item.property("StartLocked", "0"));
            primary.input_port("io", "TurnOn");
            primary.input_port("io", "TurnOff");
        }
        append_input_counter(builder, input);
        append_frame(builder, input);

        int count = int(input.item.source_instances.length());
        if (input.item.child == "entry") {
            append_auxiliary(builder, input, count - 3, editor::Vector(-2000, 2000, 0), true, false);
            append_auxiliary(builder, input, count - 2, editor::Vector(-2000, -2000, 0), false, false);
            append_auxiliary(builder, input, count - 1, editor::Vector(-2500, -2500, 0), false, true);
        } else if (input.item.child == "coop_entry") {
            append_auxiliary(builder, input, count - 2, editor::Vector(-2000, -2000, 0), false, false);
            append_auxiliary(builder, input, count - 1, editor::Vector(-3000, -3000, 0), false, true);
        }
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (!is_exit(input.item)) return;
        if (input.incoming_channels.length() > 1) {
            builder.bind_input("CONNECTION_STANDARD", true, input.target + "-input_counter", "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, input.target + "-input_counter", "Subtract", "1");
            return;
        }
        builder.bind_input("CONNECTION_STANDARD", true, input.target, door_input(input, true));
        builder.bind_input("CONNECTION_STANDARD", false, input.target, door_input(input, false));
    }
}
