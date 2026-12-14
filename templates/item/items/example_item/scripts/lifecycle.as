namespace example_item {
    editor::TraceRequest placement_trace(const editor::TraceInput &in input) {
        editor::TraceRequest result;
        result.pose = input.item.pose;
        return result;
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        // The host has created this item; this starter creates no helpers.
        return editor::EditPlan();
    }
}
