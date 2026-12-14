namespace light_strip {
    enum OccupancyConstants {
        OCCUPIED_BAND_COUNT = 4,
        SAMPLE_TOLERANCE_THOUSANDTHS = 150,
        THOUSANDTHS_PER_CELL = 1000
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::EditPlan result;
        editor::Pose pose = input.item.pose;
        // Start one eighth of a cell behind the secondary axis.
        pose.offset = pose.forward * -0.125;
        result.set_pose(input.item.identity, pose);
        return result;
    }
    editor::GridPlan grid(const editor::ItemInput &in input) {
        editor::GridPlan result; result.fine_grid = result.occupancy_fit = true; return result;
    }
    editor::OccupancyPlan occupancy(const editor::OccupancyInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        result.terrain_clearance_depth = 1;
        result.replace_voxels = true;
        // Include all four bands of quarter-surface samples.
        editor::Vector width = input.item.pose.forward;
        if (width.x + width.y + width.z < 0) width = width * -1;
        double projection = (input.item.pose.offset + editor::Vector(0.5, 0.5, 0.5)).dot(width);
        editor::OccupiedVoxel voxel;
        voxel.position = input.item.pose.cell;
        voxel.collide_type = 5; voxel.collide_against = 0;
        voxel.full = false;
        editor::Vector normal = input.item.pose.normal;
        editor::Vector lateral = input.item.pose.forward.cross(normal);
        if (lateral.x + lateral.y + lateral.z < 0) lateral = lateral * -1;
        editor::Vector shift;
        if (normal.x + normal.y + normal.z < 0) shift = normal * -3;
        // The editor includes sample centers within 0.15 units of each band.
        for (int band = 0; band < OCCUPIED_BAND_COUNT; ++band)
            if (abs(projection - (0.125 + 0.25 * band)) <=
                float(SAMPLE_TOLERANCE_THOUSANDTHS) / float(THOUSANDTHS_PER_CELL)) {
                for (int across = 0; across < 4; ++across) {
                    editor::VoxelSurface surface;
                    surface.position = shift + width * band + lateral * across;
                    surface.normal = normal; surface.has_normal = true;
                    voxel.surfaces.insertLast(surface);
                }
            }
        result.voxels.insertLast(voxel);
        return result;
    }
}
