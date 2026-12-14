namespace paint {
    int paint_type_index(const string &in value) {
        const array<string> types = {"bounce", "speed", "portal", "erase", "reflection"};
        return types.find(value);
    }
    int paint_flow_index(const string &in value) {
        const array<string> flows = {"light", "medium", "heavy", "drip", "bomb"};
        return flows.find(value);
    }

    editor::Definition definition(bool dropper, bool reflection) {
        editor::Definition result;
        result.target_name = dropper ? "pd" : reflection ? "psr" : "ps";
        result.export_offset = editor::Vector(64, 64, 64);
        result.can_anchor_on_fields = !dropper;
        result.hidden_properties.insertLast("PaintExportType");
        result.property_effects.insertLast(editor::Field("DropperEnabled", "4294967295"));
        result.property_effects.insertLast(editor::Field("PaintType", "4294967295"));
        result.property_effects.insertLast(editor::Field("ConnectionCount", "1"));
        array<string> names = {"Repulsion Gel", "Propulsion Gel", "Conversion Gel", "Cleansing Gel", "Reflection Gel"};
        array<string> colors = {"blue", "orange", "white", "water", "grey"};
        array<string> variants = {"bounce", "speed", "portal", "water", "reflection"};
        if (!dropper && !reflection) result.subtype_property = "PaintType";
        for (int type = reflection ? 4 : 0; type < (dropper || reflection ? 5 : 4); ++type) {
            editor::Variant variant;
            variant.id = dropper ? "dropper" : variants[type];
            variant.name = variant.tooltip = dropper ? "Gel Dropper" : names[type];
            variant.in_palette = !dropper;
            if (!dropper) variant.icon = (reflection ? "paint.reflection:" : "paint.splat:") + variants[type] + "_icon";
            if (dropper) {
                for (uint model = 0; model < colors.length(); ++model)
                    variant.models.insertLast(editor::Asset(model == 4 ? "paint:reflection_dropper_model" :
                                                           "paint.dropper:prev_paint_drop_" + colors[model] + "_mdl"));
            } else {
                variant.models.insertLast(editor::Asset(reflection ? "paint:reflection_splat_model" :
                                                       "paint.splat:prev_paint_splat_" + colors[type] + "_mdl"));
            }
            variant.sounds.insertLast(editor::Field("SOUND_CREATED", "P2Editor.Gel_Placement"));
            variant.sounds.insertLast(editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandPaint"));
            variant.sounds.insertLast(editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapsePaint"));
            variant.sounds.insertLast(editor::Field("SOUND_DELETED", "P2Editor.RemovePaint"));
            result.variants.insertLast(variant);
            if (dropper) break;
        }
        editor::Voxel voxel;
        for (int x = dropper ? 0 : 1; x <= (dropper ? 3 : 2); ++x)
            for (int y = dropper ? 0 : 1; y <= (dropper ? 3 : 2); ++y)
                for (int z = 0; z <= (dropper ? 2 : 0); ++z)
                    voxel.surfaces.insertLast(editor::VoxelSurface(editor::Vector(x, y, z)));
        result.voxels.insertLast(voxel);
        if (dropper) {
            result.hidden_properties.insertLast("ConnectionCount");
            result.input_channels.insertLast("CONNECTION_STANDARD");
            for (int side = 0; side < 4; ++side)
                for (int slot = 0; slot < 2; ++slot) {
                    editor::ConnectionPoint point;
                    if (side < 2) {
                        point.direction = editor::Vector(side == 0 ? 1 : -1, 0, 0);
                        point.position = editor::Vector(side == 0 ? -1 : 8, 3 + slot, 0);
                        point.signage_offset = editor::Vector(side == 0 ? -2 : 9, slot == 0 ? 2 : 5, 0);
                    } else {
                        point.direction = editor::Vector(0, side == 2 ? 1 : -1, 0);
                        point.position = editor::Vector(3 + slot, side == 2 ? -1 : 8, 0);
                        point.signage_offset = editor::Vector(slot == 0 ? 2 : 5, side == 2 ? -2 : 9, 0);
                    }
                    result.connection_points.insertLast(point);
                }
        }
        return result;
    }
}
