namespace angled_shape {
    editor::Definition build_definition(bool corner) {
        editor::Definition result;
        result.subtype_property = "Angle";
        result.handle = editor::HANDLE_FOUR_DIRECTIONS;
        result.facing = editor::FACING_DOWN;
        result.export_offset = editor::Vector(editor::CELL_CENTER,
                                              editor::CELL_CENTER,
                                              editor::CELL_CENTER);

        array<string> angles = {"60", "45", "30"};
        for (uint index = 0; index < angles.length(); ++index) {
            string angle = angles[index];
            string kind = corner ? "corner" : "block";
            editor::Variant variant;
            variant.id = angle;
            variant.name = variant.tooltip = angle + " degrees";
            variant.icon = "angled_shape." + (corner ? "corner:" : "block:") + kind + "_" + angle + "_icon";
            variant.models.insertLast(editor::Asset("angled_shape:" + kind + "_" + angle + "_model"));
            // Each captured Angled Shape model contains only sequence 0 ("idle").
            variant.animations = {
                editor::Field("ANIM_IDLE", "0"),
                editor::Field("ANIM_EDITING_ACTIVATE", "0"),
                editor::Field("ANIM_EDITING_DEACTIVATE", "0")
            };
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

    editor::Definition block_definition(const editor::ItemInput &in input) {
        return build_definition(false);
    }

    editor::Definition corner_definition(const editor::ItemInput &in input) {
        return build_definition(true);
    }
}
