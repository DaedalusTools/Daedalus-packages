namespace pellet_infinite {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "hep";
        result.export_offset = editor::Vector(64, 64, 64);
        result.can_anchor_on_barriers = true;
        result.can_anchor_on_fields = true;
        result.occupies_voxel = false;
        const array<editor::Field> sounds = pellet_shared::editor_sounds(
            "BEE2_Editor.Create_HEP", "BEE2_Editor.HEP_Bounce", "BEE2_Editor.HEP_Bounce",
            "BEE2_Editor.Delete_HEP");
        result.variants.insertLast(pellet_shared::editor_variant(
            "standard", "Infinite High Energy Pellet", "INFINITE HEP", "pellet.infinite:infinite_icon",
            "pellet:logic_pellet_inf_mdl", sounds));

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
        return pellet_shared::features("Pellet", "InfinitePellet");
    }
}
