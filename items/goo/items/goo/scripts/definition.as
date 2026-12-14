namespace goo {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "goo";
        result.facing = editor::FACING_UP;
        result.export_offset = editor::Vector(64, 64, 64);
        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Goo";
        variant.icon = "goo.goo:icon";
        variant.models = {editor::Asset("goo.goo:prev_goo_man_mdl"), editor::Asset("goo.goo:prev_goo_man_water_mdl")};
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
        result.variants.insertLast(variant);
        editor::Voxel voxel;
        voxel.collide_type = voxel.collide_against = 0;
        editor::VoxelSurface surface;
        surface.has_position = false;
        surface.has_normal = true;
        surface.normal = editor::Vector(0, 0, 1);
        voxel.surfaces.insertLast(surface);
        result.voxels.insertLast(voxel);
        return result;
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.occupancy_fit = true;
        result.traversable_field = "goo";
        return result;
    }

    editor::OccupancyPlan occupancy(const editor::OccupancyInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        return result;
    }

    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        if (input.item.hidden) return result;
        editor::Model model;
        model.absolute_angles = true;
        // The preview target is 16 units above the model origin.
        model.has_position = true;
        model.position = input.item.draw_position +
                         editor::Vector(0.5, 0.5, field(true).height - 0.125);
        result.models.insertLast(model);
        if ((input.modes & 8) != 0) {
            model.index = 1;
            result.models.insertLast(model);
        }
        return result;
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        return editor::FeaturePlan();
    }
}
