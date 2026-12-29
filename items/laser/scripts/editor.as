namespace laser {
    int lower_bound(int first, int second) { return first < second ? first : second; }
    int upper_bound(int first, int second) { return first > second ? first : second; }

    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "EmitterOrientation")
            result.feedback = "focus";
        else if (input.property != "StartEnabled")
            result.control = "none";
        return result;
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        return editor::EditPlan();
    }

    editor::EditPlan connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan result;
        if (input.restoring)
            return result;
        // The first link disables the emitter; removing the last link enables it.
        if (input.added && input.standard_inputs == 1)
            result.property(input.item.identity, "StartEnabled", "0");
        else if (!input.added && input.standard_inputs == 0)
            result.property(input.item.identity, "StartEnabled", "1");
        return result;
    }

    editor::TraceRequest placement_trace(const editor::TraceInput &in input) {
        editor::TraceRequest result;
        result.pose = input.item.pose;
        return result;
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = true;
        result.permits_tangential_overhang = true;
        return result;
    }

    editor::EmbeddedRegionsPlan embedded_regions(const editor::OccupancyInput &in input) {
        editor::EmbeddedRegionsPlan result;
        if (input.item.hidden)
            return result;
        editor::Vector normal = input.item.pose.normal;
        editor::Vector shift = input.item.child.findFirst("_offset") >= 0
            ? input.item.pose.forward * -1 : editor::Vector();
        editor::Vector origin = input.item.pose.cell * 4 + shift;
        editor::Region support;
        support.minimum = origin;
        support.maximum = origin + editor::Vector(4, 4, 4);
        if (normal.x > 0) { support.minimum.x -= 2; support.maximum.x -= 4; }
        else if (normal.x < 0) { support.minimum.x += 4; support.maximum.x += 2; }
        else if (normal.y > 0) { support.minimum.y -= 2; support.maximum.y -= 4; }
        else if (normal.y < 0) { support.minimum.y += 4; support.maximum.y += 2; }
        else if (normal.z > 0) { support.minimum.z -= 2; support.maximum.z -= 4; }
        else { support.minimum.z += 4; support.maximum.z += 2; }
        result.terrain_support_regions.insertLast(support);
        editor::Region recess = support;
        if (normal.x == 0) { recess.minimum.x += 1; recess.maximum.x -= 1; }
        if (normal.y == 0) { recess.minimum.y += 1; recess.maximum.y -= 1; }
        if (normal.z == 0) { recess.minimum.z += 1; recess.maximum.z -= 1; }
        result.regions.insertLast(recess);
        return result;
    }

    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        result.replace_voxels = true;
        result.permits_tangential_overhang = true;
        result.terrain_clearance_depth = input.item.child.findFirst("relay_") == 0 ? 2 : 1;
        if (!result.visible)
            return result;

        editor::Vector normal = input.item.pose.normal;
        editor::Vector shift = input.item.child.findFirst("_offset") >= 0
            ? input.item.pose.forward * -1 : editor::Vector();
        for (int delta = -1; delta <= 1; ++delta) {
            editor::Vector block;
            if (shift.x != 0) block.x = delta;
            else if (shift.y != 0) block.y = delta;
            else if (shift.z != 0) block.z = delta;
            else if (delta != 0) continue;
            editor::Vector minimum, maximum(4, 4, 4);
            if (shift.x != 0) {
                minimum.x = upper_bound(0, int(shift.x) - delta * 4);
                maximum.x = lower_bound(4, int(shift.x) + 4 - delta * 4);
            } else if (shift.y != 0) {
                minimum.y = upper_bound(0, int(shift.y) - delta * 4);
                maximum.y = lower_bound(4, int(shift.y) + 4 - delta * 4);
            } else if (shift.z != 0) {
                minimum.z = upper_bound(0, int(shift.z) - delta * 4);
                maximum.z = lower_bound(4, int(shift.z) + 4 - delta * 4);
            }
            if (minimum.x >= maximum.x || minimum.y >= maximum.y || minimum.z >= maximum.z)
                continue;
            editor::OccupiedVoxel mounted;
            mounted.position = input.item.pose.cell + block;
            mounted.collide_type = 0xfffffffb;
            mounted.collide_against = 0xffffffff;
            mounted.anchor = true;
            editor::OccupiedVoxel recess;
            recess.position = mounted.position;
            recess.collide_type = recess.collide_against = 0xffffffff;
            recess.anchor = true;
            for (int x = int(minimum.x); x < int(maximum.x); ++x)
                for (int y = int(minimum.y); y < int(maximum.y); ++y)
                    for (int z = int(minimum.z); z < int(maximum.z); ++z) {
                        if ((normal.x != 0 && x != (normal.x > 0 ? 0 : 3)) ||
                            (normal.y != 0 && y != (normal.y > 0 ? 0 : 3)) ||
                            (normal.z != 0 && z != (normal.z > 0 ? 0 : 3)))
                            continue;
                        editor::VoxelSurface surface;
                        surface.position = editor::Vector(x, y, z);
                        surface.normal = normal;
                        surface.has_normal = true;
                        int local_x = x + int(block.x) * 4 - int(shift.x);
                        int local_y = y + int(block.y) * 4 - int(shift.y);
                        int local_z = z + int(block.z) * 4 - int(shift.z);
                        if ((normal.x != 0 || (local_x >= 1 && local_x <= 2)) &&
                            (normal.y != 0 || (local_y >= 1 && local_y <= 2)) &&
                            (normal.z != 0 || (local_z >= 1 && local_z <= 2)))
                            recess.surfaces.insertLast(surface);
                        else
                            mounted.surfaces.insertLast(surface);
                    }
            if (mounted.surfaces.length() != 0)
                result.voxels.insertLast(mounted);
            if (recess.surfaces.length() != 0)
                result.voxels.insertLast(recess);
        }
        return result;
    }

    // The declared mounting samples describe the 64-unit recess, not placement occupancy.
    editor::OccupancyPlan subdivision_footprint(const editor::ItemInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        return result;
    }

    editor::HandlePlan handles(const editor::HandleInput &in input) {
        editor::HandlePlan result;
        result.handle = input.default_handle;
        result.state = input.requested_state;
        // Five-position turns select a different emitter child.
        if (input.requested_state % 9 == 0)
            result.child = "emitter_offset";
        else if (input.requested_state == 11 && input.item.child == "emitter_offset")
            result.child = "emitter_center";
        return result;
    }

    editor::SceneQueries scene_queries(const editor::ScenePassInput &in input) {
        editor::SceneQueries result;
        if (!input.item.hidden && (input.modes & 8) != 0) {
            editor::SceneRay ray;
            ray.pose = input.item.pose;
            result.terrain_rays.insertLast(ray);
        }
        return result;
    }
}
