namespace pellet_catcher {
    void add_footprint_surfaces(array<editor::VoxelSurface> &inout surfaces) {
        for (int x = 1; x <= 2; ++x)
            for (int y = 1; y <= 2; ++y) {
                editor::VoxelSurface surface;
                surface.position = editor::Vector(x, y, 0);
                surface.normal = editor::Vector(0, 0, 1);
                surface.has_normal = true;
                surfaces.insertLast(surface);
            }
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "pc";
        result.export_offset = editor::Vector(64, 64, 64);
        result.subtype_property = "TimerDelay";
        result.output_channels = {"CONNECTION_STANDARD"};
        const array<editor::Field> sounds = pellet_shared::editor_sounds(
            "P2Editor.PlaceOther", "P2Editor.ExpandOther", "BEE2_Editor.HEP_Catcher",
            "P2Editor.RemoveOther");

        for (int timer = 0; timer <= 30; ++timer) {
            string value = "" + timer;
            string model = timer == 0 ? "pellet:clean_pellets_pellet_catcher_mdl" :
                                        "pellet:clean_pellets_pellet_catcher_timed_mdl";
            result.variants.insertLast(pellet_shared::editor_variant(
                "timer_" + (timer < 10 ? "0" : "") + timer, "High Energy Pellet Catcher",
                "PELLET CATCHER", "pellet.catcher:catcher_icon", model, sounds, timer == 0));
        }

        editor::Voxel voxel;
        voxel.position = editor::Vector();
        voxel.collide_type = 0;
        voxel.collide_against = 0;
        add_footprint_surfaces(voxel.surfaces);
        result.voxels.insertLast(voxel);
        for (int side = 0; side < 4; ++side)
            for (int slot = 0; slot < 2; ++slot) {
                editor::ConnectionPoint point;
                if (side < 2) {
                    point.direction = editor::Vector(side == 0 ? 1 : -1, 0, 0);
                    point.position = editor::Vector(side == 0 ? -1 : 8, 3 + slot, 0);
                    point.signage_offset = editor::Vector(side == 0 ? -2 : 9, slot == 0 ? 2 : 5, 0);
                } else {
                    point.direction = editor::Vector(0, side == 2 ? 1 : -1, 0);
                    point.position = editor::Vector(3 + slot, side == 2 ? -1 : 8, 0);
                    point.signage_offset = editor::Vector(slot == 0 ? 2 : 5, side == 2 ? -2 : 9, 0);
                }
                result.connection_points.insertLast(point);
            }
        return result;
    }

    editor::OccupancyPlan occupancy(const editor::OccupancyInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        result.replace_voxels = true;
        editor::OccupiedVoxel voxel;
        voxel.position = input.item.pose.cell;
        voxel.anchor = true;
        voxel.collide_type = 4;
        add_footprint_surfaces(voxel.surfaces);
        result.voxels.insertLast(voxel);
        return result;
    }

    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        result.resources = {"pellet:catcher_base"};
        return result;
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result = pellet_shared::features("PelletCatcher");
        if (pellet_shared::has_timed_timer(pellet_shared::timer_delay(input.item)))
            result.features.insertLast("TimedPelletCatcher");
        return result;
    }
}
