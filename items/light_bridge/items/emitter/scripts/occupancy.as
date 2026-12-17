namespace light_bridge {
    editor::ProjectionQueries occupancy_queries(const editor::ItemInput &in input) {
        editor::ProjectionQueries result;
        if (!input.item.hidden)
            result.rays.insertLast(field_ray(input.item));
        return result;
    }

    void append_patch(editor::OccupiedVoxel &inout voxel, const editor::Vector &in quarter,
                      const editor::Vector &in tangent, const editor::Vector &in normal, int selector) {
        // Record the six sample directions for each quarter-cell.
        editor::Vector across = tangent.x != 0 ? editor::Vector(0, 1, 0) : editor::Vector(1, 0, 0);
        editor::Vector up = tangent.z != 0 ? editor::Vector(0, 1, 0) : editor::Vector(0, 0, 1);
        int first_across = normal.dot(across) < 0 ? 4 - selector : 0;
        int last_across = normal.dot(across) > 0 ? selector : 4;
        int first_up = normal.dot(up) < 0 ? 4 - selector : 0;
        int last_up = normal.dot(up) > 0 ? selector : 4;
        voxel.full = false;
        editor::Vector positive = tangent.x + tangent.y + tangent.z < 0 ? tangent * -1 : tangent;
        editor::Region region;
        region.minimum = quarter + across * first_across + up * first_up;
        region.maximum = quarter + across * last_across + up * last_up + positive;
        voxel.sample_regions.insertLast(region);
    }

    editor::OccupancyPlan occupancy(const editor::OccupancyInput &in input) {
        // Record the mount voxel before its inclusive field voxels.
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        result.replace_voxels = true;
        if (!result.visible)
            return result;

        editor::Vector tangent = input.item.pose.forward;
        editor::Vector positive = tangent.x + tangent.y + tangent.z < 0 ? tangent * -1 : tangent;
        double projected_offset = (input.item.pose.offset + editor::Vector(0.5, 0.5, 0.5)).dot(positive);
        array<editor::Vector> lanes;
        // Samples within 0.15 units of each quarter center count as occupied.
        for (int lane = 0; lane < 4; ++lane)
            if (abs(projected_offset - (lane * 0.25 + 0.125)) <= 0.15)
                lanes.insertLast(positive * lane);

        editor::OccupiedVoxel mount;
        mount.position = input.item.pose.cell;
        mount.collide_type = 0xffffffff;
        mount.collide_against = 1;
        mount.anchor = mount.full = true;
        for (uint lane = 0; lane < lanes.length(); ++lane)
            append_patch(mount, lanes[lane], tangent, input.item.pose.normal, 1);
        result.voxels.insertLast(mount);

        int distance = int(abs((input.projection_hits[0] - input.item.pose.cell).dot(input.item.pose.normal)));
        for (int step = 0; step <= distance; ++step) {
            editor::OccupiedVoxel field;
            field.position = input.item.pose.cell + input.item.pose.normal * step;
            field.full = true;
            field.may_own_surface = false;
            for (uint lane = 0; lane < lanes.length(); ++lane)
                append_patch(field, lanes[lane], tangent, editor::Vector(), 4);
            result.voxels.insertLast(field);
        }
        return result;
    }
}
