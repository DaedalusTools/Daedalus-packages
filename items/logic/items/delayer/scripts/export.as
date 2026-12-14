namespace logic_delayer {
    enum LogicDelayerExportConstants {
        KNOWN_COLLISION_CONTENTS = 9,
        TIMER_DELAY_MINIMUM = 0,
        TIMER_DELAY_MAXIMUM = 30,
        TIMER_SETTING_DEFAULT = 1,
        COUNTER_MINIMUM = 0,
        COUNTER_START_VALUE = 0,
        COUNTER_ENABLED = 0,
        PLAYER_STATE_A_DISABLED = 0,
        PLAYER_STATE_B_ENABLED = 1,
        SOUND_OFFSET_BELOW = 48
    }

    array<double> fractional_timing_delays() {
        return {
            0.0, 0.0333, 0.0667, 0.1, 0.133, 0.167, 0.2, 0.233, 0.267, 0.3, 0.333, 0.367, 0.4, 0.433, 0.467, 0.5,
            0.533, 0.567, 0.6, 0.633, 0.667, 0.7, 0.733, 0.767, 0.8, 0.833, 0.867, 0.9, 0.933, 0.967, 1.0
        };
    }

    // The fractional table reproduces delayer/vbsp_config.cfg's MapInstVar values.
    // Signal fan-in and mode-specific timer controls follow BEE2's delayer rules.
    bool has_standard_channels(const array<string> &in channels) {
        for (uint index = 0; index < channels.length(); ++index)
            if (channels[index] != "CONNECTION_STANDARD")
                return false;
        return true;
    }

    editor::EditPlan property_changed(const editor::PropertyInput &in input) {
        editor::EditPlan result;
        if (input.property == "TimerDelay") {
            const string timer_delay_text = input.item.property("TimerDelay", "" + TIMER_SETTING_DEFAULT);
            const int64 timer_delay = parseInt(timer_delay_text);
            if (timer_delay < TIMER_DELAY_MINIMUM || timer_delay > TIMER_DELAY_MAXIMUM ||
                "" + timer_delay != timer_delay_text)
                result.diagnostic = "Logic Delayer timer setting must be an integer from 0 to 30.";
        } else if (input.property == "UseFractionalTiming") {
            const string use_fractional_timing = input.item.property("UseFractionalTiming", "0");
            if (use_fractional_timing != "0" && use_fractional_timing != "1")
                result.diagnostic = "Logic Delayer fractional-timing setting must be enabled or disabled.";
        }
        return result;
    }

    string validate_saved_properties(const editor::ExportInput &in input) {
        if (input.item.child != "delayer" || input.item.type != "logic.delayer")
            return "Logic Delayer item family is unsupported.";
        if (input.item.subtype < -1 || input.item.subtype > 2)
            return "Logic Delayer saved subtype is unsupported.";
        if (!has_standard_channels(input.incoming_channels) || !has_standard_channels(input.outgoing_channels))
            return "Logic Delayer supports standard signal connections only.";
        if (input.item.property("ConnectionCount", "0") != "" + input.incoming_channels.length())
            return "Logic Delayer saved connection count does not match its inputs.";

        array<string> supported_properties = {"DelayMode", "ConnectionCount", "TimerDelay", "UseFractionalTiming"};
        for (uint index = 0; index < input.item.properties.length(); ++index) {
            const string property_name = input.item.properties[index].name;
            if (supported_properties.find(property_name) < 0)
                return "Logic Delayer has an unsupported saved property.";
            for (uint previous = 0; previous < index; ++previous)
                if (input.item.properties[previous].name == property_name)
                    return "Logic Delayer has a duplicate saved property.";
        }

        const string mode = input.item.property("DelayMode", "BOTH");
        int mode_index = mode == "BOTH" ? 0 : mode == "ON" ? 1 : mode == "OFF" ? 2 : -1;
        if (mode_index < 0 || (input.item.subtype >= 0 && input.item.subtype != mode_index))
            return "Logic Delayer saved mode is invalid or inconsistent.";

        const string timer_delay_text = input.item.property("TimerDelay", "" + TIMER_SETTING_DEFAULT);
        const int64 timer_delay = parseInt(timer_delay_text);
        if (timer_delay < TIMER_DELAY_MINIMUM || timer_delay > TIMER_DELAY_MAXIMUM ||
            "" + timer_delay != timer_delay_text)
            return "Logic Delayer timer setting must be an integer from 0 to 30.";

        const string use_fractional_timing = input.item.property("UseFractionalTiming", "0");
        if (use_fractional_timing != "0" && use_fractional_timing != "1")
            return "Logic Delayer saved fractional-timing setting is invalid.";
        bool has_validation_state = false;
        for (uint index = 0; index < input.item.state.length(); ++index) {
            if (input.item.state[index].name != "errors" || has_validation_state)
                return "Logic Delayer has unsupported saved family state.";
            has_validation_state = true;
            const string errors_text = input.item.state[index].value;
            const int64 errors = parseInt(errors_text);
            if (errors < 0 || "" + errors != errors_text)
                return "Logic Delayer saved validation state is invalid.";
        }
        return "";
    }

    string item_target(const editor::ExportInput &in input, const string &in role) {
        return "@daedalus_logic_delayer_" + role + "_" + input.item.identity;
    }

    double timer_duration(const editor::ExportInput &in input) {
        const int timer_delay = parseInt(input.item.property("TimerDelay", "" + TIMER_SETTING_DEFAULT));
        if (input.item.property("UseFractionalTiming", "0") == "1") {
            const array<double> frame_delays = fractional_timing_delays();
            return frame_delays[timer_delay];
        }
        return double(timer_delay);
    }

    bool delays_activation(const editor::ExportInput &in input) {
        return input.item.property("DelayMode", "BOTH") != "OFF";
    }

    bool delays_deactivation(const editor::ExportInput &in input) {
        return input.item.property("DelayMode", "BOTH") != "ON";
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_contents = KNOWN_COLLISION_CONTENTS;
        result.diagnostic = validate_saved_properties(input);
        if (result.diagnostic != "")
            return result;

        result.has_timer_controls = true;
        result.timer_controls.duration_seconds = timer_duration(input);
        result.timer_controls.has_sound_origin = true;
        result.timer_controls.sound_origin = input.origin + input.item.pose.normal * -SOUND_OFFSET_BELOW;
        result.timer_controls.force_sound = false;

        editor::TimerControlCommand activate_command;
        activate_command.source.emitter = item_target(input, "input");
        activate_command.source.output = "OnUser2";
        activate_command.source.times_to_fire = -1;
        activate_command.mode = input.item.property("DelayMode", "BOTH") == "OFF"
                                    ? editor::TIMER_CONTROL_RESET_FULL : editor::TIMER_CONTROL_COUNT_UP;
        activate_command.fade_seconds = input.item.property("DelayMode", "BOTH") == "OFF"
                                            ? 0 : result.timer_controls.duration_seconds;
        result.timer_controls.commands.insertLast(activate_command);

        editor::TimerControlCommand deactivate_command;
        deactivate_command.source.emitter = item_target(input, "input");
        deactivate_command.source.output = "OnUser1";
        deactivate_command.source.times_to_fire = -1;
        deactivate_command.mode = input.item.property("DelayMode", "BOTH") == "ON"
                                      ? editor::TIMER_CONTROL_RESET_EMPTY : editor::TIMER_CONTROL_COUNT_DOWN;
        deactivate_command.fade_seconds = input.item.property("DelayMode", "BOTH") == "ON"
                                              ? 0 : result.timer_controls.duration_seconds;
        result.timer_controls.commands.insertLast(deactivate_command);

        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        const string error = validate_saved_properties(input);
        if (error != "") {
            builder.reject_export(error);
            return;
        }

        const string input_target = item_target(input, "input");
        const string activate_target = item_target(input, "activate");
        const string deactivate_target = item_target(input, "deactivate");

        EntityDraft@ state_manager = builder.create("logic_coop_manager", input.target,
                                                   input.origin.x, input.origin.y, input.origin.z);
        state_manager.keyvalue("DefaultPlayerStateA", "" + PLAYER_STATE_A_DISABLED);
        state_manager.keyvalue("DefaultPlayerStateB", "" + PLAYER_STATE_B_ENABLED);
        state_manager.output("OnChangeToAllTrue", "!self", "SetStateBFalse", "", 0, -1);
        state_manager.output("OnChangeToAllFalse", "!self", "SetStateBTrue", "", 0, -1);

        EntityDraft@ input_relay = builder.create("logic_relay", input_target,
                                                  input.origin.x, input.origin.y, input.origin.z);
        input_relay.keyvalue("spawnflags", "0");
        input_relay.keyvalue("StartDisabled", "0");
        input_relay.output("OnUser2", activate_target, "Trigger", "", 0, -1);
        input_relay.output("OnUser2", deactivate_target, "CancelPending", "", 0, -1);
        input_relay.output("OnUser1", deactivate_target, "Trigger", "", 0, -1);
        input_relay.output("OnUser1", activate_target, "CancelPending", "", 0, -1);

        EntityDraft@ activation_relay = builder.create("logic_relay", activate_target,
                                                       input.origin.x, input.origin.y, input.origin.z);
        activation_relay.keyvalue("spawnflags", "0");
        activation_relay.keyvalue("StartDisabled", "0");
        activation_relay.output("OnTrigger", input.target, "SetStateATrue", "",
                                delays_activation(input) ? timer_duration(input) : 0, -1);

        EntityDraft@ deactivation_relay = builder.create("logic_relay", deactivate_target,
                                                         input.origin.x, input.origin.y, input.origin.z);
        deactivation_relay.keyvalue("spawnflags", "0");
        deactivation_relay.keyvalue("StartDisabled", "0");
        deactivation_relay.output("OnTrigger", input.target, "SetStateAFalse", "",
                                  delays_deactivation(input) ? timer_duration(input) : 0, -1);

        if (input.incoming_channels.length() > 1) {
            EntityDraft@ counter = builder.create("math_counter", item_target(input, "and"),
                                                  input.origin.x, input.origin.y, input.origin.z);
            counter.keyvalue("min", "" + COUNTER_MINIMUM);
            counter.keyvalue("max", "" + input.incoming_channels.length());
            counter.keyvalue("startvalue", "" + COUNTER_START_VALUE);
            counter.keyvalue("StartDisabled", "" + COUNTER_ENABLED);
            counter.output("OnHitMax", input_target, "FireUser2", "", 0, -1);
            counter.output("OnChangedFromMax", input_target, "FireUser1", "", 0, -1);
        }
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (validate_saved_properties(input) != "")
            return;

        const uint incoming_count = input.incoming_channels.length();
        if (incoming_count == 1) {
            builder.bind_input("CONNECTION_STANDARD", true, item_target(input, "input"), "FireUser2", "");
            builder.bind_input("CONNECTION_STANDARD", false, item_target(input, "input"), "FireUser1", "");
        } else if (incoming_count > 1) {
            builder.bind_input("CONNECTION_STANDARD", true, item_target(input, "and"), "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, item_target(input, "and"), "Subtract", "1");
        }

        builder.bind_output("CONNECTION_STANDARD", true, input.target, "OnChangeToAllTrue");
        builder.bind_output("CONNECTION_STANDARD", false, input.target, "OnChangeToAllFalse");
    }
}
