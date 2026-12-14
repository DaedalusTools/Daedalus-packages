namespace cube_cleaner {
    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        result.features = {"Gel", "Water", "WaterGel", "ClearGel"};
        return result;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        const int WATER_PAINT_KIND = 4;
        editor::ExportPlan result;
        result.embedded = false;
        result.requires_paintmap = true;
        result.paint_kinds.insertLast(WATER_PAINT_KIND);
        if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0)
            result.diagnostic = "Cube cleaner does not support connections.";
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0) return;
        InstanceDraft@ cleaner = builder.instance(
            "cube_cleaner:cleaner_instance", input.target,
            input.origin.x, input.origin.y, input.origin.z);
    }
}
