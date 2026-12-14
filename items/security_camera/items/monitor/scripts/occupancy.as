namespace security_camera_monitor {
    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.occupancy_fit = true;
        return result;
    }

    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        return result;
    }
}
