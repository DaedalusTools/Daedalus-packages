namespace goo {
    editor::EditQueries edit_queries(const editor::ItemInput &in input) {
        editor::EditQueries result;
        result.item_types = {"goo.goo"};
        return result;
    }

    editor::TerrainField field(bool surface) {
        editor::TerrainField result;
        result.id = "goo";
        result.value = surface ? 2 : 1;
        // Grid3b exposes the goo surface without drawing a horizontal water sheet.
        result.texture_index = 7;
        result.tint = 0x96a79e81;
        result.height = surface ? 0.75 : 1;
        result.inset = 0.001;
        result.omit_ceiling = surface;
        return result;
    }

    void fill(editor::EditPlan &inout result, const editor::Item &in item) {
        // Seed the field and fill connected cells below it, replacing older surfaces.
        editor::FieldFill command;
        command.operation = "flood";
        command.id = "goo";
        command.seed = item.pose.cell;
        command.replace_boundary = true;
        command.boundary = field(true);
        command.interior = field(false);
        command.directions = {
            editor::Vector(-1, 0, 0), editor::Vector(0, -1, 0), editor::Vector(0, 0, -1),
            editor::Vector(1, 0, 0), editor::Vector(0, 1, 0), editor::Vector(0, 0, 1)
        };
        result.field_edits.insertLast(command);
    }

    editor::EditPlan rebuild(const array<editor::Item> &in items, uint self = 0,
                             bool include_self = true, bool override_enabled = false, bool enabled = true) {
        // Clear the field before rebuilding its terrain values.
        // Reapply active visible seeds in identity order; removal excludes the removed item.
        editor::EditPlan result;
        editor::FieldFill clear;
        clear.operation = "clear";
        clear.id = "goo";
        result.field_edits.insertLast(clear);
        for (uint index = 0; index < items.length(); ++index) {
            const editor::Item item = items[index];
            bool active = override_enabled && item.identity == self ? enabled : item.enabled();
            if (item.type == "goo.goo" && !item.hidden && active && (include_self || item.identity != self))
                fill(result, item);
        }
        return result;
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::EditPlan result;
        if (!input.item.hidden && input.item.enabled()) fill(result, input.item);
        return result;
    }

    editor::EditPlan restored(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        if (!input.item.hidden && input.item.enabled()) fill(result, input.item);
        return result;
    }

    editor::EditPlan prepare_terrain_edit(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        editor::FieldFill clear;
        clear.operation = "clear";
        clear.id = "goo";
        result.field_edits.insertLast(clear);
        return result;
    }

    editor::EditPlan finish_terrain_edit(const editor::RelatedInput &in input) {
        return rebuild(input.items);
    }

    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        return rebuild(input.items);
    }

    editor::EditPlan removing(const editor::RelatedInput &in input) {
        return rebuild(input.items, input.item.identity, false);
    }

    editor::ValidationPlan validation(const editor::ValidationInput &in input) {
        // Goo remains valid when submerged.
        editor::ValidationPlan result;
        result.errors = input.errors & ~4;
        return result;
    }

    editor::BooleanResult enabled(const editor::ItemInput &in input) {
        editor::BooleanResult result;
        result.value = input.item.enabled();
        return result;
    }

    editor::EditPlan set_enabled(const editor::EnablementInput &in input) {
        editor::EditPlan result = rebuild(input.items, input.item.identity, true, true, input.enabled);
        result.state(input.item.identity, "Enabled", input.enabled ? "1" : "0");
        return result;
    }
}
