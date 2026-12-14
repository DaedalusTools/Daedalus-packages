namespace panel {
    int selected_angle(const editor::Item &in item) {
        return angle_index(item.property("AngledPanelType", "angle_45"));
    }

    int angled_model_index(const editor::Item &in item) {
        // Select white, black, or ghost models according to the panel state.
        int angle = selected_angle(item);
        bool deployed = item.property("StartDeployed", "1") != "0";
        if (!deployed) return 8 + angle;
        bool portalable = item.property("Portalable", "1") != "0";
        return (portalable ? 0 : 4) + angle;
    }

    editor::ScenePlan angled_scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        editor::Model model;
        model.index = angled_model_index(input.item);
        result.models.insertLast(model);
        return result;
    }

    editor::ScenePlan flip_scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        editor::Model model;
        model.index = 0;
        result.models.insertLast(model);
        return result;
    }

}
