namespace flip_flop {
    enum FlipFlopEditorConstants {
        CONNECTION_EDGE = 8,
        CONNECTION_POINT_NEAR = 3,
        CONNECTION_POINT_FAR = 4,
        CONNECTION_POINT_OUTER = 9,
        CONNECTION_POINT_INNER = 2,
        CONNECTION_SIGNAGE_FAR = 5,
        CONNECTION_POINT_BEYOND = -1
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "flip_flop";
        result.handle = editor::HANDLE_NONE;
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);
        result.input_channels.insertLast("CONNECTION_STANDARD");
        result.output_channels.insertLast("CONNECTION_STANDARD");

        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Toggle Latch";
        variant.icon = "flip_flop.flip_flop:icon";
        variant.models.insertLast(editor::Asset("flip_flop.flip_flop:editor_model"));
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
        result.variants.insertLast(variant);

        for (int side = 0; side < 4; ++side)
            for (int slot = 0; slot < 2; ++slot) {
                editor::ConnectionPoint point;
                if (side < 2) {
                    point.direction = editor::Vector(side == 0 ? 1 : -1, 0, 0);
                    point.position = editor::Vector(side == 0 ? CONNECTION_POINT_BEYOND : CONNECTION_EDGE,
                                                    slot == 0 ? CONNECTION_POINT_NEAR : CONNECTION_POINT_FAR, 0);
                    point.signage_offset = editor::Vector(side == 0 ? -CONNECTION_POINT_INNER : CONNECTION_POINT_OUTER,
                                                          slot == 0 ? CONNECTION_POINT_INNER : CONNECTION_SIGNAGE_FAR, 0);
                } else {
                    point.direction = editor::Vector(0, side == 2 ? 1 : -1, 0);
                    point.position = editor::Vector(slot == 0 ? CONNECTION_POINT_NEAR : CONNECTION_POINT_FAR,
                                                    side == 2 ? CONNECTION_POINT_BEYOND : CONNECTION_EDGE, 0);
                    point.signage_offset = editor::Vector(slot == 0 ? CONNECTION_POINT_INNER : CONNECTION_SIGNAGE_FAR,
                                                          side == 2 ? -CONNECTION_POINT_INNER : CONNECTION_POINT_OUTER, 0);
                }
                result.connection_points.insertLast(point);
            }
        return result;
    }

    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        // StartEnabled sets the initial state.
        editor::PropertyMenuPlan result;
        return result;
    }
}
