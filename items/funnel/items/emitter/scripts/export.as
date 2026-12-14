namespace funnel {
    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        result.resources = {"funnel.emitter:frame", "funnel.emitter:body", "funnel.emitter:disable_helpers"};
        return result;
    }

    editor::ProfileOptionQueries profile_queries(const editor::ExportInput &in input) {
        editor::ProfileOptionQueries result;
        result.keys = {"VALVE_TEST_ELEM:useplacementhelpers"};
        return result;
    }

    string option(const editor::ExportInput &in input, const string &in key) {
        for (uint index = 0; index < input.options.length(); ++index)
            if (input.options[index].name == key) return input.options[index].value;
        return "";
    }

    uint count(const editor::ExportInput &in input, const string &in channel) {
        uint result = 0;
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] == channel) ++result;
        return result;
    }

    bool reversed(const editor::ExportInput &in input) { return input.item.property("StartReversed", "0") == "1"; }
    string counter_target(const editor::ExportInput &in input, const string &in channel) {
        return "@daedalus_funnel_" + channel + "_" + input.item.identity;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        string helpers = option(input, "VALVE_TEST_ELEM:useplacementhelpers");
        int speed = int(parseInt(option(input, "funnelspeed")));
        if (speed < 150 || speed > 400 || (speed - 150) % 50 != 0)
            result.diagnostic = "Funnel speed must be 150 to 400 in steps of 50.";
        if (helpers != "0" && helpers != "1") result.diagnostic = "Funnel requires the saved placement-helper boolean.";
        if (input.item.render_angles != editor::Vector())
            result.diagnostic = "Funnel frame requires a cardinal mounted orientation.";
        editor::Vector corner = input.origin + math::rotate_local(editor::Vector(-48, -48, -64), input.item.pose);
        editor::Vector grid = (corner - editor::Vector(input.item.pose.normal.x == 0 ? 16 : 0,
                                                       input.item.pose.normal.y == 0 ? 16 : 0,
                                                       input.item.pose.normal.z == 0 ? 16 : 0)) * (1.0 / 32);
        if (grid.x != floor(grid.x) || grid.y != floor(grid.y) || grid.z != floor(grid.z))
            result.diagnostic = "Funnel frame requires quarter-aligned mounting.";
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] != "CONNECTION_STANDARD" &&
                input.incoming_channels[index] != "CONNECTION_TBEAM_POLARITY")
                result.diagnostic = "Funnel accepts only standard and polarity inputs.";
        if (input.outgoing_channels.length() != 0) result.diagnostic = "Funnel has no output signal.";
        if (result.diagnostic != "") return result;
        append_frame(result, input);
        if (result.diagnostic != "") return result;
        append_collisions(result, input);
        result.required_resources.insertLast(resource::engine_path("funnel.emitter:beam_runtime_model"));
        if (input.incoming_channels.length() != 0 && !input.has_routed_endpoints)
            result.required_evidence.insertLast("Funnel connections require shared antline and indicator routing.");
        return result;
    }

    InstanceDraft@ instance(EntityBuilder@ builder, const string &in resource, const editor::ExportInput &in input) {
        InstanceDraft@ result = builder.instance("funnel.emitter:" + resource, input.target,
                                                  input.origin.x, input.origin.y, input.origin.z);
        result.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y), int(input.item.pose.forward.z),
                           int(input.item.pose.normal.x), int(input.item.pose.normal.y), int(input.item.pose.normal.z));
        result.fixup("$connectioncount", "" + count(input, "CONNECTION_STANDARD"));
        result.fixup("$connectioncount_polarity", "" + count(input, "CONNECTION_TBEAM_POLARITY"));
        result.fixup("$start_enabled", input.item.property("StartEnabled", "1"));
        result.fixup("$start_reversed", input.item.property("StartReversed", "0"));
        return result;
    }

    void action(EntityDraft@ counter, SignalBuilder@ signals, const string &in event, const string &in channel,
                bool active, const string &in target, const string &in operation, const string &in parameter = "") {
        if (counter !is null) counter.output(event, target, operation, parameter, 0, -1);
        else signals.bind_input(channel, active, target, operation, parameter);
    }

    void transition(EntityDraft@ counter, SignalBuilder@ signals, const editor::ExportInput &in input,
                    const string &in channel, bool active) {
        string event = active ? "OnHitMax" : "OnChangedFromMax";
        if (channel == "CONNECTION_STANDARD") {
            bool on = active != (input.item.property("StartEnabled", "1") == "1");
            action(counter, signals, event, channel, active, input.target, "instance:tbeam;" + (on ? "Enable" : "Disable"));
        } else {
            bool reverse = active != reversed(input);
            string force = (reverse ? "-" : "") + option(input, "funnelspeed");
            action(counter, signals, event, channel, active, input.target, "instance:tbeam;SetLinearForce", force);
            action(counter, signals, event, channel, active, input.target, "instance:mdl;Skin", reverse ? "1" : "0");
            action(counter, signals, event, channel, active, input.target + "_light_o", "instance:light_o;" + (reverse ? "TurnOn" : "TurnOff"));
            action(counter, signals, event, channel, active, input.target + "_light_b", "instance:light_b;" + (reverse ? "TurnOff" : "TurnOn"));
        }
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        bool polarity = count(input, "CONNECTION_TBEAM_POLARITY") != 0;
        InstanceDraft@ body = instance(builder, "body", input);
        body.fixup("$start_force", (reversed(input) ? "-" : "") + option(input, "funnelspeed"));
        body.input_port("tbeam", "Enable"); body.input_port("tbeam", "Disable");
        if (polarity) body.input_port("tbeam", "SetLinearForce");
        if (reversed(input) || polarity) {
            InstanceDraft@ ornament = instance(builder, "polarity", input);
            if (polarity) ornament.input_port("mdl", "Skin");
        }
        for (int color = 0; color < 2; ++color) {
            bool orange = color == 1;
            if (!polarity && orange != reversed(input)) continue;
            string resource = polarity ? (orange ? "orange_signal_light" : "blue_signal_light") :
                                         (orange ? "orange_light" : "blue_light");
            InstanceDraft@ light = builder.instance("funnel.emitter:" + resource,
                                                       input.target + (orange ? "_light_o" : "_light_b"),
                                                       input.origin.x, input.origin.y, input.origin.z);
            light.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y), int(input.item.pose.forward.z),
                              int(input.item.pose.normal.x), int(input.item.pose.normal.y), int(input.item.pose.normal.z));
            light.fixup("$light_targetname", polarity ? (orange ? "light_o" : "light_b") : "");
            light.fixup("$light_spawnflags", orange == reversed(input) ? "0" : "1");
            if (polarity) {
                light.input_port(orange ? "light_o" : "light_b", "TurnOn");
                light.input_port(orange ? "light_o" : "light_b", "TurnOff");
            }
        }
        array<string> channels = {"CONNECTION_STANDARD", "CONNECTION_TBEAM_POLARITY"};
        for (uint index = 0; index < channels.length(); ++index) {
            uint inputs = count(input, channels[index]);
            if (inputs < 2) continue;
            EntityDraft@ counter = builder.create("math_counter", counter_target(input, channels[index]),
                                                     input.origin.x, input.origin.y, input.origin.z);
            counter.keyvalue("min", "0"); counter.keyvalue("max", "" + inputs);
            counter.keyvalue("startvalue", "0"); counter.keyvalue("StartDisabled", "0");
            transition(counter, null, input, channels[index], true);
            transition(counter, null, input, channels[index], false);
        }
        if (option(input, "VALVE_TEST_ELEM:useplacementhelpers") == "0") {
            editor::SourceTemplate helper = source(input, "disable_helpers");
            for (uint index = 0; index < helper.markers.length(); ++index) {
                editor::SourceMarker marker = helper.markers[index];
                EntityDraft@ entity = builder.shared("disable_helpers", marker.class_name, "",
                                                         marker.position.x, marker.position.y, marker.position.z);
                entity.angles(0, 0, 0);
                for (uint field = 0; field < marker.fields.length(); ++field) {
                    string key = marker.fields[field].name;
                    if (key != "id" && key != "classname" && key != "origin" && key != "angles")
                        entity.keyvalue(key, marker.fields[field].value);
                }
            }
        }
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        array<string> channels = {"CONNECTION_STANDARD", "CONNECTION_TBEAM_POLARITY"};
        for (uint index = 0; index < channels.length(); ++index) {
            if (count(input, channels[index]) > 1) {
                builder.bind_input(channels[index], true, counter_target(input, channels[index]), "Add", "1");
                builder.bind_input(channels[index], false, counter_target(input, channels[index]), "Subtract", "1");
            } else {
                transition(null, builder, input, channels[index], true);
                transition(null, builder, input, channels[index], false);
            }
        }
    }
}
