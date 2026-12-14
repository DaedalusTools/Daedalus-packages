namespace trigger_button {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        // Use the registered mounted-item lifecycle; the package owns button occupancy and export.
        result.target_name = "button_trigger";
        result.handle = editor::HANDLE_NONE;
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);
        result.output_channels.insertLast("CONNECTION_STANDARD");

        editor::Variant variant;
        variant.id = "standard";
        variant.name = "Trigger Button";
        variant.tooltip = "TRIGGER BUTTON";
        variant.icon = "trigger_button.trigger_button:icon";
        variant.models.insertLast(editor::Asset("trigger_button.trigger_button:editor_model"));
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceButton"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandButton"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseButton"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveButton")
        };
        result.variants.insertLast(variant);

        editor::Voxel mount;
        editor::VoxelSurface surface;
        surface.has_position = false;
        surface.has_normal = true;
        surface.normal = editor::Vector(0, 0, 1);
        mount.surfaces.insertLast(surface);
        result.voxels.insertLast(mount);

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
}
