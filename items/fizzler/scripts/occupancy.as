namespace fizzler {
    array<int> emitter_lanes(const editor::Item &in item) {
        editor::Vector tangent = item.pose.forward;
        if (tangent.x + tangent.y + tangent.z < 0) tangent = tangent * -1;
        double center = (item.pose.offset + editor::Vector(0.5, 0.5, 0.5)).dot(tangent);
        array<int> lanes;
        // Include quarter lanes within 0.15 units of the emitter.
        for (int lane = 0; lane < 4; ++lane)
            if (abs(center - (lane * 0.25 + 0.125)) <= 0.15)
                lanes.insertLast(lane);
        return lanes;
    }

    uint field_columns(const editor::Item &in item, int grid_units) {
        if (grid_units == 128 && item.pose.phase_x == 0 &&
            item.pose.phase_y == 0 && item.pose.phase_z == 0)
            return 0xffff;
        array<int> lanes = emitter_lanes(item);
        if (lanes.length() == 0) return 0xffff;
        int normal_axis = axis_index(item.pose.normal), tangent_axis = axis_index(item.pose.forward);
        int first_axis = normal_axis == 0 ? 1 : 0, second_axis = normal_axis == 2 ? 1 : 2;
        uint columns = 0;
        for (uint index = 0; index < lanes.length(); ++index)
            for (int other = 0; other < 4; ++other) {
                int first = tangent_axis == first_axis ? lanes[index] : other;
                int second = tangent_axis == second_axis ? lanes[index] : other;
                columns |= uint(1) << (first * 4 + second);
            }
        return columns;
    }

    int extent_distance(const editor::Item &in parent, const editor::Item &in extent) {
        return int(abs((extent.pose.cell - parent.pose.cell).dot(extent_axis(parent.pose))));
    }

    editor::SurfaceWalkQueries occupancy_walk_queries(const editor::OccupancyInput &in input) {
        editor::SurfaceWalkQueries result;
        editor::Item first = extent_in_slot(input.related, 0), second = extent_in_slot(input.related, 1);
        int first_distance = 0, total = 0;
        if (first.identity != 0 && second.identity != 0) {
            first_distance = extent_distance(input.item, first);
            total = first_distance + extent_distance(input.item, second);
        }
        editor::SurfaceWalk back;
        back.start = input.item.pose.cell;
        back.direction = extent_axis(input.item.pose) * -1;
        back.lateral = input.item.pose.normal;
        back.steps = first_distance;
        back.stop_on_failure = false;
        result.walks.insertLast(back);
        editor::SurfaceWalk forward = back;
        forward.direction = forward.direction * -1;
        forward.start_from = 0;
        forward.steps = total;
        result.walks.insertLast(forward);
        return result;
    }

    array<editor::Vector> row_cells(const editor::OccupancyInput &in input) {
        array<editor::Vector> rows;
        if (input.walks.length() < 2) return rows;
        editor::Vector first = input.item.pose.cell;
        if (input.walks[0].positions.length() != 0)
            first = input.walks[0].positions[input.walks[0].positions.length() - 1];
        rows.insertLast(first);
        for (uint index = 0; index < input.walks[1].positions.length(); ++index)
            rows.insertLast(input.walks[1].positions[index]);
        return rows;
    }

    editor::ColumnRayQueries occupancy_column_queries(const editor::OccupancyInput &in input) {
        editor::ColumnRayQueries result;
        array<editor::Vector> rows = row_cells(input);
        for (uint index = 0; index < rows.length(); ++index) {
            editor::ColumnRay ray;
            ray.start = rows[index];
            ray.direction = input.item.pose.normal * -1;
            ray.columns = field_columns(input.item, input.grid_units);
            result.rays.insertLast(ray);
            ray.direction = input.item.pose.normal;
            result.rays.insertLast(ray);
        }
        return result;
    }

    editor::FieldSpans export_field_spans(const editor::OccupancyInput &in input) {
        editor::FieldSpans result;
        editor::Vector normal = input.item.pose.normal;
        editor::Vector up = normal.cross(input.item.pose.forward);
        if (up.z < 0) up = up * -1;
        editor::Vector offset = editor::Vector(0.5, 0.5, 0.5) + input.item.pose.offset;
        array<editor::Vector> rows = row_cells(input);
        for (uint row = 0; row < rows.length(); ++row) {
            editor::Vector first = rows[row] == input.item.pose.cell ? rows[row] : input.column_hits[row * 2].end;
            editor::Vector last = input.column_hits[row * 2 + 1].end;
            double near_clear = rows[row] == input.item.pose.cell ? 0 : input.column_hits[row * 2].clear;
            double far_clear = input.column_hits[row * 2 + 1].clear;
            editor::FieldSpan span;
            span.minimum = (first + offset - normal * (0.5 + near_clear)) * 128;
            span.maximum = (last + offset + normal * (0.5 + far_clear)) * 128;
            if (normal.x + normal.y + normal.z < 0) {
                editor::Vector swap = span.minimum; span.minimum = span.maximum; span.maximum = swap;
            }
            span.up = up;
            result.spans.insertLast(span);
        }
        return result;
    }

    void occupancy_patches(editor::OccupiedVoxel &inout voxel, const editor::Item &in item,
                           const editor::Vector &in direction, int selector) {
        editor::Vector positive = item.pose.forward;
        if (positive.x + positive.y + positive.z < 0) positive = positive * -1;
        array<int> lanes = emitter_lanes(item);
        for (uint index = 0; index < lanes.length(); ++index) {
            editor::OccupancyPatch patch;
            patch.coordinate = positive * lanes[index];
            patch.tangent = item.pose.forward;
            patch.direction = direction;
            patch.selector = selector;
            voxel.patches.insertLast(patch);
        }
    }

    editor::OccupancyPlan occupancy(const editor::OccupancyInput &in input) {
        editor::OccupancyPlan result;
        result.replace_voxels = true;
        array<editor::Vector> rows = row_cells(input);
        for (uint row = 0; row < rows.length(); ++row) {
            editor::Vector first = rows[row] == input.item.pose.cell ? rows[row] : input.column_hits[row * 2].end;
            editor::Vector last = input.column_hits[row * 2 + 1].end;
            int length = int((last - first).dot(input.item.pose.normal));
            for (int step = 0; step <= length; ++step) {
                editor::Vector cell = first + input.item.pose.normal * step;
                bool endpoint = step == 0 || step == length;
                editor::Vector direction = input.item.pose.normal * (step == 0 ? 1 : -1);
                if (endpoint) {
                    editor::OccupiedVoxel boundary;
                    boundary.position = cell;
                    boundary.anchor = cell == input.item.pose.cell;
                    boundary.full = true;
                    boundary.collide_type = 0xffffffff;
                    boundary.collide_against = 1;
                    occupancy_patches(boundary, input.item, direction, 1);
                    result.voxels.insertLast(boundary);
                }
                editor::OccupiedVoxel field;
                field.position = cell;
                field.collide_type = 0x21;
                field.collide_against = 8;
                occupancy_patches(field, input.item, direction * -1, endpoint ? 3 : 4);
                result.voxels.insertLast(field);
            }
        }
        return result;
    }

    editor::OccupancyPlan extent_occupancy(const editor::ItemInput &in input) {
        return editor::OccupancyPlan();
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = true;
        result.opposite_facings_equivalent = true;
        result.owned_footprint = input.item.child == "extent";
        return result;
    }

    editor::GridPlan extent_grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = result.owned_footprint = true;
        return result;
    }

    editor::Vector replace_component(editor::Vector vector, int axis, double value) {
        if (axis == 0) vector.x = value;
        else if (axis == 1) vector.y = value;
        else vector.z = value;
        return vector;
    }

    editor::OccupancyPlan placement_occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan result;
        array<int> lanes = emitter_lanes(input.item);
        if (lanes.length() == 0) return result;
        editor::OccupiedVoxel emitter;
        emitter.position = input.item.pose.cell;
        emitter.anchor = true;
        emitter.collide_type = emitter.collide_against = 0xffffffff;
        int axis = axis_index(input.item.pose.forward);
        for (uint index = 0; index < lanes.length(); ++index) {
            editor::Region region;
            region.minimum = replace_component(editor::Vector(), axis, lanes[index]);
            region.maximum = replace_component(editor::Vector(4, 4, 4), axis, lanes[index] + 1);
            emitter.sample_regions.insertLast(region);
        }
        result.voxels.insertLast(emitter);
        return result;
    }

    void add_support(editor::SupportFaces &inout result, const editor::Item &in item,
                     const editor::Vector &in cell, int sign, int face) {
        int axis = axis_index(item.pose.normal), tangent = axis_index(item.pose.forward);
        editor::Vector origin = cell * 4 + editor::Vector(item.pose.phase_x, item.pose.phase_y, item.pose.phase_z);
        editor::Vector low = origin, high = origin + editor::Vector(3, 3, 3);
        array<int> lanes = emitter_lanes(item);
        if (lanes.length() != 0) {
            low = replace_component(low, tangent, math::component(origin, tangent) + lanes[0]);
            high = replace_component(high, tangent, math::component(origin, tangent) + lanes[lanes.length() - 1]);
        }
        int layer = sign > 0 ? face : face - 1;
        editor::SupportFace support;
        support.axis = axis; support.sign = sign; support.face = face;
        support.minimum = replace_component(low, axis, layer);
        support.maximum = replace_component(high, axis, layer);
        result.faces.insertLast(support);
    }

    editor::SupportFaces support_faces(const editor::OccupancyInput &in input) {
        editor::SupportFaces result;
        if (input.grid_units == 128 && input.item.pose.phase_x == 0 &&
            input.item.pose.phase_y == 0 && input.item.pose.phase_z == 0)
            return result;
        editor::Vector normal = input.item.pose.normal;
        int axis = axis_index(normal);
        bool positive = normal.x + normal.y + normal.z > 0;
        editor::Vector phase(input.item.pose.phase_x, input.item.pose.phase_y, input.item.pose.phase_z);
        array<editor::Vector> rows = row_cells(input);
        for (uint row = 0; row < rows.length(); ++row) {
            editor::Vector first = rows[row] == input.item.pose.cell ? rows[row] : input.column_hits[row * 2].end;
            editor::Vector last = input.column_hits[row * 2 + 1].end;
            if (first != input.item.pose.cell) {
                int origin = int(math::component(first * 4 + phase, axis));
                int clear = int(input.column_hits[row * 2].clear * 4);
                add_support(result, input.item, first, positive ? 1 : -1,
                            positive ? origin - clear : origin + 4 + clear);
            }
            int wall = int(math::component((last + normal) * 4 + phase, axis));
            int clear = int(input.column_hits[row * 2 + 1].clear * 4);
            add_support(result, input.item, last, positive ? -1 : 1,
                        positive ? wall + clear : wall + 4 - clear);
        }
        return result;
    }

    editor::SurfaceWalkQueries validation_walk_queries(const editor::RelatedInput &in input) {
        editor::OccupancyInput request;
        request.item = input.item;
        request.related = input.related;
        return occupancy_walk_queries(request);
    }

    editor::ColumnRayQueries validation_column_queries(const editor::ValidationInput &in input) {
        editor::OccupancyInput request;
        request.item = input.item;
        request.related = input.related;
        request.grid_units = input.grid_units;
        request.walks = input.walks;
        return occupancy_column_queries(request);
    }

    editor::TerrainQueries terrain_queries(const editor::RelatedInput &in input) {
        editor::TerrainQueries result;
        for (int slot = 0; slot < 2; ++slot) {
            editor::Item extent = extent_in_slot(input.related, slot);
            if (extent.identity != 0) result.occupied_cells.insertLast(extent.pose.cell);
        }
        return result;
    }

    editor::ValidationPlan validation(const editor::ValidationInput &in input) {
        editor::ValidationPlan result;
        result.errors = input.errors;
        editor::Item first = extent_in_slot(input.related, 0), second = extent_in_slot(input.related, 1);
        // Only horizontal tangents contribute to the field lanes.
        // Combine both extent terrain probes into error bit 2.
        if (first.identity != 0 && second.identity != 0 && input.item.pose.forward.z == 0)
            for (uint index = 0; index < input.terrain_occupied.length(); ++index)
                if (input.terrain_occupied[index]) result.errors |= 4;
        for (uint index = 1; index < input.column_hits.length(); index += 2)
            if (input.column_hits[index].partial) result.errors |= 1;
        return result;
    }
}
