namespace savepoint {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "sp";
        result.handle = editor::HANDLE_NONE;
        result.facing = editor::FACING_DOWN;
        result.can_anchor_on_barriers = true;
        result.can_anchor_on_fields = true;
        result.occupies_voxel = false;
        result.export_offset = editor::Vector(64, 64, 64);

        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Save Point";
        variant.icon = "savepoint.point:icon";
        variant.models.insertLast(editor::Asset("savepoint.point:editor_model"));
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
        result.variants.insertLast(variant);
        return result;
    }

    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        return editor::OccupancyPlan();
    }
}
