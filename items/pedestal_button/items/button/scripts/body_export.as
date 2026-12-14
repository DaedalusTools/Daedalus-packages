namespace pedestal_button {
    // Bodies: packages\valve\buttons\resources\instances\clean\items\button\pedestal{,_inf,_locking}.vmf.
    // Whole-map locking selection is a separate policy.
    EntityDraft@ create_mounted_point(EntityBuilder@ builder, const string &in class_name,
                                     const string &in target, const PlacementFrame &in placement,
                                     int local_x, int local_y, int local_z) {
        int lateral_x = placement.up_y * placement.forward_z - placement.up_z * placement.forward_y;
        int lateral_y = placement.up_z * placement.forward_x - placement.up_x * placement.forward_z;
        int lateral_z = placement.up_x * placement.forward_y - placement.up_y * placement.forward_x;
        EntityDraft@ entity = builder.create(
            class_name, target,
            placement.world_x + local_x * placement.forward_x + local_y * lateral_x + local_z * placement.up_x,
            placement.world_y + local_x * placement.forward_y + local_y * lateral_y + local_z * placement.up_y,
            placement.world_z + local_x * placement.forward_z + local_y * lateral_z + local_z * placement.up_z);
        entity.orientation(placement.forward_x, placement.forward_y, placement.forward_z,
                           placement.up_x, placement.up_y, placement.up_z);
        return entity;
    }

    EntityDraft@ create_controller(EntityBuilder@ builder, const string &in target,
                                   const PlacementFrame &in placement, int local_x, int local_z,
                                   const string &in delay, bool should_play_timer_sound,
                                   bool has_separate_model) {
        EntityDraft@ button = create_mounted_point(builder, "prop_button", target, placement, local_x, 0, local_z);
        button.keyvalue("Delay", delay);
        button.keyvalue("istimer", should_play_timer_sound ? "1" : "0");
        button.keyvalue("model", resource::engine_path("pedestal_button.button:button_runtime_model"));
        button.keyvalue("preventfastreset", has_separate_model ? "1" : "0");
        button.keyvalue("renderamt", "255");
        button.keyvalue("rendercolor", "255 255 255");
        button.keyvalue("solid", has_separate_model ? "0" : "1");
        if (has_separate_model)
            button.keyvalue("rendermode", "10");
        return button;
    }

    void create_visible_model(EntityBuilder@ builder, const string &in target,
                              const PlacementFrame &in placement, bool is_parented) {
        EntityDraft@ model = create_mounted_point(builder, "prop_dynamic", target + "-model", placement, -48, 0, -56);
        model.keyvalue("model", resource::engine_path("pedestal_button.button:button_runtime_model"));
        model.keyvalue("solid", "6");
        model.keyvalue("HoldAnimation", "1");
        model.keyvalue("renderamt", "255");
        model.keyvalue("rendercolor", "255 255 255");
        if (is_parented)
            model.keyvalue("parentname", target + "-output");
    }

    void build_timed_body(EntityBuilder@ builder, const string &in target,
                          const PlacementFrame &in placement, int timer_delay, bool should_play_timer_sound) {
        string output_target = target + "-output";
        EntityDraft@ output = create_mounted_point(builder, "logic_branch", output_target, placement, -48, 32, -48);
        output.output("OnTrue", "!self", "FireUser1", "", 0, -1);
        output.output("OnTrue", "!self", "FireUser2", "", 0.01, -1);
        output.output("OnFalse", "!self", "FireUser2", "", 0, -1);
        EntityDraft@ button = create_controller(builder, target + "-button", placement, -48, -56,
                                                "" + timer_delay, should_play_timer_sound, false);
        button.output("OnPressed", output_target, "Test", "", 0, -1);
        button.output("OnButtonReset", output_target, "SetValue", "0", 0, -1);
        button.output("OnButtonReset", output_target, "FireUser1", "", 0, -1);
        button.output("OnPressed", output_target, "SetValue", "1", 0.01, -1);
    }

    void build_one_shot_body(EntityBuilder@ builder, const string &in target, const PlacementFrame &in placement) {
        create_visible_model(builder, target, placement, true);
        EntityDraft@ button = create_controller(builder, target + "-output", placement, -48, -56, "1", false, true);
        button.output("OnPressed", "!self", "FireUser2", "", 0, -1);
        button.output("OnPressed", "!self", "Lock", "", 0, -1);
        button.output("OnPressed", "!self", "Kill", "", 0.1, -1);
        button.output("OnPressed", target + "-model", "SetAnimation", "down", 0, -1);
        button.output("OnPressed", target + "-model", "ClearParent", "", 0, -1);
    }

    void build_locking_body(EntityBuilder@ builder, const string &in target, const PlacementFrame &in placement) {
        string output_target = target + "-output";
        string lock_target = target + "-lock_man";
        EntityDraft@ lock = create_mounted_point(builder, "logic_coop_manager", lock_target, placement, -48, 0, -24);
        lock.keyvalue("DefaultPlayerStateA", "0");
        lock.keyvalue("DefaultPlayerStateB", "1");
        lock.output("OnChangeToAllFalse", output_target, "UnLock", "", 0, -1);
        lock.output("OnChangeToAllFalse", output_target, "CancelPress", "", 0, -1);
        lock.output("OnChangeToAllFalse", target + "-model", "SetAnimation", "up", 0, -1);
        lock.output("OnChangeToAllTrue", output_target, "FireUser2", "", 0, -1);
        lock.output("OnChangeToAllTrue", output_target, "Lock", "", 0, -1);
        lock.output("OnChangeToAllTrue", target + "-model", "SetAnimation", "down", 0, -1);
        lock.output("OnChangeToAllTrue", lock_target, "SetStateBFalse", "", 0, -1);
        lock.output("OnChangeToAllFalse", lock_target, "SetStateBTrue", "", 0, -1);
        lock.output("OnChangeToAllFalse", output_target, "FireUser1", "", 0, -1);
        create_visible_model(builder, target, placement, false);
        EntityDraft@ button = create_controller(builder, output_target, placement, -46, -52, "99999999999", false, true);
        button.output("OnPressed", lock_target, "SetStateATrue", "", 0, -1);
    }

    void build_base(EntityBuilder@ builder, const string &in target, const PlacementFrame &in placement) {
        // Collision/config markers are not emitted geometry.
        string plastic = resource::material_name("pedestal_button.button:base_plastic");
        string metal = resource::material_name("pedestal_button.button:base_metal");
        EntityDraft@ base = builder.create("func_detail", target + "-base", 0, 0, 0);
        BoxDraft@ box = base.box(placement, -64, -48, -64, -32, 48, -56, plastic);
        TextureAxis down(0, 0, -1, 0, 0.25);
        box.surface(BoxFace::negative_x, plastic, TextureAxis(0, -1, 0, 0, 0.25), down);
        box.surface(BoxFace::positive_x, plastic, TextureAxis(0, 1, 0, 0, 0.25), down);
        box.surface(BoxFace::positive_y, plastic, TextureAxis(-1, 0, 0, 0, 0.25), down);
        box.surface(BoxFace::negative_y, plastic, TextureAxis(1, 0, 0, 0, 0.25), down);
        TextureAxis negative_y(0, -1, 0, 192, 0.25);
        box.surface(BoxFace::positive_z, metal, TextureAxis(1, 0, 0, 256, 0.25), negative_y, true);
        box.surface(BoxFace::negative_z, metal, TextureAxis(-1, 0, 0, 256, 0.25), negative_y, true);
    }

    void build_body(EntityBuilder@ builder, const string &in target, const PlacementFrame &in placement,
                    int timer_delay, bool should_play_timer_sound, bool should_lock) {
        // The selected Valve definition starts at one second; subsequent menu choices are 0 or 3..30.
        if (timer_delay != 1 && !is_valid_delay(timer_delay)) {
            builder.reject_export("Button timer must be zero or 3 to 30 seconds.");
            return;
        }
        if (should_lock)
            build_locking_body(builder, target, placement);
        else if (timer_delay == 0)
            build_one_shot_body(builder, target, placement);
        else
            build_timed_body(builder, target, placement, timer_delay, should_play_timer_sound);
        EntityDraft@ no_portal = builder.create(
            "func_noportal_volume", target + "-noportal",
            placement.world_x - 48 * placement.forward_x - 60 * placement.up_x,
            placement.world_y - 48 * placement.forward_y - 60 * placement.up_y,
            placement.world_z - 48 * placement.forward_z - 60 * placement.up_z);
        if (should_lock)
            no_portal.keyvalue("solid", "6");
        no_portal.box(placement, -64, -48, -64, -32, 48, -56, resource::material_name("tool_materials:invisible"));
        build_base(builder, target, placement);
    }

    void signal_ports(SignalBuilder@ builder, const string &in target, bool should_lock) {
        builder.bind_output("CONNECTION_STANDARD", true, target + "-output", "OnUser2");
        builder.bind_output("CONNECTION_STANDARD", false, target + "-output", "OnUser1");
        if (should_lock) {
            builder.bind_input("lock_control", true, target + "-lock_man", "SetStateATrue");
            builder.bind_input("lock_control", false, target + "-lock_man", "SetStateAFalse");
        }
    }
}
