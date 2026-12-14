namespace wall_marker {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "special_marker";
        result.handle = editor::HANDLE_EIGHT_POSITIONS;
        result.facing = editor::FACING_DOWN;
        result.occupies_voxel = false;
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);

        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Wall Marker";
        variant.icon = "wall_marker.marker:icon";
        variant.models.insertLast(editor::Asset("wall_marker:editor_mdl"));
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceButton"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.DropperDisabled"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.DropperEnabled"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveButton")
        };
        result.variants.insertLast(variant);

        editor::Voxel mount;
        mount.position = editor::Vector();
        mount.collide_type = editor::COLLIDE_NOTHING;
        mount.collide_against = editor::COLLIDE_NOTHING;
        editor::VoxelSurface surface;
        surface.has_position = false;
        surface.has_normal = true;
        surface.normal = editor::Vector(0, 0, 1);
        mount.surfaces.insertLast(surface);
        result.voxels.insertLast(mount);
        return result;
    }
}
