namespace cube {
    // Only categories change
    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan plan;
        plan.visible = !input.item.hidden;
        plan.replace_categories = true;
        plan.collide_type = plan.collide_against = input.item.property("DropperEnabled", "1") != "0" ? 0 : 2;
        return plan;
    }
}

namespace dropper {
    // Clean cube/vbsp_config.cfg: mounting displacement makes the three
    // complete solid blocks local -2..-4. AIR cavities are not valid backing.
    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan plan;
        plan.visible = !input.item.hidden && input.item.enabled();
        if (!plan.visible || input.item.property("DropperEnabled", "1") == "0")
            return plan;
        plan.search_radius = 6;
        editor::Vector phase(input.item.pose.phase_x, input.item.pose.phase_y, input.item.pose.phase_z);
        for (int step = 2; step <= 4; ++step) {
            editor::Vector cell = input.item.pose.cell - input.item.pose.normal * step;
            editor::Region region;
            region.minimum = cell * 4 + phase;
            region.maximum = region.minimum + editor::Vector(4, 4, 4);
            plan.reservations.insertLast(region);
            plan.reservation_voxels.insertLast(cell);
        }
        return plan;
    }

    editor::BooleanResult reservation_available(const editor::ReservationInput &in input) {
        editor::BooleanResult result;
        result.value = input.regions.length() == 3;
        for (uint index = 0; index < input.regions.length(); ++index)
            result.value = result.value && input.regions[index].solid && !input.regions[index].occupied;
        return result;
    }
}

namespace cube_package {
    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan plan;
        plan.fine_grid = plan.occupancy_fit = true;
        return plan;
    }
}
