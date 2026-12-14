namespace angled_shape {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input, bool corner) {
        editor::PropertyMenuPlan result;
        // The authored ordinary 60-degree block never transfers overlays.
        result.enabled = input.property != "TransferOverlays" || supports_overlay_transfer(input.item, corner);
        if (input.accepted != "" && input.previous != input.accepted)
            result.feedback = input.property == "Angle" ? "focus" : input.accepted == "1" ? "enable" : "disable";
        return result;
    }

    editor::PropertyMenuPlan block_property_menu(const editor::PropertyMenuInput &in input) {
        return property_menu(input, false);
    }

    editor::PropertyMenuPlan corner_property_menu(const editor::PropertyMenuInput &in input) {
        return property_menu(input, true);
    }
}
