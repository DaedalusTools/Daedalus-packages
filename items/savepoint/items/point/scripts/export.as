namespace savepoint {
    enum SavepointExportConstants {
        SAVEPOINT_MAP_COLLISION_CONTENTS = 9
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_contents = SAVEPOINT_MAP_COLLISION_CONTENTS;
        if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0)
            result.diagnostic = "Savepoint has no input or output signals.";
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0) return;
        InstanceDraft@ savepoint = builder.instance(
            "savepoint.point:prefab", input.target, input.origin.x, input.origin.y, input.origin.z);
        // Retain the selected instance's authored transform.
        savepoint.angles(input.item.angles.x + input.item.render_angles.x,
                         input.item.angles.y + input.item.render_angles.y,
                         input.item.angles.z + input.item.render_angles.z);
    }
}
