namespace pellet_emitter {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "pe";
        result.export_offset = editor::Vector(64, 64, 64);
        result.subtype_property = "TimerDelay";
        result.input_channels = {"CONNECTION_STANDARD"};
        result.property_effects = {editor::Field("ConnectionCount", "1")};
        const array<editor::Field> sounds = pellet_shared::editor_sounds(
            "BEE2_Editor.HEP_Flyby", "P2Editor.ExpandOther", "P2Editor.CollapseOther",
            "BEE2_Editor.Delete_HEP");

        for (int timer = 0; timer <= 32; ++timer) {
            string value = "" + timer;
            string model = pellet_shared::has_infinite_timer(timer) ?
                "pellet:clean_pellets_pellet_launcher_inf_mdl" :
                "pellet:clean_pellets_pellet_launcher_mdl";
            result.variants.insertLast(pellet_shared::editor_variant(
                "timer_" + (timer < 10 ? "0" : "") + timer, "High Energy Pellet Emitter",
                "PELLET EMITTER", "pellet.emitter:emitter_icon", model, sounds, timer == 0));
        }

        editor::Voxel voxel;
        voxel.position = editor::Vector();
        voxel.collide_type = 0;
        voxel.collide_against = 0;
        editor::VoxelSurface surface;
        surface.position = editor::Vector();
        surface.normal = editor::Vector(0, 0, 1);
        surface.has_normal = true;
        voxel.surfaces.insertLast(surface);
        result.voxels.insertLast(voxel);
        return result;
    }

    editor::OccupancyPlan occupancy(const editor::OccupancyInput &in input) {
        return pellet_shared::occupancy(input);
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result = pellet_shared::features("Pellet", "PelletLauncher");
        if (pellet_shared::has_infinite_timer(pellet_shared::timer_delay(input.item)))
            result.features.insertLast("InfinitePellet");
        return result;
    }
}
