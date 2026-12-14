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
        variant.models.insertLast(editor::Asset("cube:prev_cube_mdl"));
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
