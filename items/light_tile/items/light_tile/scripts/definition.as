namespace light_tile {
    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        result.terrain_clearance_depth = 1;
        return result;
    }

    array<string> color_names() {
        return {"neutral", "warm", "cold"};
    }

    string resource_color(uint subtype) {
        return subtype == 0 ? "cool" : subtype == 1 ? "warm" : "cold";
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.subtype_property = "LightColor";
        result.target_name = "lt";
        result.handle = editor::HANDLE_EIGHT_POSITIONS;
        result.occupies_voxel = false;
        result.subdivides_mounting_surface = true;
        result.export_offset = editor::Vector(64, 64, 64);

        const array<string> colors = color_names();
        const array<string> labels = {"Light Tile Neutral", "Light Tile Warm", "Light Tile Cold"};
        const array<string> icons = {"cool", "warm", "cold"};
        for (uint index = 0; index < colors.length(); ++index) {
            editor::Variant variant;
            variant.id = colors[index];
            variant.name = variant.tooltip = labels[index];
            variant.icon = "light_tile.light_tile:" + icons[index] + "_icon";
            variant.models.insertLast(editor::Asset(
                "light_tile.light_tile:" + resource_color(index) + "_editor_model"));
            variant.sounds = {
                editor::Field("SOUND_CREATED", "P2Editor.PlaceButton"),
                editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.DropperDisabled"),
                editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.DropperEnabled"),
                editor::Field("SOUND_DELETED", "P2Editor.RemoveButton")
            };
            result.variants.insertLast(variant);
        }
        return result;
    }
}
