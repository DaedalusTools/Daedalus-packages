namespace bumbleball {
    editor::EntityOutput spawn_output(const string &in event, const string &in target, const string &in input,
                                      const string &in parameter = "", double delay = 0, int fire_count = -1) {
        editor::EntityOutput result;
        result.event = event; result.target = target; result.input = input;
        result.parameter = parameter; result.delay = delay; result.fire_count = fire_count;
        return result;
    }

    // DropperItems.Cube in the original Bumbleball vbsp_config.cfg: retain the
    // custom collision model, then restore sphere behavior after spawning.
    editor::SpawnContribution spawn_contribution(const editor::SpawnInput &in input) {
        editor::SpawnContribution result;
        result.present = true;
        result.variant = "sphere";
        result.floor_offset = 24;
        const string model = resource::engine_path("bumbleball.bumbleball:bumbleball_clean_mdl");
        result.fields = {editor::Field("CubeType", "6"), editor::Field("model", model)};
        result.required_resources.insertLast(model);
        result.spawned_outputs.insertLast(spawn_output("OnUser4", "!self", "AddOutput", "CubeType 3", 0, 1));
        const array<string> helpers = {"timer", "checker", "snd", "btn_trig", "rl"};
        for (uint index = 0; index < helpers.length(); ++index) {
            editor::EntityOutput cleanup = spawn_output(
                "OnFizzled", input.target + "-cube_addon_bball_" + helpers[index], "Kill", "", 0, 1);
            result.spawned_outputs.insertLast(cleanup);
            result.standalone_outputs.insertLast(cleanup);
        }
        result.completion_outputs.insertLast(
            spawn_output("OnEndTouchAll", input.target + "-cube_addon_bball_timer*", "Enable"));
        result.template_outputs.insertLast(
            spawn_output("OnEntitySpawned", input.target + "-cube_addon_bball_timer*", "Enable", "", 0.5));
        result.template_outputs.insertLast(
            spawn_output("OnEntitySpawned", input.target + "-box", "AddOutput", "CubeType 3"));
        result.template_fields.insertLast(editor::Field("Template02", input.target + "-cube_addon_*"));
        return result;
    }

    void spawn_entities(EntityBuilder@ builder, const editor::SpawnInput &in input) {
        InstanceDraft@ overlay = builder.instance(
            "bumbleball.bumbleball:behavior", input.target, input.origin.x, input.origin.y, input.origin.z);
        overlay.angles(input.angles.x, input.angles.y, input.angles.z);
        builder.shared_instance("button_filters", "bumbleball.bumbleball:button_filters", "bball_globals", 0, 0, 0);
    }
}
