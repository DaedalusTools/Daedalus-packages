namespace barrier {
    enum GridFrameConstants {
        FRAME_NORTH = 1,
        FRAME_SOUTH = 2,
        FRAME_EAST = 4,
        FRAME_WEST = 8,
        FRAME_CORNER_SIZE = 4,
        FRAME_QUARTERS_PER_AXIS = 4,
        FRAME_NEIGHBOR_CELL_RADIUS = 1,
        FRAME_WORLD_UNITS_PER_CELL = 128,
        FRAME_WORLD_UNITS_PER_QUARTER = 32,
        NO_FRAME_OWNER = 2147483647
    }

    class GridFramePeer {
        uint identity = 0;
        int type = 0;
        editor::Vector normal, anchor;
        Bounds shape;
    }

    class GridFrameSquare {
        int u = 0, v = 0;
        int border = 0;
        int64 key = 0;
    }

    int grid_frame_axis(const editor::Vector &in normal) {
        return normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
    }

    int grid_frame_direction_index(const editor::Vector &in direction) {
        if (direction.x != 0) return direction.x > 0 ? 0 : 3;
        if (direction.y != 0) return direction.y > 0 ? 1 : 4;
        return direction.z > 0 ? 2 : 5;
    }

    int64 grid_frame_key(int u_offset, int v_offset, int v_stride) {
        return int64(u_offset) * v_stride + v_offset;
    }

    int grid_frame_find_key(const array<int64> &in keys, int64 key) {
        int low = 0, high = int(keys.length());
        while (low < high) {
            int middle = low + (high - low) / 2;
            if (keys[middle] < key) low = middle + 1;
            else high = middle;
        }
        return low < int(keys.length()) && keys[low] == key ? low : -1;
    }

    int grid_frame_find_square(const array<GridFrameSquare> &in squares, int64 key) {
        int low = 0, high = int(squares.length());
        while (low < high) {
            int middle = low + (high - low) / 2;
            if (squares[middle].key < key) low = middle + 1;
            else high = middle;
        }
        return low < int(squares.length()) && squares[low].key == key ? low : -1;
    }

    int grid_frame_clearance_index(const Bounds &in shape, const editor::Vector &in cell,
                                   const editor::Vector &in normal) {
        int height = int(shape.maximum.z - shape.minimum.z) + 3;
        int depth = int(shape.maximum.y - shape.minimum.y) + 3;
        int index = (((int(cell.x - shape.minimum.x) + 1) * depth + int(cell.y - shape.minimum.y) + 1) * height +
                     int(cell.z - shape.minimum.z) + 1) * 6 + grid_frame_direction_index(normal);
        return index;
    }

    uint grid_frame_terrain_mask(const editor::ExportInput &in input, const Bounds &in shape,
                                 const editor::Vector &in cell) {
        int height = int(shape.maximum.z - shape.minimum.z) + 3;
        int depth = int(shape.maximum.y - shape.minimum.y) + 3;
        int index = ((int(cell.x - shape.minimum.x) + 1) * depth +
                     int(cell.y - shape.minimum.y) + 1) * height + int(cell.z - shape.minimum.z) + 1;
        return input.terrain_facts[index].solid_quarters;
    }

    array<uint> grid_frame_clearance(const editor::ExportInput &in input, const Bounds &in shape) {
        array<uint> result;
        int count = (int(shape.maximum.x - shape.minimum.x) + 3) *
                    (int(shape.maximum.y - shape.minimum.y) + 3) *
                    (int(shape.maximum.z - shape.minimum.z) + 3);
        result.resize(count * 6);
        array<editor::Vector> normals = {editor::Vector(1, 0, 0), editor::Vector(0, 1, 0),
                                        editor::Vector(0, 0, 1), editor::Vector(-1, 0, 0),
                                        editor::Vector(0, -1, 0), editor::Vector(0, 0, -1)};
        array<int> item_phase = {input.item.pose.phase_x, input.item.pose.phase_y, input.item.pose.phase_z};
        for (uint index = 0; index < input.authored_markers.length(); ++index) {
            editor::AuthoredSpatialMarker marker = input.authored_markers[index];
            array<int> marker_phase = {marker.phase_x, marker.phase_y, marker.phase_z};
            for (int direction = 0; direction < 6; ++direction) {
                editor::Vector normal = normals[direction];
                if (marker.kind == "bee2_template_barriersetter" && marker.normal != normal) continue;
                int axis = direction % 3;
                int sign = direction < 3 ? 1 : -1;
                int plane = int(coordinate(marker.position, axis)) + marker_phase[axis] * FRAME_WORLD_UNITS_PER_QUARTER -
                            item_phase[axis] * FRAME_WORLD_UNITS_PER_QUARTER -
                            (sign < 0 ? FRAME_WORLD_UNITS_PER_CELL : 0);
                if (marker.kind == "bee2_template_barrier_voxel_clear")
                    plane -= FRAME_WORLD_UNITS_PER_QUARTER / 2 * sign;
                if (plane % FRAME_WORLD_UNITS_PER_CELL != 0) continue;
                editor::Vector reference = shape.minimum;
                if (axis == 0) reference.x = plane / FRAME_WORLD_UNITS_PER_CELL;
                else if (axis == 1) reference.y = plane / FRAME_WORLD_UNITS_PER_CELL;
                else reference.z = plane / FRAME_WORLD_UNITS_PER_CELL;
                MarkerQuarter quarter = project_marker_quarter(input, marker, reference, normal);
                if (quarter.bit == 0 || quarter.cell.x < shape.minimum.x - 1 ||
                    quarter.cell.x > shape.maximum.x + 1 || quarter.cell.y < shape.minimum.y - 1 ||
                    quarter.cell.y > shape.maximum.y + 1 || quarter.cell.z < shape.minimum.z - 1 ||
                    quarter.cell.z > shape.maximum.z + 1) continue;
                result[grid_frame_clearance_index(shape, quarter.cell, normal)] |= quarter.bit;
            }
        }
        return result;
    }

    array<GridFramePeer> grid_frame_peers(const editor::ExportInput &in input, const Bounds &in shape) {
        array<GridFramePeer> result;
        editor::Vector normal = input.item.pose.forward;
        int axis = grid_frame_axis(normal);
        int first = axis == 0 ? 1 : 0;
        int second = axis == 2 ? 1 : 2;
        int type = barrier_type_index(input.item.property("BarrierType", "glass"));
        for (uint index = 0; index < input.spatial_items.length(); ++index) {
            editor::SpatialItem spatial = input.spatial_items[index];
            editor::Pose pose = spatial.item.pose;
            if (pose.phase_x != input.item.pose.phase_x || pose.phase_y != input.item.pose.phase_y ||
                pose.phase_z != input.item.pose.phase_z || pose.forward != normal ||
                coordinate(pose.cell, axis) != coordinate(input.item.pose.cell, axis) ||
                barrier_type_index(spatial.item.property("BarrierType", "glass")) != type ||
                (parseInt(spatial.item.saved("errors", "0")) & 15) != 0) continue;
            GridFramePeer peer;
            peer.identity = spatial.item.identity;
            peer.type = type;
            peer.normal = normal;
            peer.anchor = pose.cell;
            peer.shape = bounds(spatial.item, spatial.related, input.chamber_origin, input.chamber_size);
            if (!peer.shape.usable ||
                coordinate(peer.shape.maximum, first) <
                    coordinate(shape.minimum, first) - FRAME_NEIGHBOR_CELL_RADIUS ||
                coordinate(peer.shape.minimum, first) >
                    coordinate(shape.maximum, first) + FRAME_NEIGHBOR_CELL_RADIUS ||
                coordinate(peer.shape.maximum, second) <
                    coordinate(shape.minimum, second) - FRAME_NEIGHBOR_CELL_RADIUS ||
                coordinate(peer.shape.minimum, second) >
                    coordinate(shape.maximum, second) + FRAME_NEIGHBOR_CELL_RADIUS) continue;
            result.insertLast(peer);
        }
        return result;
    }

    void grid_frame_range(const Bounds &in shape, const editor::Vector &in normal,
                          int phase_u, int phase_v, int &out u_min, int &out u_max,
                          int &out v_min, int &out v_max) {
        int axis = grid_frame_axis(normal);
        int first = axis == 0 ? 1 : 0;
        int second = axis == 2 ? 1 : 2;
        int sign = int(coordinate(normal, axis));
        int first_minimum = int(floor(coordinate(shape.exact_minimum, first) *
                                      FRAME_QUARTERS_PER_AXIS + 0.000001)) + phase_u;
        int first_maximum = int(floor(coordinate(shape.exact_maximum, first) *
                                      FRAME_QUARTERS_PER_AXIS - 0.000001)) + phase_u;
        int second_minimum = int(floor(coordinate(shape.exact_minimum, second) *
                                       FRAME_QUARTERS_PER_AXIS + 0.000001)) + phase_v;
        int second_maximum = int(floor(coordinate(shape.exact_maximum, second) *
                                       FRAME_QUARTERS_PER_AXIS - 0.000001)) + phase_v;
        if (sign > 0) {
            u_min = first_minimum;
            u_max = first_maximum;
        } else {
            u_min = -first_maximum - 1;
            u_max = -first_minimum - 1;
        }
        v_min = second_minimum;
        v_max = second_maximum;
    }

    Bounds grid_frame_active_shape(const Bounds &in shape, const array<GridFramePeer> &in peers,
                                   const editor::Vector &in normal) {
        Bounds result = shape;
        int axis = grid_frame_axis(normal);
        int first = axis == 0 ? 1 : 0;
        int second = axis == 2 ? 1 : 2;
        for (uint index = 0; index < peers.length(); ++index) {
            Bounds peer_shape = peers[index].shape;
            if (coordinate(peer_shape.minimum, first) < coordinate(result.minimum, first))
                set_coordinate(result.minimum, first, coordinate(peer_shape.minimum, first));
            if (coordinate(peer_shape.exact_minimum, first) < coordinate(result.exact_minimum, first))
                set_coordinate(result.exact_minimum, first, coordinate(peer_shape.exact_minimum, first));
            if (coordinate(peer_shape.maximum, first) > coordinate(result.maximum, first))
                set_coordinate(result.maximum, first, coordinate(peer_shape.maximum, first));
            if (coordinate(peer_shape.exact_maximum, first) > coordinate(result.exact_maximum, first))
                set_coordinate(result.exact_maximum, first, coordinate(peer_shape.exact_maximum, first));
            if (coordinate(peer_shape.minimum, second) < coordinate(result.minimum, second))
                set_coordinate(result.minimum, second, coordinate(peer_shape.minimum, second));
            if (coordinate(peer_shape.exact_minimum, second) <
                coordinate(result.exact_minimum, second))
                set_coordinate(result.exact_minimum, second, coordinate(peer_shape.exact_minimum, second));
            if (coordinate(peer_shape.maximum, second) > coordinate(result.maximum, second))
                set_coordinate(result.maximum, second, coordinate(peer_shape.maximum, second));
            if (coordinate(peer_shape.exact_maximum, second) >
                coordinate(result.exact_maximum, second))
                set_coordinate(result.exact_maximum, second, coordinate(peer_shape.exact_maximum, second));
        }
        return result;
    }

    editor::Vector grid_frame_cell(const editor::ExportInput &in input, const editor::Vector &in normal,
                                   int u, int v, int phase_u, int phase_v,
                                   int &out quarter_u, int &out quarter_v) {
        int axis = grid_frame_axis(normal);
        int first = axis == 0 ? 1 : 0;
        int second = axis == 2 ? 1 : 2;
        int sign = int(coordinate(normal, axis));
        int world_quarter_u = sign > 0 ? u : -u - 1;
        int first_position = world_quarter_u - phase_u;
        int cell_u = floor_div(first_position, FRAME_QUARTERS_PER_AXIS);
        quarter_u = first_position - cell_u * FRAME_QUARTERS_PER_AXIS;
        int second_position = v - phase_v;
        int cell_v = floor_div(second_position, FRAME_QUARTERS_PER_AXIS);
        quarter_v = second_position - cell_v * FRAME_QUARTERS_PER_AXIS;
        editor::Vector cell = input.item.pose.cell;
        if (first == 0) cell.x = cell_u;
        else if (first == 1) cell.y = cell_u;
        else cell.z = cell_u;
        if (second == 0) cell.x = cell_v;
        else if (second == 1) cell.y = cell_v;
        else cell.z = cell_v;
        return cell;
    }

    bool grid_frame_peer_matches(const GridFramePeer &in peer, const editor::Vector &in normal,
                                 const editor::Vector &in anchor, int type) {
        int axis = grid_frame_axis(normal);
        return peer.type == type && peer.normal == normal && coordinate(peer.anchor, axis) == coordinate(anchor, axis);
    }

    uint grid_frame_owner(const editor::ExportInput &in input, const Bounds &in shape,
                          const array<GridFramePeer> &in peers, const array<uint> &in clearance,
                          const editor::Vector &in cell, const editor::Vector &in normal,
                          int type, int quarter_u, int quarter_v) {
        uint removed = clearance[grid_frame_clearance_index(shape, cell, normal)];
        uint quarter_bit = uint(1) << (quarter_u * FRAME_QUARTERS_PER_AXIS + quarter_v);
        if (((removed | grid_frame_terrain_mask(input, shape, cell)) & quarter_bit) != 0) return NO_FRAME_OWNER;
        uint owner = NO_FRAME_OWNER;
        for (uint index = 0; index < peers.length(); ++index) {
            GridFramePeer peer = peers[index];
            if (grid_frame_peer_matches(peer, normal, input.item.pose.cell, type) &&
                contains(peer.shape, cell) && peer.identity < owner)
                owner = peer.identity;
        }
        return owner;
    }

    // Border and segment placement follows BEE2 precomp/barriers.py.
    int grid_frame_border_mask(const array<int64> &in keys, int u_offset, int v_offset,
                               int u_count, int v_count, int v_stride) {
        int64 key = grid_frame_key(u_offset, v_offset, v_stride);
        if (grid_frame_find_key(keys, key) < 0) return 0;
        int border = 0;
        if (v_offset + 1 >= v_count || grid_frame_find_key(keys, key + 1) < 0) border |= FRAME_NORTH;
        if (v_offset == 0 || grid_frame_find_key(keys, key - 1) < 0) border |= FRAME_SOUTH;
        if (u_offset == 0 || grid_frame_find_key(keys, key - v_stride) < 0) border |= FRAME_EAST;
        if (u_offset + 1 >= u_count || grid_frame_find_key(keys, key + v_stride) < 0) border |= FRAME_WEST;
        return border;
    }

    void grid_frame_active_tiles(const editor::ExportInput &in input, const Bounds &in shape,
                                 const array<GridFramePeer> &in peers, const array<uint> &in clearance,
                                 const editor::Vector &in normal, int type,
                                 int query_u_min, int query_v_min, int u_count, int v_count,
                                 int phase_u, int phase_v, int v_stride,
                                 array<int64> &out keys, array<uint> &out owners) {
        for (int u_offset = 0; u_offset < u_count; ++u_offset)
            for (int v_offset = 0; v_offset < v_count; ++v_offset) {
                int u = query_u_min + u_offset, v = query_v_min + v_offset, quarter_u, quarter_v;
                editor::Vector cell = grid_frame_cell(input, normal, u, v, phase_u, phase_v,
                                                      quarter_u, quarter_v);
                uint owner = grid_frame_owner(input, shape, peers, clearance, cell, normal, type,
                                              quarter_u, quarter_v);
                if (owner == NO_FRAME_OWNER) continue;
                keys.insertLast(grid_frame_key(u_offset, v_offset, v_stride));
                owners.insertLast(owner);
            }
    }

    uint grid_frame_active_owner(const array<int64> &in keys, const array<uint> &in owners, int64 key) {
        int index = grid_frame_find_key(keys, key);
        return index < 0 ? NO_FRAME_OWNER : owners[index];
    }

    editor::Vector grid_frame_u_axis(const editor::Vector &in normal) {
        return normal.x != 0 ? editor::Vector(0, normal.x, 0)
             : normal.y != 0 ? editor::Vector(normal.y, 0, 0)
                             : editor::Vector(normal.z, 0, 0);
    }

    editor::Vector grid_frame_v_axis(const editor::Vector &in normal) {
        return normal.z != 0 ? editor::Vector(0, 1, 0) : editor::Vector(0, 0, 1);
    }

    editor::Vector grid_frame_plane_origin(const editor::ExportInput &in input,
                                           const editor::Vector &in normal) {
        int axis = grid_frame_axis(normal);
        int sign = int(coordinate(normal, axis));
        array<int> phase = {input.item.pose.phase_x, input.item.pose.phase_y, input.item.pose.phase_z};
        double plane_position = (coordinate(input.item.pose.cell, axis) + (sign < 0 ? 1 : 0)) *
                                FRAME_WORLD_UNITS_PER_CELL + phase[axis] * FRAME_WORLD_UNITS_PER_QUARTER;
        editor::Vector result;
        if (axis == 0) result.x = plane_position;
        else if (axis == 1) result.y = plane_position;
        else result.z = plane_position;
        return result;
    }

    editor::Vector grid_frame_world_point(const editor::ExportInput &in input,
                                          const editor::Vector &in normal, double u, double v) {
        return grid_frame_plane_origin(input, normal) + grid_frame_u_axis(normal) * u +
               grid_frame_v_axis(normal) * v;
    }

    editor::Vector grid_frame_local_vector(const editor::Vector &in normal, int yaw,
                                           const editor::Vector &in local) {
        editor::Vector u_axis = grid_frame_u_axis(normal);
        editor::Vector v_axis = grid_frame_v_axis(normal);
        editor::Vector first, second;
        if (yaw == 0) { first = u_axis; second = v_axis; }
        else if (yaw == 90) { first = v_axis; second = u_axis * -1; }
        else if (yaw == 180) { first = u_axis * -1; second = v_axis * -1; }
        else { first = v_axis * -1; second = u_axis; }
        return first * local.x + second * local.y + normal * local.z;
    }

    string grid_frame_model(int length) {
        if (length == 60) return resource::engine_path("barrier:frame_straight_60_model");
        if (length == 64) return resource::engine_path("barrier:frame_straight_64_model");
        return resource::engine_path("barrier:frame_straight_" + length + "_model");
    }

    array<int> grid_frame_fit(int length) {
        array<int> sizes = {256, 128, 120, 64, 60, 32, 28, 24};
        int unit_count = length / FRAME_CORNER_SIZE;
        array<int> piece_counts(unit_count + 1, 0x7fffffff);
        array<int> final_sizes(unit_count + 1, 0);
        piece_counts[0] = 0;
        for (int units = 1; units <= unit_count; ++units)
            for (uint index = 0; index < sizes.length(); ++index) {
                int size_units = sizes[index] / FRAME_CORNER_SIZE;
                if (size_units > units || piece_counts[units - size_units] == 0x7fffffff) continue;
                int candidate_count = piece_counts[units - size_units] + 1;
                if (candidate_count < piece_counts[units]) {
                    piece_counts[units] = candidate_count;
                    final_sizes[units] = sizes[index];
                }
            }
        array<int> reversed;
        int remaining = unit_count;
        while (remaining > 0) {
            int size = final_sizes[remaining];
            reversed.insertLast(size);
            remaining -= size / FRAME_CORNER_SIZE;
        }
        array<int> result;
        for (uint index = reversed.length(); index > 0; --index) result.insertLast(reversed[index - 1]);
        return result;
    }

    void grid_frame_prop(EntityBuilder@ builder, const editor::ExportInput &in input,
                         const editor::Vector &in normal, double u, double v, int yaw,
                         int length, bool is_corner, const string &in lighting_target) {
        editor::Vector local_offset, local_forward, local_up;
        if (is_corner) {
            local_offset = editor::Vector(2, 2, 2);
            local_forward = editor::Vector(1, 0, 0);
            local_up = editor::Vector(0, 0, 1);
        } else if (length == 60 || length == 64) {
            local_offset = editor::Vector(length, -4, 4);
            local_forward = editor::Vector(0, 1, 0);
            local_up = editor::Vector(1, 0, 0);
        } else {
            local_offset = editor::Vector(0, -2, 2);
            local_forward = editor::Vector(0, 0, 1);
            local_up = editor::Vector(1, 0, 0);
        }
        editor::Vector position = grid_frame_world_point(input, normal, u, v) +
                                  grid_frame_local_vector(normal, yaw, local_offset);
        editor::Vector forward = grid_frame_local_vector(normal, yaw, local_forward);
        editor::Vector up = grid_frame_local_vector(normal, yaw, local_up);
        editor::Vector angles = model_angles(forward, up);
        EntityDraft@ prop = builder.create("prop_static", "", position.x, position.y, position.z);
        prop.angles(angles.x, angles.y, angles.z);
        prop.keyvalue("lightingorigin", lighting_target);
        prop.keyvalue("model", is_corner ? resource::engine_path("barrier:frame_corner_model")
                                         : grid_frame_model(length));
        prop.keyvalue("skin", "0");
        prop.keyvalue("solid", "6");
    }

    void grid_frame_straight_run(EntityBuilder@ builder, const editor::ExportInput &in input,
                                 const editor::Vector &in normal, const GridFrameSquare &in start,
                                 int side, int count, bool has_start_corner, bool has_end_corner,
                                 const string &in lighting_target) {
        int total = count * FRAME_WORLD_UNITS_PER_QUARTER;
        int start_offset = has_start_corner ? FRAME_CORNER_SIZE : 0;
        int end_offset = total - (has_end_corner ? FRAME_CORNER_SIZE : 0);
        int length = end_offset - start_offset;
        int yaw = 0;
        int base_u = start.u, base_v = start.v;
        bool backwards = false;
        if (side == FRAME_NORTH) base_v += 1;
        else if (side == FRAME_SOUTH) { yaw = 180; backwards = true; }
        else if (side == FRAME_EAST) yaw = 90;
        else { base_u += 1; yaw = 270; backwards = true; }
        array<int> sizes = grid_frame_fit(length);
        int offset = start_offset;
        for (uint index = 0; index < sizes.length(); ++index) {
            int size = sizes[index];
            if (backwards) offset += size;
            double u = base_u * FRAME_WORLD_UNITS_PER_QUARTER +
                       (side == FRAME_NORTH || side == FRAME_SOUTH ? offset : 0);
            double v = base_v * FRAME_WORLD_UNITS_PER_QUARTER +
                       (side == FRAME_EAST || side == FRAME_WEST ? offset : 0);
            grid_frame_prop(builder, input, normal, u, v, yaw, size, false, lighting_target);
            if (!backwards) offset += size;
        }
    }

    void grid_frame_corner(EntityBuilder@ builder, const editor::ExportInput &in input,
                           const editor::Vector &in normal, int u, int v, int yaw,
                           const string &in lighting_target) {
        grid_frame_prop(builder, input, normal, u * FRAME_WORLD_UNITS_PER_QUARTER,
                        v * FRAME_WORLD_UNITS_PER_QUARTER, yaw, 0, true, lighting_target);
    }

    uint grid_frame_corner_owner(const array<int64> &in keys, const array<uint> &in owners,
                                 int u_offset, int v_offset, int v_stride, int u_count, int v_count) {
        uint owner = NO_FRAME_OWNER;
        for (int du = -1; du <= 0; ++du)
            for (int dv = -1; dv <= 0; ++dv) {
                int u = u_offset + du, v = v_offset + dv;
                if (u < 0 || u >= u_count || v < 0 || v >= v_count) continue;
                int index = grid_frame_find_key(keys, grid_frame_key(u, v, v_stride));
                if (index >= 0 && owners[index] < owner) owner = owners[index];
            }
        return owner;
    }

    void grid_frame_concave_corners(EntityBuilder@ builder, const editor::ExportInput &in input,
                                   const editor::Vector &in normal, const array<int64> &in active_keys,
                                   const array<uint> &in active_owners, int u_count, int v_count, int v_stride,
                                   const array<GridFrameSquare> &in owned, const string &in lighting_target) {
        for (uint index = 0; index < owned.length(); ++index) {
            GridFrameSquare square = owned[index];
            int u_offset = int(square.key / v_stride), v_offset = int(square.key % v_stride);
            for (int off_u = -1; off_u <= 1; off_u += 2)
                for (int off_v = -1; off_v <= 1; off_v += 2) {
                    int u_neighbor_offset = u_offset + off_u;
                    int v_neighbor_offset = v_offset + off_v;
                    int first_u_offset = u_offset;
                    int first_v_offset = v_neighbor_offset;
                    int second_u_offset = u_neighbor_offset;
                    int second_v_offset = v_offset;
                    if (u_neighbor_offset < 0 || u_neighbor_offset >= u_count ||
                        v_neighbor_offset < 0 || v_neighbor_offset >= v_count) continue;
                    int first_border = grid_frame_border_mask(active_keys, first_u_offset, first_v_offset,
                                                              u_count, v_count, v_stride);
                    int second_border = grid_frame_border_mask(active_keys, second_u_offset, second_v_offset,
                                                               u_count, v_count, v_stride);
                    int first_side = off_u > 0 ? FRAME_WEST : FRAME_EAST;
                    int second_side = off_v > 0 ? FRAME_NORTH : FRAME_SOUTH;
                    if ((first_border & first_side) == 0 || (second_border & second_side) == 0) continue;
                    int vertex_u_offset = off_u > 0 ? u_offset + 1 : u_offset;
                    int vertex_v_offset = off_v > 0 ? v_offset + 1 : v_offset;
                    if (grid_frame_corner_owner(active_keys, active_owners, vertex_u_offset, vertex_v_offset,
                                                v_stride, u_count, v_count) != input.item.identity) continue;
                    int yaw = off_u > 0 ? (off_v > 0 ? 180 : 90) : (off_v > 0 ? 270 : 0);
                    double u = (square.u + (off_u > 0 ? 1 : 0)) * FRAME_WORLD_UNITS_PER_QUARTER;
                    double v = (square.v + (off_v > 0 ? 1 : 0)) * FRAME_WORLD_UNITS_PER_QUARTER;
                    grid_frame_prop(builder, input, normal, u, v, yaw, 0, true, lighting_target);
                }
        }
    }

    void export_grid_frames(EntityBuilder@ builder, const editor::ExportInput &in input) {
        if (!input.authored_markers_ready) return;
        Bounds shape = bounds(input.item, input.related, input.chamber_origin, input.chamber_size);
        if (!shape.usable) return;
        editor::Vector normal = input.item.pose.forward;
        int axis = grid_frame_axis(normal);
        int first = axis == 0 ? 1 : 0;
        int second = axis == 2 ? 1 : 2;
        array<int> phase = {input.item.pose.phase_x, input.item.pose.phase_y, input.item.pose.phase_z};
        array<GridFramePeer> peers = grid_frame_peers(input, shape);
        Bounds active_shape = grid_frame_active_shape(shape, peers, normal);
        int u_min, u_max, v_min, v_max;
        grid_frame_range(active_shape, normal, phase[first], phase[second], u_min, u_max, v_min, v_max);
        int query_u_min = u_min;
        int query_v_min = v_min;
        int u_count = u_max - u_min + 1;
        int v_count = v_max - v_min + 1;
        int v_stride = v_count;
        array<uint> clearance = grid_frame_clearance(input, shape);
        int type = barrier_type_index(input.item.property("BarrierType", "glass"));
        array<int64> active_keys;
        array<uint> active_owners;
        grid_frame_active_tiles(input, shape, peers, clearance, normal, type,
                                query_u_min, query_v_min, u_count, v_count, phase[first], phase[second],
                                v_stride, active_keys, active_owners);
        array<GridFrameSquare> owned;
        for (int u = u_min; u <= u_max; ++u)
            for (int v = v_min; v <= v_max; ++v) {
                int u_offset = u - query_u_min, v_offset = v - query_v_min;
                int64 key = grid_frame_key(u_offset, v_offset, v_stride);
                if (grid_frame_active_owner(active_keys, active_owners, key) != input.item.identity) continue;
                GridFrameSquare square;
                square.u = u;
                square.v = v;
                square.key = key;
                square.border = grid_frame_border_mask(active_keys, u_offset, v_offset,
                                                       u_count, v_count, v_stride);
                owned.insertLast(square);
            }
        if (owned.length() == 0) return;

        string target = "barrier_frame_" + input.item.identity;
        double average_u = 0, average_v = 0;
        for (uint index = 0; index < owned.length(); ++index) {
            average_u += owned[index].u + 0.5;
            average_v += owned[index].v + 0.5;
        }
        average_u /= owned.length();
        average_v /= owned.length();
        uint lighting_square = 0;
        double nearest_distance = 0;
        for (uint index = 0; index < owned.length(); ++index) {
            double du = owned[index].u + 0.5 - average_u;
            double dv = owned[index].v + 0.5 - average_v;
            double distance = du * du + dv * dv;
            if (index == 0 || distance < nearest_distance) {
                lighting_square = index;
                nearest_distance = distance;
            }
        }
        const double LIGHTING_INSET = 1.0; // Mean of the Clean glass surface offset and half-thickness.
        editor::Vector lighting = grid_frame_world_point(
            input, normal, (owned[lighting_square].u + 0.5) * FRAME_WORLD_UNITS_PER_QUARTER,
            (owned[lighting_square].v + 0.5) * FRAME_WORLD_UNITS_PER_QUARTER) + normal * LIGHTING_INSET;
        string lighting_target = target + "-lighting";
        builder.create("info_lighting", lighting_target, lighting.x, lighting.y, lighting.z);

        array<uint> consumed(owned.length(), 0);
        for (uint index = 0; index < owned.length(); ++index) {
            GridFrameSquare square = owned[index];
            int u_offset = int(square.key / v_stride), v_offset = int(square.key % v_stride);
            for (int side_index = 0; side_index < 4; ++side_index) {
                int side = side_index == 0 ? FRAME_NORTH : side_index == 1 ? FRAME_SOUTH :
                           side_index == 2 ? FRAME_EAST : FRAME_WEST;
                if ((square.border & side) == 0 || (consumed[index] & uint(side)) != 0) continue;
                int run_du = side == FRAME_NORTH || side == FRAME_SOUTH ? 1 : 0;
                int run_dv = side == FRAME_EAST || side == FRAME_WEST ? 1 : 0;
                int start_trim_side = side == FRAME_NORTH || side == FRAME_SOUTH ? FRAME_EAST : FRAME_SOUTH;
                int end_trim_side = side == FRAME_NORTH || side == FRAME_SOUTH ? FRAME_WEST : FRAME_NORTH;
                int start_corner = side == FRAME_NORTH || side == FRAME_SOUTH ? start_trim_side : start_trim_side;
                int end_corner = end_trim_side;
                int start_index = index;
                int count = 0;
                while (start_index >= 0 && (owned[start_index].border & side) != 0 &&
                       (consumed[start_index] & uint(side)) == 0) {
                    consumed[start_index] |= uint(side);
                    ++count;
                    int next_u = int(owned[start_index].key / v_stride) + run_du;
                    int next_v = int(owned[start_index].key % v_stride) + run_dv;
                    if (next_u >= u_count || next_v >= v_count) break;
                    int next = grid_frame_find_square(owned, grid_frame_key(next_u, next_v, v_stride));
                    if (next < 0 || (owned[next].border & side) == 0) break;
                    start_index = next;
                }
                bool has_start_corner = (square.border & start_corner) != 0;
                GridFrameSquare end_square = owned[start_index];
                bool has_end_corner = (end_square.border & end_corner) != 0;
                grid_frame_straight_run(builder, input, normal, square, side, count,
                                        has_start_corner, has_end_corner, lighting_target);
            }
        }

        for (uint index = 0; index < owned.length(); ++index) {
            GridFrameSquare square = owned[index];
            int border = square.border;
            if ((border & (FRAME_NORTH | FRAME_EAST)) == (FRAME_NORTH | FRAME_EAST))
                grid_frame_corner(builder, input, normal, square.u, square.v + 1, 270, lighting_target);
            if ((border & (FRAME_NORTH | FRAME_WEST)) == (FRAME_NORTH | FRAME_WEST))
                grid_frame_corner(builder, input, normal, square.u + 1, square.v + 1, 180, lighting_target);
            if ((border & (FRAME_SOUTH | FRAME_EAST)) == (FRAME_SOUTH | FRAME_EAST))
                grid_frame_corner(builder, input, normal, square.u, square.v, 0, lighting_target);
            if ((border & (FRAME_SOUTH | FRAME_WEST)) == (FRAME_SOUTH | FRAME_WEST))
                grid_frame_corner(builder, input, normal, square.u + 1, square.v, 90, lighting_target);
        }
        grid_frame_concave_corners(builder, input, normal, active_keys, active_owners,
                                   u_count, v_count, v_stride, owned, lighting_target);
    }
}
