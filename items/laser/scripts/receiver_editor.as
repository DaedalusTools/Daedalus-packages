namespace laser_receiver {
    editor::HandlePlan handles(const editor::HandleInput &in input) {
        editor::HandlePlan result;
        result.handle = input.default_handle;
        result.state = input.requested_state;
        string family = is_catcher(input.item.child) ? "catcher" : "relay";
        // Changing the receiver position selects a different child definition.
        if (input.requested_state % 9 == 0)
            result.child = family + "_offset";
        else if (input.requested_state == 11 && is_offset(input.item.child))
            result.child = family + "_center";
        return result;
    }

    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "CatcherOrientation")
            result.feedback = "focus";
        else
            result.control = "none";
        return result;
    }

    editor::ScenePlan scene(const editor::ItemInput &in input) {
        editor::ScenePlan result;
        if (!input.item.hidden) {
            editor::Model model;
            // Use the first model in the resolved subtype.
            model.index = 0;
            result.models.insertLast(model);
        }
        return result;
    }
}
