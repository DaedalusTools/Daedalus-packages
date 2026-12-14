namespace pedestal_button {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "bt";
        result.handle = editor::HANDLE_FOUR_DIRECTIONS;
        result.export_offset = editor::Vector(64, 64, 64);
        result.hidden_properties.insertLast("TimerSound");
        result.output_channels.insertLast("CONNECTION_STANDARD");
        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Pedestal Button";
        variant.icon = "pedestal_button.button:icon";
        variant.models.insertLast(editor::Asset("pedestal_button.button:prev_switch_mdl"));
        variant.sounds.insertLast(editor::Field("SOUND_CREATED", "P2Editor.PlaceButton"));
        variant.sounds.insertLast(editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandButton"));
        variant.sounds.insertLast(editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseButton"));
        variant.sounds.insertLast(editor::Field("SOUND_DELETED", "P2Editor.RemoveButton"));
        result.variants.insertLast(variant);
        editor::Voxel voxel;
        // Use a 64-by-64 footprint before applying the button's rotation.
        for (int x = 0; x < 2; ++x)
            for (int y = 1; y <= 2; ++y)
                for (int z = 0; z < 2; ++z) {
                    editor::VoxelSurface surface(editor::Vector(x, y, z));
                    surface.has_normal = true;
                    surface.normal = editor::Vector(0, 0, 1);
                    voxel.surfaces.insertLast(surface);
                }
        result.voxels.insertLast(voxel);
        for (int side = 0; side < 2; ++side)
            for (int slot = 0; slot < 4; ++slot) {
                editor::ConnectionPoint point;
                point.position = editor::Vector(side == 0 ? -1 : 2, 6 - slot * 2, 0);
                point.direction = editor::Vector(side == 0 ? 1 : -1, 0, 0);
                point.signage_offset = editor::Vector(side == 0 ? -2 : 3, 7 - slot * 2, 0);
                point.priority = side == 0 ? 0 : 2;
                point.group = side == 0 ? 0 : 3;
                result.connection_points.insertLast(point);
            }
        for (int side = 0; side < 2; ++side) {
            editor::ConnectionPoint point;
            point.position = editor::Vector(0, side == 0 ? -1 : 8, 0);
            point.direction = editor::Vector(0, side == 0 ? 1 : -1, 0);
            point.signage_offset = editor::Vector(1, side == 0 ? -2 : 9, 0);
            point.priority = 1;
            point.group = side + 1;
            result.connection_points.insertLast(point);
        }
        return result;
    }
}
