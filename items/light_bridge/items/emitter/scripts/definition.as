namespace light_bridge {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (!(input.property == "StartEnabled"))
            result.control = "none";
        return result;
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "lb";
        result.handle = editor::HANDLE_SIX_POSITIONS;
        result.facing = editor::FACING_UP;
        result.export_offset = editor::Vector(64, 64, 64);
        result.input_channels.insertLast("CONNECTION_STANDARD");
        result.hidden_properties.insertLast("ConnectionCount");
        result.property_effects = {editor::Field("ConnectionCount", "1"), editor::Field("StartEnabled", "1")};

        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Light Bridge";
        variant.icon = "light_bridge.emitter:icon";
        variant.models.insertLast(editor::Asset("light_bridge.emitter:prev_bridge_mdl"));
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
        result.variants.insertLast(variant);

        editor::Voxel mount;
        editor::VoxelSurface surface;
        surface.has_position = false;
        surface.has_normal = true;
        surface.normal = editor::Vector(0, 0, 1);
        mount.surfaces.insertLast(surface);
        result.voxels.insertLast(mount);

        for (int side = 0; side < 2; ++side)
            for (int slot = 0; slot < 4; ++slot) {
                editor::ConnectionPoint point;
                point.direction = editor::Vector(side == 0 ? 1 : -1, 0, 0);
                point.position = editor::Vector(side == 0 ? 2 : 5, slot * 2, 0);
                point.signage_offset = editor::Vector(side == 0 ? 1 : 6, slot * 2 + 1, 0);
                point.priority = 1;
                result.connection_points.insertLast(point);
            }
        for (int side = 0; side < 2; ++side) {
            editor::ConnectionPoint point;
            point.direction = editor::Vector(0, side == 0 ? 1 : -1, 0);
            point.position = editor::Vector(3, side == 0 ? -1 : 8, 0);
            point.signage_offset = editor::Vector(4, side == 0 ? -2 : 9, 0);
            result.connection_points.insertLast(point);
        }
        return result;
    }
}
