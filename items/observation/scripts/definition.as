namespace observation {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "or";
        result.export_offset = editor::Vector(64, 64, 64);
        result.copyable = true;
        result.subdivides_mounting_surface = true;
        // The editor permits deleting the primary room's observation item.
        result.deletable = true;
        result.invalid_surfaces = 3;
        result.facing = editor::FACING_UP;
        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Observation Room";
        variant.in_palette = true;
        variant.icon = "observation:icon";
        variant.models.insertLast(editor::Asset("observation:prev_obs_office_1x1_mdl"));
        variant.models.insertLast(editor::Asset("observation:prev_obs_room_mdl"));
        variant.models.insertLast(editor::Asset("observation:prev_obs_office_1x1_mdl"));
        variant.models.insertLast(editor::Asset("observation:room_preview_64"));
        variant.models.insertLast(editor::Asset("observation:frame_ribs_128"));
        variant.models.insertLast(editor::Asset("observation:drawer_employee"));
        variant.models.insertLast(editor::Asset("observation:glass_128"));
        variant.models.insertLast(editor::Asset("observation:glass_64"));
        variant.models.insertLast(editor::Asset("observation:frame_128"));
        variant.models.insertLast(editor::Asset("observation:frame_64"));
        variant.models.insertLast(editor::Asset("observation:frame_end"));
        variant.models.insertLast(editor::Asset("observation:glazing_128"));
        variant.models.insertLast(editor::Asset("observation:glazing_64"));
        variant.models.insertLast(editor::Asset("observation:glazing_128_start"));
        variant.models.insertLast(editor::Asset("observation:glazing_128_end"));
        variant.models.insertLast(editor::Asset("observation:glazing_128_single"));
        variant.models.insertLast(editor::Asset("observation:glazing_64_single"));
        variant.models.insertLast(editor::Asset("observation:frame_rib"));
        add_extra_furnishing_assets(variant);
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
        result.variants.insertLast(variant);
        editor::Voxel anchor;
        anchor.position = editor::Vector(0, 0, 0);
        editor::VoxelSurface surface;
        surface.has_position = false; surface.has_normal = true;
        surface.normal = editor::Vector(0, 0, 1);
        anchor.surfaces.insertLast(surface);
        result.voxels.insertLast(anchor);
        // Source embedded-volume endpoints, normalized to local voxel coordinates.
        for (int x = -1; x <= 1; ++x)
            for (int y = -1; y <= 1; ++y)
                for (int z = -2; z <= -1; ++z) {
                    editor::Voxel voxel;
                    voxel.position = editor::Vector(x, y, z);
                    voxel.embedded = true; voxel.anchor = false;
                    voxel.collide_type = voxel.collide_against = 0;
                    result.voxels.insertLast(voxel);
                }
        return result;
    }

    editor::Definition extent_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.deletable = result.copyable = result.occupies_voxel = false;
        result.pseudo_handle = true;
        editor::Variant variant;
        variant.id = "extent";
        variant.name = variant.tooltip = "Observation room extent";
        variant.in_palette = false;
        variant.models.insertLast(editor::Asset("editor_contract:prev_grip_trianglesmall_handle_mdl",
                                                "editor_contract:prev_mats_grip_png_handle"));
        result.variants.insertLast(variant);
        return result;
    }

    editor::GridPlan extent_grid(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = result.owned_footprint = true;
        result.shared_owner_footprint = true;
        return result;
    }

    editor::OccupancyPlan extent_occupancy(const editor::ItemInput &in input) {
        return editor::OccupancyPlan();
    }

    editor::ExportPlan extent_export(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        return result;
    }

    editor::PointEntities extent_points(const editor::ExportInput &in input) {
        return editor::PointEntities();
    }
}
