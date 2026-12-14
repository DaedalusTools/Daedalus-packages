namespace funnel {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (!(input.property == "StartEnabled" || input.property == "StartReversed"))
            result.control = "none";
        return result;
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "tb";
        result.export_offset = editor::Vector(64, 64, 64);
        result.input_channels = {"CONNECTION_STANDARD", "CONNECTION_TBEAM_POLARITY"};
        // Accept the connected item's standard output as the polarity signal.
        result.input_source_channels = {editor::Field("CONNECTION_TBEAM_POLARITY", "CONNECTION_STANDARD")};
        result.hidden_properties = {"ConnectionCount", "ConnectionCountPolarity"};
        result.property_effects = {editor::Field("ConnectionCount", "1"),
                                  editor::Field("ConnectionCountPolarity", "1"),
                                  editor::Field("StartEnabled", "1"), editor::Field("StartReversed", "1")};
        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Excursion Funnel";
        variant.icon = "funnel.emitter:icon";
        variant.models.insertLast(editor::Asset("funnel.emitter:prev_tbeam_mdl"));
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
        result.variants.insertLast(variant);
        editor::Voxel mount;
        editor::VoxelSurface surface;
        surface.has_position = false;
        surface.has_normal = true;
        surface.normal = editor::Vector(0, 0, 1);
        mount.surfaces.insertLast(surface);
        result.voxels.insertLast(mount);
        editor::Voxel embedded;
        // Embedded voxels sit one local Z step behind the mount.
        embedded.position = editor::Vector(0, 0, -1);
        embedded.embedded = true;
        embedded.anchor = false;
        embedded.collide_type = embedded.collide_against = 0;
        result.voxels.insertLast(embedded);
        editor::EmbeddedSolid backing;
        backing.center = editor::Vector(64, 64, 128);
        backing.dimensions = editor::Vector(128, 128, 4);
        backing.grid = 4;
        result.embedded_solids.insertLast(backing);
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
        return result;
    }

    editor::SignalRoutingPlan routing(const editor::ItemInput &in input) {
        editor::SignalRoutingPlan result;
        result.input_a = "CONNECTION_STANDARD";
        result.input_b = "CONNECTION_TBEAM_POLARITY";
        return result;
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        result.features = {"Funnel", "ExcursionFunnel"};
        return result;
    }
}
