namespace fizzler {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "HazardType") {
            result.feedback = "focus";
        } else if (!(input.property == "StartEnabled")) {
            result.control = "none";
        }
        return result;
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.subtype_property = "HazardType";
        result.target_name = "fiz";
        result.handle = editor::HANDLE_SIX_POSITIONS;
        result.facing = editor::FACING_HORIZONTAL;
        result.subdivides_mounting_surface = true;
        result.export_offset = editor::Vector(64, 64, 64);
        result.input_channels.insertLast("CONNECTION_STANDARD");
        result.hidden_properties.insertLast("ConnectionCount");
        for (int type = 0; type < 2; ++type) {
            editor::Variant variant;
            variant.id = type == 0 ? "fizzler" : "laserfield";
            variant.name = variant.tooltip = type == 0 ? "Fizzler" : "Discouragement Field";
            variant.icon = type == 0 ? "fizzler.field:fizzler_icon" : "fizzler.field:deathfield_icon";
            variant.models.insertLast(editor::Asset(type == 0 ? "fizzler.field:prev_fizzler_mdl" : "fizzler.field:prev_laserfield_mdl"));
            if (type == 0) {
                variant.sounds.insertLast(editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"));
                variant.sounds.insertLast(editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"));
                variant.sounds.insertLast(editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"));
                variant.sounds.insertLast(editor::Field("SOUND_DELETED", "P2Editor.RemoveOther"));
            }
            result.variants.insertLast(variant);
        }
        for (int side = 0; side < 2; ++side)
            for (int slot = 0; slot < 4; ++slot) {
                editor::ConnectionPoint point;
                point.position = editor::Vector(side == 0 ? 2 : 5, slot * 2, 0);
                point.direction = editor::Vector(side == 0 ? 1 : -1, 0, 0);
                point.signage_offset = editor::Vector(side == 0 ? 1 : 6, slot * 2 + 1, 0);
                result.connection_points.insertLast(point);
            }
        return result;
    }

    editor::Definition extent_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.deletable = result.copyable = result.occupies_voxel = false;
        result.pseudo_handle = true;
        editor::Variant variant;
        variant.id = "extent";
        variant.in_palette = false;
        variant.models.insertLast(editor::Asset("editor_contract:prev_grip_trianglesmall_handle_mdl"));
        result.variants.insertLast(variant);
        return result;
    }

    editor::ExportPlan extent_export(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_contents = 9;
        return result;
    }

    editor::PointEntities extent_points(const editor::ExportInput &in input) { return editor::PointEntities(); }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        if (input.item.property("HazardType") == "fizzler")
            result.features = {"Fizzler"};
        else
            result.features = {"LaserField", "Laser", "Deadly"};
        return result;
    }
}
