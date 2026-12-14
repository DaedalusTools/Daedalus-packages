namespace pellet_export {
    bool parse_nonnegative_timer(const string &in value, int &out timer) {
        if (value == "")
            return false;
        uint first_digit = value[0] == 45 ? 1 : 0;
        if (first_digit == value.length())
            return false;
        for (uint index = first_digit; index < value.length(); ++index)
            if (value[index] < 48 || value[index] > 57)
                return false;

        timer = parseInt(value);
        if (timer < 0)
            return false;
        uint first_significant = first_digit;
        while (first_significant + 1 < value.length() && value[first_significant] == 48)
            ++first_significant;
        return value.substr(first_significant, value.length() - first_significant) == "" + timer;
    }

    int timer_delay(const editor::ExportInput &in input) {
        return int(parseInt(input.item.property("TimerDelay", "0")));
    }

    string timer_validation_error(const editor::ExportInput &in input) {
        int timer = 0;
        if (!parse_nonnegative_timer(input.item.property("TimerDelay", "0"), timer))
            return "Clean pellet timer delay must be a nonnegative integer.";
        if (input.item.subtype != -1 && input.item.subtype != timer)
            return "Clean pellet saved subtype disagrees with its timer property.";
        return "";
    }

    bool is_infinite(int timer) {
        // bee1/pellets/items/{launcher,catcher}/vbsp_config.cfg: zero and
        // values above 30 select the permanent/infinite source instance.
        return timer == 0 || timer > 30;
    }

    string selected_option(const editor::ExportInput &in input, const string &in name,
                           const string &in fallback) {
        for (uint index = 0; index < input.options.length(); ++index)
            if (input.options[index].name == name)
                return input.options[index].value;
        return fallback;
    }

    void orient(InstanceDraft@ instance, const editor::ExportInput &in input) {
        instance.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y),
                             int(input.item.pose.forward.z), int(input.item.pose.normal.x),
                             int(input.item.pose.normal.y), int(input.item.pose.normal.z));
    }

    InstanceDraft@ add_instance(EntityBuilder@ builder, const editor::ExportInput &in input,
                                const string &in resource, const string &in target,
                                const editor::Vector &in origin) {
        InstanceDraft@ result = builder.instance("pellet:" + resource, target, origin.x, origin.y, origin.z);
        orient(result, input);
        return result;
    }

    string counter_target(const editor::ExportInput &in input) {
        return "@daedalus_pellet_and_" + input.item.identity;
    }

    void add_input_counter(EntityBuilder@ builder, const editor::ExportInput &in input, bool infinite) {
        if (input.incoming_channels.length() == 0)
            return;

        const editor::Vector origin = input.origin + input.item.pose.normal * 64;
        EntityDraft@ counter = builder.create("math_counter", counter_target(input), origin.x, origin.y, origin.z);
        counter.keyvalue("min", "0");
        counter.keyvalue("max", "" + input.incoming_channels.length());
        counter.keyvalue("startvalue", "0");
        counter.keyvalue("StartDisabled", "0");

        const string launcher = input.target + "-launcher";
        counter.output("OnHitMax", launcher, infinite ? "CallScriptFunction" : "Enable",
                       infinite ? "inp_on" : "", 0, -1);
        counter.output("OnChangedFromMax", launcher, infinite ? "CallScriptFunction" : "Disable",
                       infinite ? "inp_off" : "", 0, -1);
    }

    void add_no_collide_wiring(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (selected_option(input, "pelletnocollide", "0") != "1")
            return;

        builder.shared_instance("pellet_no_collide", "pellet:no_collide_helper", "", 0, 0, 0);
        EntityDraft@ setter = builder.create("comp_kv_setter", "", input.origin.x, input.origin.y, input.origin.z);
        setter.keyvalue("target", input.target + "-launcher");
        setter.keyvalue("OnPostSpawnBall", "@pellet_script,CallScriptFunction,pellet_launched,0,-1");
    }

    editor::ExportPlan emitter_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_reservation_contents = 511;
        result.diagnostic = timer_validation_error(input);
        result.required_resources.insertLast(resource::engine_path("pellet:runtime_lightning_material"));
        if (is_infinite(timer_delay(input)))
            result.required_resources.insertLast(resource::engine_path("pellet:infinite_pellet_script"));
        if (selected_option(input, "pelletnocollide", "0") == "1")
            result.required_resources.insertLast(resource::engine_path("pellet:no_collide_script"));
        return result;
    }

    void emitter_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        const string validation_error = timer_validation_error(input);
        if (validation_error != "") {
            builder.reject_export(validation_error);
            return;
        }
        const int timer = timer_delay(input);
        const bool infinite = is_infinite(timer);
        const string speed = selected_option(input, "pelletspeed", "300");
        const string refresh_time = selected_option(input, "refreshtime", "6");

        InstanceDraft@ common = add_instance(builder, input, "emitter_common", input.target, input.origin);
        common.fixup("$connectioncount", "" + input.incoming_channels.length());
        common.fixup("$start_enabled", input.item.property("StartEnabled", "1"));
        common.fixup("$disable_autorespawn", input.item.property("AutoRespawn", "1") == "1" ? "0" : "1");
        common.fixup("$timer_delay", "" + timer);
        common.fixup("$speed", speed);
        common.fixup("$refresh_time", refresh_time);

        InstanceDraft@ variant = add_instance(builder, input, infinite ? "emitter_infinite" : "emitter_timed",
                                               input.target, input.origin);
        variant.fixup("$speed", speed);
        if (infinite) {
            variant.fixup("$init_code", input.item.property("AutoRespawn", "1") == "1" ?
                                              "respawn <- true" : "respawn <- false");
        } else {
            variant.fixup("$start_disabled", input.item.property("StartEnabled", "1") == "1" ? "0" : "1");
            variant.fixup("$timer_delay", "" + timer);
            variant.fixup("$refresh_time", refresh_time);
        }
        add_input_counter(builder, input, infinite);
        add_no_collide_wiring(builder, input);
    }

    void emitter_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.incoming_channels.length() == 0 || timer_validation_error(input) != "")
            return;
        builder.bind_input("CONNECTION_STANDARD", true, counter_target(input), "Add", "1");
        builder.bind_input("CONNECTION_STANDARD", false, counter_target(input), "Subtract", "1");
    }

    editor::ExportPlan catcher_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_reservation_contents = 511;
        result.diagnostic = timer_validation_error(input);

        const int timer = timer_delay(input);
        if (result.diagnostic == "" && timer > 0 && timer <= 30) {
            result.has_timer_controls = true;
            result.timer_controls.duration_seconds = timer;
            result.timer_controls.has_sound_origin = true;
            result.timer_controls.sound_origin = input.origin + input.item.pose.normal * 8;
            result.timer_controls.force_sound = false;

            editor::TimerControlCommand activate;
            activate.source.emitter = input.target;
            activate.source.output = "instance:catcher_trigger;OnTrigger";
            activate.source.times_to_fire = -1;
            activate.mode = editor::TIMER_CONTROL_START;
            result.timer_controls.commands.insertLast(activate);

            editor::TimerCompletionAction completion;
            completion.target = input.target + "-catcher_trigger";
            completion.input = "FireUser1";
            result.timer_controls.completion_actions.insertLast(completion);
        }
        return result;
    }

    void catcher_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        const string validation_error = timer_validation_error(input);
        if (validation_error != "") {
            builder.reject_export(validation_error);
            return;
        }
        const int timer = timer_delay(input);
        InstanceDraft@ catcher = add_instance(builder, input, is_infinite(timer) ?
                                               "catcher_permanent" : "catcher_timed",
                                               input.target, input.origin);
        catcher.fixup("$timer_delay", "" + timer);

        const editor::Vector common_origin = input.origin + input.item.pose.normal * 8;
        add_instance(builder, input, "catcher_common", input.target + "-common", common_origin);
        add_instance(builder, input, "catcher_hole", input.target + "-hole", input.origin);
    }

    void catcher_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (timer_validation_error(input) != "")
            return;
        builder.bind_output("CONNECTION_STANDARD", true, input.target, "instance:catcher_trigger;OnTrigger");
        builder.bind_output("CONNECTION_STANDARD", false, input.target, "instance:catcher_trigger;OnUser1");
    }

    editor::ExportPlan infinite_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_reservation_contents = 511;
        result.required_resources = {
            resource::engine_path("pellet:runtime_lightning_material"), resource::engine_path("pellet:infinite_pellet_script")
        };
        if (selected_option(input, "pelletnocollide", "0") == "1")
            result.required_resources.insertLast(resource::engine_path("pellet:no_collide_script"));

        return result;
    }

    void infinite_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        InstanceDraft@ pellet = add_instance(builder, input, "infinite_pellet", input.target, input.origin);
        pellet.fixup("$ball_speed", selected_option(input, "pelletspeed", "300"));

        EntityDraft@ startup = builder.create("logic_auto", input.target + "-launch-startup",
                                               input.logic_origin.x, input.logic_origin.y, input.logic_origin.z);
        startup.keyvalue("spawnflags", "0");
        startup.output("OnMapSpawn", input.target + "-launcher", "LaunchBall", "", 1.5, 1);
        add_no_collide_wiring(builder, input);
    }
}
