namespace trigger_button {
    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        result.resources.insertLast("trigger_button.trigger_button:weighted_base_template");
        result.resources.insertLast("trigger_button.trigger_button:pillar_template");
        return result;
    }

    editor::TraceRequest placement_trace(const editor::TraceInput &in input) {
        editor::TraceRequest result;
        result.pose = input.item.pose;
        return result;
    }

    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        result.terrain_clearance_depth = 1;
        result.replace_voxels = true;
        if (!result.visible)
            return result;

        editor::OccupiedVoxel mount;
        mount.position = input.item.pose.cell;
        array<int> corner_x = {0, 3, 3, 0};
        array<int> corner_y = {0, 0, 3, 3};
        for (int height = 0; height < 2; ++height) {
            for (uint corner = 0; corner < corner_x.length(); ++corner) {
                editor::Region region;
                region.minimum = editor::Vector(corner_x[corner], corner_y[corner], height);
                region.maximum = region.minimum + editor::Vector(1, 1, 1);
                mount.sample_regions.insertLast(region);
            }
            editor::Region center;
            center.minimum = editor::Vector(1, 1, height);
            center.maximum = center.minimum + editor::Vector(2, 2, 1);
            mount.sample_regions.insertLast(center);
        }
        result.voxels.insertLast(mount);
        return result;
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = true;
        return result;
    }

    editor::ScenePlan scene(const editor::ItemInput &in input) {
        editor::ScenePlan result;
        if (!input.item.hidden)
            result.models.insertLast(editor::Model());
        return result;
    }
}
