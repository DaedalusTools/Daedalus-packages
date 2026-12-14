namespace square_light {
    int selected_subtype(const editor::Item &in item) {
        string value = item.property("LightColor", "warm");
        for (uint index = 0; index < color_names().length(); ++index)
            if (value == color_names()[index] && (item.subtype == -1 || item.subtype == int(index)))
                return int(index);
        return -1;
    }

    uint instance_slot(const editor::ExportInput &in input) {
        // Each subtype has a white-face and a black-face instance slot.
        return uint(selected_subtype(input.item)) * FACE_COLOR_COUNT +
               (input.backing_face_is_portalable ? WHITE_FACE : BLACK_FACE);
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        if (selected_subtype(input.item) < 0) {
            result.diagnostic = "Square-light LightColor must match its warm, neutral, or cool subtype.";
            return result;
        }
        if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0) {
            result.diagnostic = "Square light has no input or output signals.";
            return result;
        }
        result.overlay_free_sources.insertLast(instance_resource(instance_slot(input)));
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        InstanceDraft@ light = builder.instance(
            instance_resource(instance_slot(input)), input.target, input.origin.x, input.origin.y, input.origin.z);
        editor::Vector angles = input.item.angles + input.item.render_angles;
        light.angles(angles.x, angles.y, angles.z);
    }
}
