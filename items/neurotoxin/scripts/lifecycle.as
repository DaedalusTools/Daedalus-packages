namespace neurotoxin {
    editor::BooleanResult enabled(const editor::ItemInput &in input) {
        editor::BooleanResult result;
        result.value = input.item.enabled();
        return result;
    }

    editor::EditPlan set_enabled(const editor::EnablementInput &in input) {
        editor::EditPlan result;
        result.state(input.item.identity, "Enabled", input.enabled ? "1" : "0");
        return result;
    }
}
