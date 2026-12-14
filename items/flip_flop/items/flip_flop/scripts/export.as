namespace flip_flop {
    enum FlipFlopExportConstants {
        KNOWN_COLLISION_CONTENTS = 511,
        COUNTER_MINIMUM = 0,
        COUNTER_START_VALUE = 0,
        COUNTER_ENABLED = 0,
        PLAYER_STATE_A_DISABLED = 0,
        PLAYER_STATE_B_ENABLED = 1,
        DEFAULT_HANDLE_STATE = 4,
        INSTANCE_TOGGLE_DELAY_MS = 10,
        START_TOGGLE_DELAY_MS = 200
    }

    bool nonnegative_integer(const string &in value) {
        if (value == "")
            return false;
        for (uint index = 0; index < value.length(); ++index)
            if (value[index] < 48 || value[index] > 57)
                return false;
        uint first_significant = 0;
        while (first_significant + 1 < value.length() && value[first_significant] == 48)
            ++first_significant;
        string normalized = value.substr(first_significant, value.length() - first_significant);
        int parsed = parseInt(value);
        return parsed >= 0 && normalized == "" + parsed;
    }

    string validate_saved_item(const editor::Item &in item) {
        if (item.handle_state != DEFAULT_HANDLE_STATE ||
            item.render_angles.x != 0 || item.render_angles.y != 0 || item.render_angles.z != 0)
            return "Flip-flop has unsupported saved placement state.";
        for (uint index = 0; index < item.properties.length(); ++index) {
            string name = item.properties[index].name;
            if (name != "ConnectionCount" && name != "StartEnabled")
                return "Flip-flop has an unsupported saved property.";
        }
        for (uint index = 0; index < item.state.length(); ++index) {
            string name = item.state[index].name;
            string value = item.state[index].value;
            if (name != "errors" || !nonnegative_integer(value))
                return "Flip-flop has unsupported saved instance or family state.";
        }
        return "";
    }

    string validation_error(const editor::ExportInput &in input) {
        if (input.item.subtype != -1 && input.item.subtype != 0)
            return "Flip-flop saved subtype is unsupported.";
        string saved_item_error = validate_saved_item(input.item);
        if (saved_item_error != "")
            return saved_item_error;
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] != "CONNECTION_STANDARD")
                return "Flip-flop supports standard signal inputs only.";
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_STANDARD")
                return "Flip-flop supports standard signal outputs only.";

        if (input.item.property("ConnectionCount", "0") != "" + input.incoming_channels.length())
            return "Flip-flop saved connection count does not match its inputs.";
        string start_enabled = input.item.property("StartEnabled", "0");
        if (start_enabled != "0" && start_enabled != "1")
            return "Flip-flop saved start-enabled property is invalid.";
        return "";
    }

    string counter_target(const editor::ExportInput &in input) {
        return "@daedalus_flip_flop_counter_" + input.item.identity;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_contents = KNOWN_COLLISION_CONTENTS;
        result.diagnostic = validation_error(input);
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        string error = validation_error(input);
        if (error != "") {
            builder.reject_export(error);
            return;
        }

        EntityDraft@ manager = builder.create("logic_coop_manager", input.target,
                                              input.origin.x, input.origin.y, input.origin.z);
        // flip_flop/vbsp_config.cfg replaces the placeholder with this manager and these state transitions.
        manager.keyvalue("DefaultPlayerStateA", "" + PLAYER_STATE_A_DISABLED);
        manager.keyvalue("DefaultPlayerStateB", "" + PLAYER_STATE_B_ENABLED);
        manager.output("OnChangeToAllTrue", "!self", "SetStateBFalse", "", 0, -1);
        manager.output("OnChangeToAllFalse", "!self", "SetStateBTrue", "", 0, -1);

        uint incoming_count = input.incoming_channels.length();
        if (incoming_count > 1) {
            // The source Enable_Cmd used connections.py's max-count AND counter before ToggleStateA.
            EntityDraft@ counter = builder.create("math_counter", counter_target(input),
                                                  input.origin.x, input.origin.y, input.origin.z);
            counter.keyvalue("min", "" + COUNTER_MINIMUM);
            counter.keyvalue("max", "" + incoming_count);
            counter.keyvalue("startvalue", "" + COUNTER_START_VALUE);
            counter.keyvalue("StartDisabled", "" + COUNTER_ENABLED);
            counter.output("OnHitMax", input.target, "ToggleStateA", "",
                           INSTANCE_TOGGLE_DELAY_MS / 1000.0, -1);
        }

        if (input.item.property("StartEnabled", "0") == "1") {
            string start_target = "@daedalus_flip_flop_start_" + input.item.identity;
            EntityDraft@ start = builder.create("logic_auto", start_target,
                                                input.origin.x, input.origin.y, input.origin.z);
            start.keyvalue("spawnflags", "1");
            start.output("OnMapSpawn", input.target, "ToggleStateA", "",
                         START_TOGGLE_DELAY_MS / 1000.0, -1);
        }
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (validation_error(input) != "")
            return;

        uint incoming_count = input.incoming_channels.length();
        if (incoming_count == 1) {
            builder.bind_input("CONNECTION_STANDARD", true, input.target, "ToggleStateA", "",
                               INSTANCE_TOGGLE_DELAY_MS / 1000.0);
        } else if (incoming_count > 1) {
            string counter = counter_target(input);
            builder.bind_input("CONNECTION_STANDARD", true, counter, "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, counter, "Subtract", "1");
        }
        builder.bind_output("CONNECTION_STANDARD", true, input.target, "OnChangeToAllTrue");
        builder.bind_output("CONNECTION_STANDARD", false, input.target, "OnChangeToAllFalse");
    }
}
