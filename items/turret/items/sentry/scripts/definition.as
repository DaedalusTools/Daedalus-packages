namespace turret {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (!(input.property == "StartEnabled"))
            result.control = "none";
        return result;
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "tu";
        result.export_offset = editor::Vector(64, 64, 64);
        result.handle = editor::HANDLE_THIRTY_SIX_DIRECTIONS;
        result.invalid_surfaces = 6;
        result.can_anchor_on_barriers = true;
        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Turret";
        variant.icon = "turret.sentry:icon";
        variant.models.insertLast(editor::Asset("turret.sentry:prev_sentry_mdl"));
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceTurret"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandTurret"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseTurret"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveTurret")
        };
        result.variants.insertLast(variant);
        editor::Voxel voxel;
        voxel.collide_type = voxel.collide_against = 2;
        for (int x = 1; x <= 2; ++x)
            for (int y = 1; y <= 2; ++y)
                for (int z = 0; z <= 1; ++z)
                    voxel.surfaces.insertLast(editor::VoxelSurface(editor::Vector(x, y, z)));
        result.voxels.insertLast(voxel);
        return result;
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        result.features = {"Deadly", "Turret"};
        return result;
    }
}
