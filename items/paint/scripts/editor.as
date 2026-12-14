namespace paint {
    editor::RelationshipPlan relationship(const editor::RelationshipInput &in input) {
        editor::RelationshipPlan result;
        result.maximum_outgoing = result.maximum_incoming = 1;
        result.valid = ((input.source_type == "paint.splat" || input.source_type == "paint.reflection") &&
                        input.target_type == "paint.dropper") ||
                       (input.source_type == "paint.dropper" &&
                        (input.target_type == "paint.splat" || input.target_type == "paint.reflection"));
        return result;
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = true;
        return result;
    }

    // Changing the paint type updates collision categories only.
    editor::OccupancyPlan splat_occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        result.replace_categories = true;
        return result;
    }

    editor::OccupancyPlan dropper_occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden && input.item.enabled();
        return result;
    }
}
