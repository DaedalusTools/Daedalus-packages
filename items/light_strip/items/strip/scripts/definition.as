namespace light_strip {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "ls"; result.export_offset = editor::Vector(64, 64, 64);
        result.handle = editor::HANDLE_EIGHT_POSITIONS; result.preview_handle_state = 4;
        result.subtype_property = "LightColor";
        result.subdivides_mounting_surface = true;
        array<string> colors = {"cool", "warm", "cold", "cool"};
        for (int index = 0; index < 4; ++index) {
            editor::Variant variant;
            string color = colors[index];
            variant.id = index == 3 ? "hidden_cool" : color;
            variant.name = variant.tooltip = color == "warm" ? "Warm Light Strip" :
                                              color == "cold" ? "Cold Light Strip" : "Light Strip";
            variant.icon = "light_strip.strip:" + color + "_icon";
            variant.in_palette = index != 3;
            variant.models.insertLast(editor::Asset(color == "cool" ? "light_strip.strip:prev_light_strip_mdl" :
                                                   "light_strip.strip:" + color + "_model"));
            variant.sounds = {
                editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
                editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
                editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
                editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
            };
            result.variants.insertLast(variant);
        }
        return result;
    }
    editor::FeaturePlan features(const editor::ItemInput &in input) { return editor::FeaturePlan(); }
}
