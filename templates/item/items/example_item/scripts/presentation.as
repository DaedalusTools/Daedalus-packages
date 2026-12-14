namespace example_item {
    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan plan;
        if (!input.item.hidden)
            plan.models.insertLast(editor::Model());
        return plan;
    }
}
