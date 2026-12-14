namespace pedestal_button {
    editor::ScenePlan scene(const editor::ItemInput &in input) {
        editor::ScenePlan result;
        if (!input.item.hidden)
            result.models.insertLast(editor::Model());
        return result;
    }
}
