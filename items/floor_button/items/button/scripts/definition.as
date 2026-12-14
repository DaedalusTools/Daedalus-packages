namespace floor_button {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.subtype_property = "ButtonType";
        result.target_name = "bt";
        result.export_offset = editor::Vector(64, 64, 64);
        result.output_channels.insertLast("CONNECTION_STANDARD");
        array<string> names = {"Weighted Button", "Cube Button", "Sphere Button"};
        array<string> identities = {"weighted", "cube", "sphere"};
        array<string> models = {"floor_button.button:prev_buttonweight_mdl", "floor_button.button:prev_buttoncube_mdl", "floor_button.button:prev_buttonball_mdl"};
        for (uint index = 0; index < names.length(); ++index) {
            editor::Variant variant;
            variant.id = identities[index];
            variant.name = variant.tooltip = names[index];
            variant.icon = "floor_button.button:" + identities[index] + "_icon";
            variant.models.insertLast(editor::Asset(models[index]));
            variant.sounds.insertLast(editor::Field("SOUND_CREATED", "P2Editor.PlaceButton"));
            variant.sounds.insertLast(editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandButton"));
            variant.sounds.insertLast(editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseButton"));
            variant.sounds.insertLast(editor::Field("SOUND_DELETED", "P2Editor.RemoveButton"));
            result.variants.insertLast(variant);
        }
        editor::Voxel voxel;
        editor::VoxelSurface surface;
        surface.has_position = false;
        surface.has_normal = true;
        surface.normal = editor::Vector(0, 0, 1);
        voxel.surfaces.insertLast(surface);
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

    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "ButtonType")
            result.feedback = "focus";
        else if (input.property == "TimerDelay")
            result.control = "timer";
        else
            result.control = "none";
        return result;
    }
}
