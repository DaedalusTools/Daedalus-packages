namespace square_light {
    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        result.terrain_clearance_depth = 1;
        return result;
    }

    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "LightColor") {
            result.feedback = "focus";
        } else {
            result.control = "none";
        }
        return result;
    }

    enum SquareLightConstants {
        FACE_COLOR_COUNT = 2,
        WHITE_FACE = 0,
        BLACK_FACE = 1,
        BORDER_WIDTH = 32,
        BORDER_CENTER = BORDER_WIDTH / 2,
        EMBED_DEPTH = 4,
        EMBED_GRID_FOUR_BY_FOUR = 3
    }

    array<string> color_names() {
        return {"warm", "neutral", "cool"};
    }

    string instance_resource(uint slot) {
        const array<string> colors = color_names();
        return "square_light.light:" + colors[slot / FACE_COLOR_COUNT] + "_instance";
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.subtype_property = "LightColor";
        result.target_name = "sqlight";
        result.handle = editor::HANDLE_NONE;
        result.facing = editor::FACING_UP;
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);

        const array<string> colors = color_names();
        const array<string> names = {"Square Warm Light", "Square Neutral Light", "Square Cool Light"};
        for (uint index = 0; index < colors.length(); ++index) {
            editor::Variant variant;
            variant.id = colors[index];
            variant.name = variant.tooltip = names[index];
            variant.icon = "square_light.light:" + colors[index] + "_icon";
            variant.models.insertLast(editor::Asset("square_light.light:" + colors[index] + "_editor_model"));
            variant.sounds = {
                editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
                editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
                editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
                editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
            };
            result.variants.insertLast(variant);
        }

        editor::Voxel occupied;
        for (int x = 1; x <= 2; ++x)
            for (int y = 1; y <= 2; ++y)
                occupied.surfaces.insertLast(editor::VoxelSurface(editor::Vector(x, y, 0)));
        result.voxels.insertLast(occupied);
        editor::Voxel embedded;
        embedded.position = editor::Vector(0, 0, -1);
        embedded.embedded = true;
        embedded.anchor = false;
        embedded.collide_type = embedded.collide_against = 0;
        result.voxels.insertLast(embedded);

        for (int axis = 0; axis < 2; ++axis)
            for (int side = 0; side < 2; ++side) {
                double edge_center = side == 0 ? BORDER_CENTER : editor::CELL_SIZE - BORDER_CENTER;
                editor::EmbeddedSolid border;
                border.center = axis == 0 ? editor::Vector(editor::CELL_CENTER, edge_center, editor::CELL_SIZE) :
                                            editor::Vector(edge_center, editor::CELL_CENTER, editor::CELL_SIZE);
                border.dimensions = axis == 0 ? editor::Vector(editor::CELL_SIZE, BORDER_WIDTH, EMBED_DEPTH) :
                                                editor::Vector(BORDER_WIDTH, editor::CELL_SIZE - 2 * BORDER_WIDTH, EMBED_DEPTH);
                border.grid = EMBED_GRID_FOUR_BY_FOUR;
                result.embedded_solids.insertLast(border);
            }
        return result;
    }
}
