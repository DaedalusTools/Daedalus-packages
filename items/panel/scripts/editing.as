namespace panel {
    class ValidationInput {
        uint errors = 0;
        bool anchor_field_one = false;
    }

    editor::ValidationPlan validation(const ValidationInput &in input) {
        // Only interior goo keeps the submerged error.
        editor::ValidationPlan result;
        result.errors = input.anchor_field_one ? input.errors : input.errors & ~uint(4);
        return result;
    }

    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "AngledPanelType") {
            int before = angle_index(input.previous), after = angle_index(input.accepted);
            if (before >= 0 && after >= 0 && before != after)
                result.feedback = after < before ? "raise" : "lower";
        } else if (!(input.property == "StartDeployed" || input.property == "StartReversed")) {
            result.control = "none";
        }
        return result;
    }

    editor::EditPlan removal_edits(const editor::RelatedInput &in input) {
        // Standard removal detaches connections and mounted panels; no extra edits are needed here.
        return editor::EditPlan();
    }

    editor::OccupancyPlan declared_occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        return result;
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = true;
        result.occupancy_fit = true;
        return result;
    }

    editor::SurfaceRegistrationPlan surface_registration(const editor::ItemInput &in input) {
        editor::SurfaceRegistrationPlan result;
        result.supports_mounting = true;
        // Use the mounting support surface, not the beam projection.
        result.support_order = input.item.child == "clear" ? 200 : 300;
        return result;
    }

    editor::TerrainCellQueries surface_probe_terrain_queries(const editor::SurfaceProbeInput &in input) {
        editor::TerrainCellQueries result;
        if (input.item.pose.normal.z != -1 || input.item.property("AngledPanelType", "angle_45") != "angle_90")
            return result;
        editor::TerrainCellQuery query;
        query.cell = input.item.pose.cell + editor::Vector(0, 0, 1);
        result.cells.insertLast(query);
        return result;
    }

    editor::SurfaceProbePlan surface_probe(const editor::SurfaceProbeInput &in input) {
        editor::SurfaceProbePlan result;
        if (input.item.pose.normal.z != -1 || input.item.property("AngledPanelType", "angle_45") != "angle_90" ||
            input.second != input.item.pose.cell || (input.flags & 1) == 0 ||
            input.terrain_facts.length() != 1 || input.terrain_facts[0].solid)
            return result;
        result.hit = true;
        return result;
    }

    editor::Vector panel_quarter_position(const editor::Item &in item, int x, int y, int z) {
        editor::Vector center(1.5, 1.5, 1.5);
        return math::rotate_local(editor::Vector(x, y, z) - center, item.pose) + center;
    }

    editor::Region panel_quarter_region(const editor::Item &in item,
                                        const editor::Vector &in minimum,
                                        const editor::Vector &in maximum) {
        editor::Region result;
        result.minimum = editor::Vector(1000000000, 1000000000, 1000000000);
        result.maximum = editor::Vector(-1000000000, -1000000000, -1000000000);
        editor::Vector center(2, 2, 2);
        for (int corner = 0; corner < 8; ++corner) {
            editor::Vector local((corner & 1) != 0 ? maximum.x : minimum.x,
                                 (corner & 2) != 0 ? maximum.y : minimum.y,
                                 (corner & 4) != 0 ? maximum.z : minimum.z);
            editor::Vector point = math::rotate_local(local - center, item.pose) + center;
            result.minimum = math::minimum(result.minimum, point);
            result.maximum = math::maximum(result.maximum, point);
        }
        return result;
    }

    editor::OccupancyPlan flip_occupancy(const editor::OccupancyInput &in input) {
        editor::OccupancyPlan result;
        result.replace_voxels = true;
        result.visible = !input.item.hidden;
        if (!result.visible)
            return result;
        editor::OccupiedVoxel face;
        // Replace the face occupancy and add each rotated quarter-cell surface.
        face.position = input.item.pose.cell;
        face.anchor = true;
        face.collide_type = 0xffffff7d;
        face.collide_against = 1;
        for (int u = 0; u < 4; ++u)
            for (int v = 0; v < 4; ++v) {
                editor::VoxelSurface surface;
                surface.position = panel_quarter_position(input.item, u, v, 0);
                surface.has_normal = true;
                surface.normal = input.item.pose.normal;
                face.surfaces.insertLast(surface);
            }
        face.sample_regions.insertLast(panel_quarter_region(
            input.item, editor::Vector(0, 0, 0), editor::Vector(4, 4, 1)));
        face.sample_regions.insertLast(panel_quarter_region(
            input.item, editor::Vector(1, 0, 1), editor::Vector(3, 4, 2)));
        result.voxels.insertLast(face);
        editor::OccupiedVoxel embedded;
        embedded.position = input.item.pose.cell - input.item.pose.normal;
        embedded.embedded = true;
        embedded.full = true;
        embedded.anchor = false;
        embedded.collide_type = face.collide_type;
        embedded.collide_against = face.collide_against;
        result.voxels.insertLast(embedded);
        return result;
    }

}
