namespace square_light {
    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        if (!input.item.hidden) result.models.insertLast(editor::Model());
        return result;
    }
}
