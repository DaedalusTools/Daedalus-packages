namespace cube_package {
    editor::Item fixed_variant(const editor::Item &in item, const string &in cube_type) {
        editor::Item result = item;
        result.child = "cube";
        result.properties.resize(0);
        for (uint i = 0; i < item.properties.length(); ++i) {
            string key = item.properties[i].name;
            if (key != "CubeType" && key != "DropperEnabled" && key != "AutoDrop" && key != "AutoRespawn")
                result.properties.insertLast(item.properties[i]);
        }
        result.properties.insertLast(editor::Field("CubeType", cube_type));
        result.properties.insertLast(editor::Field("DropperEnabled", item.enabled() ? "1" : "0"));
        result.properties.insertLast(editor::Field("AutoDrop", "1"));
        result.properties.insertLast(editor::Field("AutoRespawn", "1"));
        return result;
    }

    // Foreign callers use public properties/enablement, never a child's private state.
    editor::EditPlan public_plan(const editor::EditPlan &in source, const editor::Item &in self) {
        editor::EditPlan result;
        for (uint index = 0; index < source.edits.length(); ++index) {
            editor::Edit edit = source.edits[index];
            if (edit.operation == "property" && edit.target == self.identity && !self.has_property(edit.key))
                continue;
            if (edit.operation == "create")
                edit.child = "cube:" + edit.child;
            if (edit.operation == "state" && edit.target != self.identity && edit.key == "Enabled") {
                edit.operation = "public_enabled";
                edit.key = "";
            }
            result.edits.insertLast(edit);
        }
        return result;
    }
}
