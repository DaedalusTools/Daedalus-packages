namespace observation {
    editor::Region rear_region(const editor::Item &in item, const Span &in span) {
        editor::Vector normal = item.pose.normal;
        editor::Vector side = horizontal_axis(item.pose, 0);
        editor::Vector phase(item.pose.phase_x, item.pose.phase_y, item.pose.phase_z);
        editor::Vector center = item.pose.cell * 4 + phase + editor::Vector(2, 2, 2) - normal * 2;
        editor::Vector first = center - normal + side * (span.first * 2) - editor::Vector(0, 0, 2);
        editor::Vector last = center + side * (span.last * 2) - normal * 8 + editor::Vector(0, 0, 2);
        editor::Region region;
        region.minimum = editor::Vector(first.x < last.x ? first.x : last.x,
                                        first.y < last.y ? first.y : last.y,
                                        first.z < last.z ? first.z : last.z);
        region.maximum = editor::Vector(first.x > last.x ? first.x : last.x,
                                        first.y > last.y ? first.y : last.y,
                                        first.z > last.z ? first.z : last.z);
        return region;
    }

    editor::TerrainCellQueries occupancy_terrain_queries(const editor::OccupancyInput &in input) {
        return terrain_queries(input.item);
    }

    editor::EmbeddedRegionsPlan embedded_regions(const editor::OccupancyInput &in input) {
        editor::EmbeddedRegionsPlan result;
        Span span = effective_span(input.item, input.terrain_facts);
        if (span.first >= span.last) return result;
        editor::Region region = rear_region(input.item, span);
        editor::Vector phase(input.item.pose.phase_x, input.item.pose.phase_y, input.item.pose.phase_z);
        region.minimum = region.minimum - phase;
        region.maximum = region.maximum - phase;
        editor::Vector normal = input.item.pose.normal;
        int axis = normal.x != 0 ? 0 : 1;
        if (math::component(normal, axis) > 0)
            math::set_component(region.maximum, axis, math::component(region.maximum, axis) + 1);
        else
            math::set_component(region.minimum, axis, math::component(region.minimum, axis) - 1);
        result.regions.insertLast(region);
        editor::Region support = region;
        int side_axis = 1 - axis;
        math::set_component(support.minimum, side_axis, math::component(support.minimum, side_axis) - 1);
        math::set_component(support.maximum, side_axis, math::component(support.maximum, side_axis) + 1);
        support.minimum.z -= 1;
        support.maximum.z += 1;
        if (math::component(normal, axis) > 0)
            math::set_component(support.minimum, axis, math::component(support.minimum, axis) - 1);
        else
            math::set_component(support.maximum, axis, math::component(support.maximum, axis) + 1);
        result.terrain_support_regions.insertLast(support);
        return result;
    }

    editor::SurfaceFootprintPlan footprint(const editor::OccupancyInput &in input) {
        Span span = effective_span(input.item, input.terrain_facts);
        editor::Vector normal = input.item.pose.normal;
        editor::Vector side = horizontal_axis(input.item.pose, 0);
        editor::Vector phase(input.item.pose.phase_x, input.item.pose.phase_y, input.item.pose.phase_z);
        editor::Vector origin = input.item.pose.cell * 4 + phase;
        editor::Vector center = origin + editor::Vector(2, 2, 2) - normal * 2;
        editor::Vector first = center + side * (span.first * 2) - editor::Vector(0, 0, 2);
        editor::Vector last = center + side * (span.last * 2) + editor::Vector(0, 0, 2);
        editor::SurfaceFootprintPlan result;
        editor::Vector minimum((first.x < last.x ? first.x : last.x) - 1,
                               (first.y < last.y ? first.y : last.y) - 1,
                               (first.z < last.z ? first.z : last.z) - 1);
        editor::Vector maximum(first.x > last.x ? first.x : last.x,
                               first.y > last.y ? first.y : last.y,
                               first.z > last.z ? first.z : last.z);
        int axis = normal.x != 0 ? 0 : 1;
        int first_axis = (axis + 1) % 3, second_axis = (axis + 2) % 3;
        result.first_minimum = int(math::component(minimum, first_axis));
        result.first_maximum = int(math::component(maximum, first_axis));
        result.second_minimum = int(math::component(minimum, second_axis));
        result.second_maximum = int(math::component(maximum, second_axis));
        return result;
    }

    editor::OccupancyPlan terrain_clearance(const editor::OccupancyInput &in input) {
        editor::OccupancyPlan result = room_occupancy(input);
        result.occupied_regions.resize(0);
        for (int index = int(result.voxels.length()) - 1; index >= 0; --index) {
            if (result.voxels[index].embedded) {
                result.voxels.removeAt(index);
                continue;
            }
            result.voxels[index].anchor = true;
        }
        return result;
    }

    editor::OccupancyPlan room_occupancy(const editor::OccupancyInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        result.terrain_clearance_depth = 1;
        result.replace_voxels = true;
        result.requires_valid_terrain = true;
        result.occupied_regions_require_empty_terrain = false;
        Span span = effective_span(input.item, input.terrain_facts);
        result.terrain_is_valid = span.supported;
        result.opens_mounting_surface = span.supported;
        editor::Vector normal = input.item.pose.normal;
        result.peer_occupancy_padding = normal.x != 0 ? editor::Vector(0, 1, 1) : editor::Vector(1, 0, 1);
        if (span.supported) {
            result.occupied_regions.insertLast(rear_region(input.item, span));
        }
        editor::Vector tangent = normal.x != 0 ? editor::Vector(0, 1, 0) : editor::Vector(1, 0, 0);
        editor::Vector shift = normal.x + normal.y < 0 ? normal * -3 : editor::Vector();
        for (int index = span.first; index < span.last; ++index) {
            Section piece = section(input.item, index);
            int found = -1;
            for (uint voxel = 0; voxel < result.voxels.length(); ++voxel)
                if (result.voxels[voxel].position == piece.cell) found = int(voxel);
            if (found < 0) {
                editor::OccupiedVoxel voxel;
                voxel.position = piece.cell;
                voxel.collide_type = voxel.collide_against = 0xffffffff;
                voxel.anchor = piece.cell == input.item.pose.cell;
                result.voxels.insertLast(voxel);
                found = int(result.voxels.length()) - 1;
            }
            for (int column = piece.first_column; column < piece.first_column + 2; ++column)
                for (int height = 0; height < 4; ++height) {
                    editor::VoxelSurface surface;
                    surface.position = shift + tangent * column + editor::Vector(0, 0, height);
                    surface.normal = normal;
                    surface.has_normal = true;
                    result.voxels[found].surfaces.insertLast(surface);
                }
        }
        return result;
    }
}
