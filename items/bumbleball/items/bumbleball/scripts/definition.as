namespace bumbleball {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "bball";
        result.can_anchor_on_barriers = result.can_anchor_on_fields = true;
        result.export_offset = editor::Vector(64, 64, 64);
        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Bumbleball";
        variant.icon = "bumbleball.bumbleball:icon";
        variant.models.insertLast(editor::Asset("bumbleball.bumbleball:preview_model"));
        variant.models.insertLast(editor::Asset("bumbleball.bumbleball:preview_hover_model"));
        array<string> events = {"ANIM_IDLE", "ANIM_EDITING_ACTIVATE", "ANIM_EDITING_DEACTIVATE", "ANIM_FALLING_IDLE",
                                "ANIM_FALLING_EDITING_ACTIVATE", "ANIM_FALLING_EDITING_DEACTIVATE",
                                "ANIM_FALLING_TO_GROUND", "ANIM_GROUND_TO_FALLING",
                                "ANIM_FALLING_TO_GROUND_EDITING", "ANIM_GROUND_TO_FALLING_EDITING"};
        array<string> sequences = {"0", "2", "3", "1", "4", "5", "7", "9", "6", "8"};
        for (uint event = 0; event < events.length(); ++event)
            variant.animations.insertLast(editor::Field(events[event], sequences[event]));
        variant.sounds.insertLast(editor::Field("SOUND_CREATED", "P2Editor.PlaceCube"));
        variant.sounds.insertLast(editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandCube"));
        variant.sounds.insertLast(editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseCube"));
        variant.sounds.insertLast(editor::Field("SOUND_DELETED", "P2Editor.RemoveCube"));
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
}
