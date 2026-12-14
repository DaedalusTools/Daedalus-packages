namespace set_reset_logic {
    enum ExportConstants {
        ROLE_INPUT_A = 0,
        ROLE_INPUT_B = 1,
        ROLE_LATCH = 2,
        INVALID_ROLE = -1,
        MAX_COUNTER_INPUTS = 2147483647,
        KNOWN_COLLISION_CONTENTS = 511,
        IMMEDIATE_DELAY_MILLISECONDS = 0,
        NO_INPUTS = 0,
        ONE_INPUT = 1,
        MULTIPLE_INPUTS = 2,
        COUNTER_MINIMUM = 0,
        COUNTER_START_VALUE = 0,
        COUNTER_ENABLED = 0,
        RELAY_SPAWNFLAGS = 0,
        RELAY_START_DISABLED = 0,
        MANAGER_STATE_A_DISABLED = 0,
        MANAGER_STATE_A_ENABLED = 1,
        MANAGER_STATE_B_DISABLED = 0,
        STARTUP_SPAWNFLAGS = 1,
        STARTUP_FIRE_COUNT = 1,
        UNLIMITED_FIRE_COUNT = -1
    }

    int role_from_value(const string &in value) {
        if (value == "A") return ROLE_INPUT_A;
        if (value == "B") return ROLE_INPUT_B;
        if (value == "LATCH") return ROLE_LATCH;
        return INVALID_ROLE;
    }

    int selected_role(const editor::Item &in item) {
        int role = role_from_value(item.property("InputRole", "A"));
        if (item.subtype < -1 || (item.subtype >= 0 && item.subtype != role))
            return INVALID_ROLE;
        return role;
    }

    string validation_error(const editor::ExportInput &in input) {
        if (input.item.child != "set_reset_logic" || input.item.type != "logic.set_reset_logic")
            return "Set/reset logic item type is unsupported.";

        int role = selected_role(input.item);
        if (role == INVALID_ROLE)
            return "Set/reset logic saved InputRole or subtype is invalid.";
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_STANDARD")
                return "Set/reset logic supports standard signal outputs only.";

        for (uint index = 0; index < input.incoming_channels.length(); ++index) {
            string channel = input.incoming_channels[index];
            if (role == ROLE_LATCH) {
                if (channel != "A" && channel != "B")
                    return "Set/reset latch supports authored A and B signal inputs only.";
            } else if (channel != "CONNECTION_STANDARD") {
                return "Set/reset input adapters support standard signal inputs only.";
            }
        }
        if (input.incoming_channels.length() > MAX_COUNTER_INPUTS)
            return "Set/reset logic fan-in exceeds the supported counter range.";

        if (role == ROLE_LATCH) {
            string start_enabled = input.item.property("StartEnabled", "0");
            if (start_enabled != "0" && start_enabled != "1")
                return "Set/reset latch saved StartEnabled state is invalid.";
        }
        return "";
    }

    string channel_counter_target(const editor::ExportInput &in input, const string &in suffix) {
        return input.target + suffix;
    }

    uint count_channel(const editor::ExportInput &in input, const string &in channel) {
        uint count = 0;
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] == channel)
                ++count;
        return count;
    }

    EntityDraft@ create_counter(EntityBuilder@ builder, const editor::ExportInput &in input,
                                const string &in target, uint maximum) {
        EntityDraft@ counter = builder.create("math_counter", target, input.origin.x, input.origin.y, input.origin.z);
        counter.keyvalue("min", "" + COUNTER_MINIMUM);
        counter.keyvalue("max", "" + maximum);
        counter.keyvalue("startvalue", "" + COUNTER_START_VALUE);
        counter.keyvalue("StartDisabled", "" + COUNTER_ENABLED);
        return counter;
    }

    void add_adapter_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        uint input_count = input.incoming_channels.length();
        if (input_count == ONE_INPUT) {
            EntityDraft@ activate = builder.create("logic_relay", input.target + "_active",
                                                   input.origin.x, input.origin.y, input.origin.z);
            EntityDraft@ deactivate = builder.create("logic_relay", input.target + "_inactive",
                                                     input.origin.x, input.origin.y, input.origin.z);
            activate.keyvalue("spawnflags", "" + RELAY_SPAWNFLAGS);
            activate.keyvalue("StartDisabled", "" + RELAY_START_DISABLED);
            deactivate.keyvalue("spawnflags", "" + RELAY_SPAWNFLAGS);
            deactivate.keyvalue("StartDisabled", "" + RELAY_START_DISABLED);
        } else if (input_count >= MULTIPLE_INPUTS) {
            create_counter(builder, input, channel_counter_target(input, "_and_inputs"), input_count);
        }
    }

    void add_latch_input_counter(EntityBuilder@ builder, const editor::ExportInput &in input,
                                 uint count, const string &in suffix, const string &in manager_input) {
        if (count < MULTIPLE_INPUTS)
            return;
        EntityDraft@ counter = create_counter(builder, input, channel_counter_target(input, suffix), count);
        counter.output("OnHitMax", input.target, manager_input, "",
                       IMMEDIATE_DELAY_MILLISECONDS / 1000.0,
                       UNLIMITED_FIRE_COUNT);
    }

    void add_latch_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        int start_enabled = input.item.property("StartEnabled", "0") == "1"
            ? MANAGER_STATE_A_ENABLED
            : MANAGER_STATE_A_DISABLED;
        EntityDraft@ manager = builder.create("logic_coop_manager", input.target,
                                              input.origin.x, input.origin.y, input.origin.z);
        manager.keyvalue("DefaultPlayerStateA", "" + start_enabled);
        manager.keyvalue("DefaultPlayerStateB", "" + MANAGER_STATE_B_DISABLED);
        // sr_latch.vmf guards state transitions with player state B; vbsp_config.cfg initializes B at spawn.
        manager.output("OnChangeToAllTrue", "!self", "FireUser2", "",
                       IMMEDIATE_DELAY_MILLISECONDS / 1000.0,
                       UNLIMITED_FIRE_COUNT);
        manager.output("OnChangeToAllFalse", "!self", "FireUser1", "",
                       IMMEDIATE_DELAY_MILLISECONDS / 1000.0,
                       UNLIMITED_FIRE_COUNT);
        manager.output("OnChangeToAllTrue", "!self", "SetStateBFalse", "",
                       IMMEDIATE_DELAY_MILLISECONDS / 1000.0,
                       UNLIMITED_FIRE_COUNT);
        manager.output("OnChangeToAllFalse", "!self", "SetStateBTrue", "",
                       IMMEDIATE_DELAY_MILLISECONDS / 1000.0,
                       UNLIMITED_FIRE_COUNT);

        EntityDraft@ startup = builder.create("logic_auto", input.target + "_startup",
                                              input.origin.x, input.origin.y, input.origin.z);
        startup.keyvalue("spawnflags", "" + STARTUP_SPAWNFLAGS);
        startup.output("OnMapSpawn", input.target, "SetStateBTrue", "",
                       IMMEDIATE_DELAY_MILLISECONDS / 1000.0,
                       STARTUP_FIRE_COUNT);

        add_latch_input_counter(builder, input, count_channel(input, "A"), "_set_inputs", "SetStateATrue");
        add_latch_input_counter(builder, input, count_channel(input, "B"), "_reset_inputs", "SetStateAFalse");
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
        if (selected_role(input.item) == ROLE_LATCH)
            add_latch_entities(builder, input);
        else
            add_adapter_entities(builder, input);
    }

    void bind_adapter_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        uint input_count = input.incoming_channels.length();
        if (input_count == ONE_INPUT) {
            builder.bind_input("CONNECTION_STANDARD", true, input.target + "_active", "Trigger");
            builder.bind_input("CONNECTION_STANDARD", false, input.target + "_inactive", "Trigger");
            builder.bind_output("CONNECTION_STANDARD", true, input.target + "_active", "OnTrigger");
            builder.bind_output("CONNECTION_STANDARD", false, input.target + "_inactive", "OnTrigger");
        } else if (input_count >= MULTIPLE_INPUTS) {
            string counter = channel_counter_target(input, "_and_inputs");
            builder.bind_input("CONNECTION_STANDARD", true, counter, "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, counter, "Subtract", "1");
            builder.bind_output("CONNECTION_STANDARD", true, counter, "OnHitMax");
            builder.bind_output("CONNECTION_STANDARD", false, counter, "OnChangedFromMax");
        }
    }

    void bind_latch_channel(SignalBuilder@ builder, const editor::ExportInput &in input,
                            const string &in channel, uint count, const string &in suffix,
                            const string &in manager_input) {
        if (count == NO_INPUTS)
            return;
        if (count == ONE_INPUT) {
            builder.bind_input(channel, true, input.target, manager_input);
            return;
        }
        string counter = channel_counter_target(input, suffix);
        builder.bind_input(channel, true, counter, "Add", "1");
        builder.bind_input(channel, false, counter, "Subtract", "1");
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (validation_error(input) != "")
            return;
        builder.declare_output("CONNECTION_STANDARD");
        if (selected_role(input.item) == ROLE_LATCH) {
            bind_latch_channel(builder, input, "A", count_channel(input, "A"), "_set_inputs", "SetStateATrue");
            bind_latch_channel(builder, input, "B", count_channel(input, "B"), "_reset_inputs", "SetStateAFalse");
            builder.bind_output("CONNECTION_STANDARD", true, input.target, "OnUser2");
            builder.bind_output("CONNECTION_STANDARD", false, input.target, "OnUser1");
        } else {
            bind_adapter_signals(builder, input);
        }
    }

    editor::SignalRoutingPlan signal_routing(const editor::ItemInput &in input) {
        editor::SignalRoutingPlan result;
        int role = role_from_value(input.item.property("InputRole", "A"));
        if (input.item.subtype < -1 || (input.item.subtype >= 0 && input.item.subtype != role))
            role = INVALID_ROLE;
        // input_ab/vbsp_config.cfg gives the adapters DualType A/B and defaults the latch's dual input to A.
        if (role == ROLE_INPUT_A)
            result.output_affinity = "A";
        else if (role == ROLE_INPUT_B)
            result.output_affinity = "B";
        else if (role == ROLE_LATCH) {
            result.input_a = "A";
            result.input_b = "B";
            result.default_affinity = "A";
        } else {
            result.output_affinity = "INVALID";
        }
        return result;
    }
}
