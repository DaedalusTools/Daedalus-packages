namespace math {
    import double degrees_per_radian() from "math";
}

namespace barrier {
    double corner_half_width() { return 0.05; }

    class PresentationInput {
        editor::Item item;
        array<editor::Item> related;
        array<editor::SpatialItem> spatial_items;
        array<editor::TerrainCellFact> terrain_facts;
        editor::Vector chamber_origin, chamber_size;
        uint modes = 40, selected = 0;
    }

    class Peer {
        uint identity = 0;
        int type = 0;
        bool eligible = false;
        editor::Vector normal;
        Bounds shape;
    }

    class CornerJoin {
        uint peer_identity = 0;
        int edge_axis = 0, tangent_axis = 0;
        editor::Vector peer_normal;
        double boundary = 0, pane_position = 0;
        double tangent_minimum = 0, tangent_maximum = 0;
        double column_minimum = 0, column_maximum = 0;
        double tangent_boundary_minimum = 0, tangent_boundary_maximum = 0;
        double peer_tangent_minimum = 0, peer_tangent_maximum = 0;
        double normal_pane_position = 0;
        double edge_inward = 0, normal_inward = 0, miter_sign = 0;
    }

    array<editor::Vector> directions() {
        return {editor::Vector(1, 0, 0), editor::Vector(0, 1, 0), editor::Vector(0, 0, 1),
                editor::Vector(-1, 0, 0), editor::Vector(0, -1, 0), editor::Vector(0, 0, -1)};
    }

    editor::SceneQueries scene_queries(const PresentationInput &in input) {
        editor::SceneQueries result;
        result.item_types = {"barrier.pane"};
        result.item_relationships = true;
        Bounds shape = bounds(input.item, input.related, input.chamber_origin, input.chamber_size);
        result.room_clips.insertLast(shape.requested);
        // Peers can only contribute at a pane cell or its immediate neighbor.
        editor::Region neighbors;
        neighbors.minimum = shape.minimum - editor::Vector(1, 1, 1);
        neighbors.maximum = shape.maximum + editor::Vector(2, 2, 2);
        result.room_clips.insertLast(neighbors);
        result.has_item_bounds = true;
        result.item_minimum = shape.minimum - editor::Vector(1, 1, 1);
        result.item_maximum = shape.maximum + editor::Vector(1, 1, 1);
        array<editor::Vector> axes = directions();
        // Fact indices are grouped as pane cells, perpendicular edges, then diagonal neighbors.
        for (int x = int(shape.minimum.x); x <= shape.maximum.x; ++x)
            for (int y = int(shape.minimum.y); y <= shape.maximum.y; ++y)
                for (int z = int(shape.minimum.z); z <= shape.maximum.z; ++z) {
                    editor::TerrainCellQuery query =
                        pane_terrain_query(editor::Vector(x, y, z), input.item.pose.forward);
                    result.terrain_cells.insertLast(query);
                    for (uint axis = 0; axis < axes.length(); ++axis) {
                        if (axes[axis].dot(input.item.pose.forward) != 0) continue;
                        query = pane_terrain_query(editor::Vector(x, y, z) + axes[axis], input.item.pose.forward);
                        result.terrain_cells.insertLast(query);
                    }
                }
        editor::Vector normal = input.item.pose.forward;
        int normal_axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        double plane_offset = coordinate(normal, normal_axis) < 0 ? 1 : 0;
        for (uint axis = 0; axis < axes.length(); ++axis) {
            editor::Vector direction = axes[axis];
            if (direction.dot(normal) != 0) continue;
            int edge_axis = direction.x != 0 ? 0 : direction.y != 0 ? 1 : 2;
            int tangent_axis = 3 - normal_axis - edge_axis;
            for (int tangent = int(coordinate(shape.minimum, tangent_axis));
                 tangent <= coordinate(shape.maximum, tangent_axis); ++tangent) {
                editor::Vector cell = shape.minimum;
                set_coordinate(cell, tangent_axis, tangent);
                set_coordinate(cell, edge_axis, coordinate(direction, edge_axis) > 0
                               ? coordinate(shape.maximum, edge_axis) : coordinate(shape.minimum, edge_axis));
                double edge_plane = coordinate(cell, edge_axis) +
                                    (coordinate(direction, edge_axis) > 0 ? 1 : 0);
                for (int peer_sign = -1; peer_sign <= 1; peer_sign += 2)
                    for (int inward = -1; inward <= 1; inward += 2) {
                        editor::Vector peer_cell = cell, peer_normal;
                        set_coordinate(peer_cell, edge_axis, edge_plane - (peer_sign < 0 ? 1 : 0));
                        set_coordinate(peer_cell, normal_axis, coordinate(cell, normal_axis) + plane_offset -
                                       (inward < 0 ? 1 : 0));
                        set_coordinate(peer_normal, edge_axis, peer_sign);
                        result.terrain_cells.insertLast(pane_terrain_query(peer_cell, peer_normal));
                    }
            }
        }
        int first_axis = normal_axis == 0 ? 1 : 0;
        int second_axis = normal_axis == 2 ? 1 : 2;
        for (int first = -1; first <= 1; first += 2)
            for (int second = -1; second <= 1; second += 2) {
                editor::Vector neighbor = shape.minimum;
                set_coordinate(neighbor, first_axis, first < 0 ? coordinate(shape.minimum, first_axis) - 1
                                                               : coordinate(shape.maximum, first_axis) + 1);
                set_coordinate(neighbor, second_axis, second < 0 ? coordinate(shape.minimum, second_axis) - 1
                                                                 : coordinate(shape.maximum, second_axis) + 1);
                result.terrain_cells.insertLast(pane_terrain_query(neighbor, normal));
            }
        return result;
    }

    array<Peer> peers(const PresentationInput &in input, const Bounds &in shape) {
        array<Peer> result;
        for (uint index = 0; index < input.spatial_items.length(); ++index) {
            editor::SpatialItem spatial = input.spatial_items[index];
            editor::Pose pose = spatial.item.pose;
            if (pose.phase_x != input.item.pose.phase_x || pose.phase_y != input.item.pose.phase_y ||
                pose.phase_z != input.item.pose.phase_z) continue;
            Peer peer;
            peer.identity = spatial.item.identity;
            peer.type = barrier_type_index(spatial.item.property("BarrierType", "glass"));
            peer.normal = pose.forward;
            peer.eligible = (parseInt(spatial.item.saved("errors", "0")) & 15) == 0;
            peer.shape = bounds(spatial.item, spatial.related, input.chamber_origin, input.chamber_size);
            if (!peer.shape.usable || peer.shape.minimum.x > shape.maximum.x + 1 ||
                peer.shape.maximum.x < shape.minimum.x - 1 ||
                peer.shape.minimum.y > shape.maximum.y + 1 || peer.shape.maximum.y < shape.minimum.y - 1 ||
                peer.shape.minimum.z > shape.maximum.z + 1 || peer.shape.maximum.z < shape.minimum.z - 1) continue;
            result.insertLast(peer);
        }
        return result;
    }

    // The original viewport draws panes independently (FUN_104a7960, recon\full\funcs_0016.c).
    // Join their preview geometry where two perpendicular pane edges meet.
    array<CornerJoin> corner_joins(const PresentationInput &in input, const Bounds &in shape,
                                   const array<Peer> &in nearby) {
        array<CornerJoin> result;
        if ((parseInt(input.item.saved("errors", "0")) & 15) != 0) return result;
        editor::Vector normal = input.item.pose.forward;
        int normal_axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        double plane = coordinate(input.item.pose.cell, normal_axis) +
                       (coordinate(normal, normal_axis) < 0 ? 1 : 0);
        for (uint index = 0; index < nearby.length(); ++index) {
            Peer peer = nearby[index];
            if (!peer.eligible || peer.identity == input.item.identity || peer.normal.dot(normal) != 0) continue;
            int edge_axis = peer.normal.x != 0 ? 0 : peer.normal.y != 0 ? 1 : 2;
            int tangent_axis = 3 - normal_axis - edge_axis;
            double peer_plane = coordinate(peer.shape.minimum, edge_axis) +
                                (coordinate(peer.normal, edge_axis) < 0 ? 1 : 0);
            if (peer_plane != coordinate(shape.exact_minimum, edge_axis) &&
                peer_plane != coordinate(shape.exact_maximum, edge_axis)) continue;
            if (plane != coordinate(peer.shape.exact_minimum, normal_axis) &&
                plane != coordinate(peer.shape.exact_maximum, normal_axis)) continue;
            double low = max(coordinate(shape.exact_minimum, tangent_axis),
                             coordinate(peer.shape.exact_minimum, tangent_axis));
            double high = min(coordinate(shape.exact_maximum, tangent_axis),
                              coordinate(peer.shape.exact_maximum, tangent_axis));
            if (high <= low) continue;
            CornerJoin join;
            join.peer_identity = peer.identity;
            join.peer_normal = peer.normal;
            join.edge_axis = edge_axis;
            join.tangent_axis = tangent_axis;
            join.boundary = peer_plane;
            join.pane_position = peer_plane + coordinate(peer.normal, edge_axis) * corner_half_width();
            join.tangent_minimum = low;
            join.tangent_maximum = high;
            join.column_minimum = low;
            join.column_maximum = high;
            join.tangent_boundary_minimum = coordinate(shape.exact_minimum, tangent_axis);
            join.tangent_boundary_maximum = coordinate(shape.exact_maximum, tangent_axis);
            join.peer_tangent_minimum = coordinate(peer.shape.exact_minimum, tangent_axis);
            join.peer_tangent_maximum = coordinate(peer.shape.exact_maximum, tangent_axis);
            join.normal_pane_position = plane + coordinate(normal, normal_axis) * corner_half_width();
            join.edge_inward = peer_plane == coordinate(shape.exact_minimum, edge_axis) ? 1 : -1;
            join.normal_inward = plane == coordinate(peer.shape.exact_minimum, normal_axis) ? 1 : -1;
            join.miter_sign = join.edge_inward * join.normal_inward;
            result.insertLast(join);
        }
        return result;
    }

    int scene_cell_index(const Bounds &in shape, const editor::Vector &in cell) {
        int height = int(shape.maximum.z - shape.minimum.z) + 1;
        int depth = int(shape.maximum.y - shape.minimum.y) + 1;
        return ((int(cell.x - shape.minimum.x) * depth + int(cell.y - shape.minimum.y)) * height +
                int(cell.z - shape.minimum.z));
    }

    uint scene_cell_count(const Bounds &in shape) {
        return uint((shape.maximum.x - shape.minimum.x + 1) * (shape.maximum.y - shape.minimum.y + 1) *
                    (shape.maximum.z - shape.minimum.z + 1));
    }

    uint scene_corner_query_count(const Bounds &in shape, int normal_axis) {
        int first = normal_axis == 0 ? 1 : 0;
        int second = normal_axis == 2 ? 1 : 2;
        return uint(8 * (coordinate(shape.maximum, first) - coordinate(shape.minimum, first) + 1 +
                         coordinate(shape.maximum, second) - coordinate(shape.minimum, second) + 1));
    }

    bool visible_quarter(const PresentationInput &in input, const Bounds &in shape,
                         const editor::Vector &in point) {
        editor::Vector cell(floor(point.x), floor(point.y), floor(point.z));
        if (!contains(shape, cell)) return false;
        int normal_axis = input.item.pose.forward.x != 0 ? 0 : input.item.pose.forward.y != 0 ? 1 : 2;
        int first = normal_axis == 0 ? 1 : 0;
        int second = normal_axis == 2 ? 1 : 2;
        int u = int(floor((coordinate(point, first) - coordinate(cell, first)) * 4));
        int v = int(floor((coordinate(point, second) - coordinate(cell, second)) * 4));
        uint bit = 1 << (u * 4 + v);
        uint terrain = input.terrain_facts[scene_cell_index(shape, cell) * 5].solid_quarters;
        return (pane_quarter_mask(shape, cell, input.item.pose.forward) & ~terrain & bit) != 0;
    }

    bool scene_quarter_clear(const PresentationInput &in input, const Bounds &in shape,
                             const editor::Vector &in point) {
        editor::Vector cell(floor(point.x), floor(point.y), floor(point.z));
        editor::Vector nearest(min(max(cell.x, shape.minimum.x), shape.maximum.x),
                               min(max(cell.y, shape.minimum.y), shape.maximum.y),
                               min(max(cell.z, shape.minimum.z), shape.maximum.z));
        editor::Vector offset = cell - nearest;
        uint query = uint(scene_cell_index(shape, nearest) * 5);
        if (offset != editor::Vector()) {
            array<editor::Vector> axes = directions();
            uint slot = 1;
            bool found = false;
            for (uint index = 0; index < axes.length(); ++index) {
                if (axes[index].dot(input.item.pose.forward) != 0) continue;
                if (axes[index] == offset) {
                    query += slot;
                    found = true;
                    break;
                }
                ++slot;
            }
            if (!found) {
                int normal_axis = input.item.pose.forward.x != 0 ? 0 : input.item.pose.forward.y != 0 ? 1 : 2;
                int first = normal_axis == 0 ? 1 : 0;
                int second = normal_axis == 2 ? 1 : 2;
                double first_offset = coordinate(offset, first), second_offset = coordinate(offset, second);
                if (abs(first_offset) != 1 || abs(second_offset) != 1 ||
                    coordinate(offset, normal_axis) != 0) return false;
                query = scene_cell_count(shape) * 5 + scene_corner_query_count(shape, normal_axis) +
                        uint((first_offset > 0 ? 2 : 0) + (second_offset > 0 ? 1 : 0));
            }
        }
        int normal_axis = input.item.pose.forward.x != 0 ? 0 : input.item.pose.forward.y != 0 ? 1 : 2;
        int first = normal_axis == 0 ? 1 : 0;
        int second = normal_axis == 2 ? 1 : 2;
        int u = int(floor((coordinate(point, first) - coordinate(cell, first)) * 4));
        int v = int(floor((coordinate(point, second) - coordinate(cell, second)) * 4));
        return (input.terrain_facts[query].solid_quarters & (1 << (u * 4 + v))) == 0;
    }

    array<CornerJoin> visible_corner_joins(const PresentationInput &in input, const Bounds &in shape,
                                           const editor::Vector &in cell, const array<CornerJoin> &in joins) {
        array<CornerJoin> result;
        editor::Vector normal = input.item.pose.forward;
        int normal_axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        array<editor::Vector> axes = directions();
        for (uint index = 0; index < joins.length(); ++index) {
            CornerJoin join = joins[index];
            double edge_cell = join.boundary - (join.edge_inward < 0 ? 1 : 0);
            if (coordinate(cell, join.edge_axis) != edge_cell) continue;
            double low = max(join.tangent_minimum, coordinate(cell, join.tangent_axis));
            double high = min(join.tangent_maximum, coordinate(cell, join.tangent_axis) + 1);
            if (high <= low) continue;
            uint query = scene_cell_count(shape) * 5;
            for (uint axis = 0; axis < axes.length(); ++axis) {
                if (axes[axis].dot(normal) != 0) continue;
                if (coordinate(axes[axis], join.edge_axis) == -join.edge_inward) break;
                int previous_edge = axes[axis].x != 0 ? 0 : axes[axis].y != 0 ? 1 : 2;
                int previous_tangent = 3 - normal_axis - previous_edge;
                query += uint(4 * (coordinate(shape.maximum, previous_tangent) -
                                   coordinate(shape.minimum, previous_tangent) + 1));
            }
            int peer_sign = coordinate(join.peer_normal, join.edge_axis) > 0 ? 1 : 0;
            int inward = join.normal_inward > 0 ? 1 : 0;
            query += uint(4 * (coordinate(cell, join.tangent_axis) -
                               coordinate(shape.minimum, join.tangent_axis)) + peer_sign * 2 + inward);
            uint peer_terrain = input.terrain_facts[query].solid_quarters;
            double peer_cell_normal = coordinate(cell, normal_axis) +
                                      (coordinate(normal, normal_axis) < 0 ? 1 : 0) -
                                      (join.normal_inward < 0 ? 1 : 0);
            int peer_first = join.edge_axis == 0 ? 1 : 0;
            int peer_second = join.edge_axis == 2 ? 1 : 2;
            double segment = low;
            while (segment < high - 0.000001) {
                double end = min(high, (floor(segment * 4 + 0.000001) + 1) * 0.25);
                editor::Vector sample = cell + editor::Vector(0.5, 0.5, 0.5);
                set_coordinate(sample, join.edge_axis, join.boundary + join.edge_inward * 0.125);
                set_coordinate(sample, join.tangent_axis, (segment + end) * 0.5);
                bool visible = visible_quarter(input, shape, sample);
                int peer_u = join.tangent_axis == peer_first
                    ? int(floor((coordinate(sample, join.tangent_axis) - coordinate(cell, join.tangent_axis)) * 4))
                    : int(floor((coordinate(cell, normal_axis) +
                                (coordinate(normal, normal_axis) < 0 ? 1 : 0) +
                                join.normal_inward * 0.125 - peer_cell_normal) * 4));
                int peer_v = join.tangent_axis == peer_second
                    ? int(floor((coordinate(sample, join.tangent_axis) - coordinate(cell, join.tangent_axis)) * 4))
                    : int(floor((coordinate(cell, normal_axis) +
                                (coordinate(normal, normal_axis) < 0 ? 1 : 0) +
                                join.normal_inward * 0.125 - peer_cell_normal) * 4));
                if (visible && (peer_terrain & (1 << (peer_u * 4 + peer_v))) == 0) {
                    CornerJoin segment_join = join;
                    segment_join.tangent_minimum = segment;
                    segment_join.tangent_maximum = end;
                    result.insertLast(segment_join);
                }
                segment = end;
            }
        }
        return result;
    }

    int corner_join_at(const array<CornerJoin> &in joins, int edge_axis, double boundary,
                       double tangent_position) {
        int found = -1;
        for (uint index = 0; index < joins.length(); ++index) {
            CornerJoin join = joins[index];
            if (join.edge_axis != edge_axis || join.boundary != boundary ||
                tangent_position < join.tangent_minimum - 0.000001 ||
                tangent_position > join.tangent_maximum + 0.000001) continue;
            if (found < 0 || join.peer_identity < joins[found].peer_identity) found = int(index);
        }
        return found;
    }

    double corner_pane_boundary(const array<CornerJoin> &in joins, int edge_axis, double boundary,
                                double tangent_position) {
        int index = corner_join_at(joins, edge_axis, boundary, tangent_position);
        return index < 0 ? boundary : joins[index].pane_position;
    }

    bool cell_has_corner(const array<CornerJoin> &in joins, const editor::Vector &in cell) {
        for (uint index = 0; index < joins.length(); ++index) {
            CornerJoin join = joins[index];
            double edge = coordinate(cell, join.edge_axis);
            double tangent = coordinate(cell, join.tangent_axis);
            if (join.boundary >= edge && join.boundary <= edge + 1 &&
                join.tangent_minimum < tangent + 1 && join.tangent_maximum > tangent) return true;
        }
        return false;
    }

    void move_corner_endpoint(editor::Vector &inout point, const array<CornerJoin> &in joins,
                              int normal_axis, int frame_axis, double frame_boundary) {
        for (uint index = 0; index < joins.length(); ++index) {
            CornerJoin join = joins[index];
            if (frame_axis == join.edge_axis) continue;
            double distance = coordinate(point, join.edge_axis) - join.boundary;
            if (distance < -0.000001 || distance > 0.000001) continue;
            double tangent = coordinate(point, join.tangent_axis);
            if (tangent < join.tangent_minimum - 0.000001 ||
                tangent > join.tangent_maximum + 0.000001) continue;
            double position = join.pane_position;
            if (frame_axis == join.tangent_axis &&
                (frame_boundary == join.column_minimum || frame_boundary == join.column_maximum)) {
                position += join.miter_sign * (coordinate(point, normal_axis) - join.normal_pane_position);
            }
            set_coordinate(point, join.edge_axis, position);
        }
    }

    bool handles_visible(const PresentationInput &in input) {
        if (input.selected == input.item.identity || input.item.handle_state == 2) return true;
        for (uint index = 0; index < input.related.length(); ++index)
            if (input.related[index].handle_state == 2 || input.related[index].identity == input.selected) return true;
        return false;
    }

    void quad(editor::ScenePlan &inout result, const editor::Vector &in a, const editor::Vector &in b,
              const editor::Vector &in c, const editor::Vector &in d, uint first, uint second,
              uint third, uint fourth, bool depth_write = false, bool grate = false, bool back = false,
              double texture_u_min = 0, double texture_u_max = 1,
              double texture_v_min = 0, double texture_v_max = 1) {
        editor::SceneQuad face;
        face.vertices = {a, b, c, d};
        face.colors = {first, second, third, fourth};
        face.depth_write = depth_write;
        face.grate = grate;
        if (grate) {
            if (back) face.texture_coordinates = {
                editor::Vector(texture_u_min, texture_v_min, 0), editor::Vector(texture_u_min, texture_v_max, 0),
                editor::Vector(texture_u_max, texture_v_max, 0), editor::Vector(texture_u_max, texture_v_min, 0)};
            else face.texture_coordinates = {
                editor::Vector(texture_u_min, texture_v_min, 0), editor::Vector(texture_u_max, texture_v_min, 0),
                editor::Vector(texture_u_max, texture_v_max, 0), editor::Vector(texture_u_min, texture_v_max, 0)};
        }
        result.quads.insertLast(face);
    }

    uint color(int red, int green, int blue, int alpha = 255) {
        return uint(red) | (uint(green) << 8) | (uint(blue) << 16) | (uint(alpha) << 24);
    }

    uint corner_face_color(const editor::Vector &in normal, bool eligible, int type) {
        int axis = abs(normal.x) > abs(normal.y) ? 0 : 1;
        if (abs(normal.z) > abs(coordinate(normal, axis))) axis = 2;
        int shade = (type == 0 ? 190 : 100) + 30 * axis;
        return eligible ? color(shade, shade, shade) : color(190 + 30 * axis, 100 + 30 * axis, 100 + 30 * axis);
    }

    void corner_cap(editor::ScenePlan &inout result, const array<editor::Vector> &in corners,
                    const editor::Vector &in along, bool forward, bool upper,
                    bool ends_here, bool peer_ends_here, bool eligible, int type) {
        if (ends_here && peer_ends_here) return;
        // The ending rails occupy complementary halves of the square's diagonal.
        array<editor::Vector> cap = corners;
        if (ends_here) cap.removeAt(3);
        else if (peer_ends_here) cap.removeAt(1);
        if (upper)
            for (uint index = 0; index < cap.length(); ++index) cap[index] = cap[index] + along;
        if (forward != upper) {
            for (uint index = 0; index < cap.length() / 2; ++index) {
                editor::Vector saved = cap[index];
                cap[index] = cap[cap.length() - index - 1];
                cap[cap.length() - index - 1] = saved;
            }
        }
        uint shade = corner_face_color((cap[1] - cap[0]).cross(cap[2] - cap[0]), eligible, type);
        quad(result, cap[0], cap[1], cap[2], cap[cap.length() - 1], shade, shade, shade, shade, true);
    }

    void corner_frame(editor::ScenePlan &inout result, const editor::Pose &in pose,
                      const CornerJoin &in join, double low, double high, bool eligible, int type) {
        int normal_axis = pose.forward.x != 0 ? 0 : pose.forward.y != 0 ? 1 : 2;
        double pane_position = coordinate(pose.cell, normal_axis) + 0.5 -
                               coordinate(pose.forward, normal_axis) * 0.45;
        editor::Vector center;
        set_coordinate(center, normal_axis, pane_position);
        set_coordinate(center, join.edge_axis, join.pane_position);
        set_coordinate(center, join.tangent_axis, low);
        editor::Vector first, second, along;
        set_coordinate(first, normal_axis, join.normal_inward * corner_half_width());
        set_coordinate(second, join.edge_axis, join.edge_inward * corner_half_width());
        set_coordinate(along, join.tangent_axis, high - low);
        array<editor::Vector> corners = {center - first - second, center + first - second,
                                         center + first + second, center - first + second};
        bool forward = first.cross(second).dot(along) > 0;
        for (uint index = 0; index < corners.length(); ++index) {
            editor::Vector a = corners[index], b = corners[(index + 1) % corners.length()];
            uint shade = corner_face_color((b - a).cross(along), eligible, type);
            if (forward) quad(result, a, b, b + along, a + along, shade, shade, shade, shade, true);
            else quad(result, a + along, b + along, b, a, shade, shade, shade, shade, true);
        }
        if (abs(low - join.column_minimum) < 0.000001) {
            corner_cap(result, corners, along, forward, false,
                       low == join.tangent_boundary_minimum, low == join.peer_tangent_minimum, eligible, type);
        }
        if (abs(high - join.column_maximum) < 0.000001) {
            corner_cap(result, corners, along, forward, true,
                       high == join.tangent_boundary_maximum, high == join.peer_tangent_maximum, eligible, type);
        }
    }

    void quarter_frame_edge(editor::ScenePlan &inout result, const editor::Vector &in edge,
                            const editor::Vector &in tangent, const editor::Vector &in normal,
                            const editor::Vector &in inward, double half_length,
                            bool eligible, int type, double first_miter = 0, double last_miter = 0) {
        int axis = inward.x != 0 ? 0 : inward.y != 0 ? 1 : 2;
        uint bright = eligible ? color((type == 0 ? 190 : 100) + 30 * axis,
                                       (type == 0 ? 190 : 100) + 30 * axis,
                                       (type == 0 ? 190 : 100) + 30 * axis)
                               : color(190 + 30 * axis, 100 + 30 * axis, 100 + 30 * axis);
        uint dark = eligible ? color((type == 0 ? 150 : 75) + 15 * axis,
                                     (type == 0 ? 150 : 75) + 15 * axis,
                                     (type == 0 ? 150 : 75) + 15 * axis)
                             : color(150 + 15 * axis, 100 + 15 * axis, 100 + 15 * axis);
        uint base = eligible ? (type == 0 ? 0xffffffff : 0x96969696) : 0xff6464ff;
        editor::Vector a = edge + tangent * half_length - normal * 0.5;
        editor::Vector b = edge + tangent * half_length - normal * 0.4;
        editor::Vector c = edge + tangent * (half_length + first_miter) + inward * 0.05 - normal * 0.45;
        editor::Vector d = edge - tangent * half_length - normal * 0.5;
        editor::Vector e = edge - tangent * half_length - normal * 0.4;
        editor::Vector f = edge - tangent * (half_length + last_miter) + inward * 0.05 - normal * 0.45;
        quad(result, f, d, a, c, base, bright, bright, base, true);
        quad(result, c, b, e, f, bright, dark, dark, bright, true);
        quad(result, b, a, d, e, dark, bright, bright, dark, true);
    }

    editor::Vector frame_point(const editor::Pose &in pose, int first, int second,
                               double first_position, double second_position) {
        editor::Vector result = pose.cell + editor::Vector(0.5, 0.5, 0.5);
        set_coordinate(result, first, first_position);
        set_coordinate(result, second, second_position);
        return result;
    }

    void pane_frame(editor::ScenePlan &inout result, const editor::Pose &in pose,
                    const Bounds &in shape, bool eligible, int type) {
        editor::Vector normal = pose.forward;
        int axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        editor::Vector first = axis == 0 ? editor::Vector(0, 1, 0) : editor::Vector(1, 0, 0);
        editor::Vector second = axis == 2 ? editor::Vector(0, 1, 0) : editor::Vector(0, 0, 1);
        int first_axis = axis == 0 ? 1 : 0;
        int second_axis = axis == 2 ? 1 : 2;
        double first_minimum = coordinate(shape.exact_minimum, first_axis);
        double first_maximum = coordinate(shape.exact_maximum, first_axis);
        double second_minimum = coordinate(shape.exact_minimum, second_axis);
        double second_maximum = coordinate(shape.exact_maximum, second_axis);
        double first_middle = (first_minimum + first_maximum) * 0.5;
        double second_middle = (second_minimum + second_maximum) * 0.5;
        quarter_frame_edge(result, frame_point(pose, first_axis, second_axis,
                                               first_minimum, second_middle),
                           second, normal, first, max(0.0, (second_maximum - second_minimum) * 0.5 - 0.16),
                           eligible, type);
        quarter_frame_edge(result, frame_point(pose, first_axis, second_axis,
                                               first_maximum, second_middle),
                           second, normal, first * -1,
                           max(0.0, (second_maximum - second_minimum) * 0.5 - 0.16),
                           eligible, type);
        quarter_frame_edge(result, frame_point(pose, first_axis, second_axis,
                                               first_middle, second_minimum),
                           first, normal, second, (first_maximum - first_minimum) * 0.5,
                           eligible, type);
        quarter_frame_edge(result, frame_point(pose, first_axis, second_axis,
                                               first_middle, second_maximum),
                           first, normal, second * -1, (first_maximum - first_minimum) * 0.5,
                           eligible, type);
    }

    editor::Vector model_angles(const editor::Vector &in forward, const editor::Vector &in normal) {
        editor::Vector left = normal.cross(forward);
        double horizontal = sqrt(forward.x * forward.x + forward.y * forward.y);
        double degrees = math::degrees_per_radian();
        return editor::Vector(atan2(-forward.z, horizontal) * degrees,
            (horizontal <= 0.001 ? atan2(-left.x, left.y) : atan2(forward.y, forward.x)) * degrees,
            horizontal <= 0.001 ? 0 : atan2(left.z, left.y * forward.x - left.x * forward.y) * degrees);
    }

    void clamp_frame_tangent(editor::Vector &inout point, int axis, double minimum, double maximum) {
        set_coordinate(point, axis, min(max(coordinate(point, axis), minimum), maximum));
    }

    bool pane_contains_point(const Bounds &in shape, const editor::Vector &in point, int first, int second) {
        return coordinate(point, first) > coordinate(shape.exact_minimum, first) &&
               coordinate(point, first) < coordinate(shape.exact_maximum, first) &&
               coordinate(point, second) > coordinate(shape.exact_minimum, second) &&
               coordinate(point, second) < coordinate(shape.exact_maximum, second);
    }

    int frame_corner_occupancy(const PresentationInput &in input, const Bounds &in shape,
                               const array<Peer> &in nearby, int type, const editor::Vector &in point,
                               int frame_axis, double boundary, int tangent_axis, double distance) {
        editor::Vector normal = input.item.pose.forward;
        int normal_axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        double endpoint = coordinate(point, tangent_axis);
        int occupied = 0;
        uint coverage = 0;
        for (int first = -1; first <= 1; first += 2)
            for (int second = -1; second <= 1; second += 2) {
                editor::Vector sample = point;
                set_coordinate(sample, normal_axis, coordinate(shape.minimum, normal_axis) + 0.5);
                set_coordinate(sample, frame_axis, boundary + first * distance);
                set_coordinate(sample, tangent_axis, endpoint + second * distance);
                bool present = pane_contains_point(shape, sample, frame_axis, tangent_axis);
                for (uint index = 0; index < nearby.length() && !present; ++index)
                    if (nearby[index].eligible && nearby[index].normal == normal && nearby[index].type == type &&
                        coordinate(nearby[index].shape.minimum, normal_axis) == coordinate(shape.minimum, normal_axis))
                        present = pane_contains_point(nearby[index].shape, sample, frame_axis, tangent_axis);
                if (present && scene_quarter_clear(input, shape, sample)) {
                    ++occupied;
                    coverage |= 1 << ((first > 0 ? 2 : 0) + (second > 0 ? 1 : 0));
                }
            }
        if (occupied == 2 && (coverage == 6 || coverage == 9)) occupied = 1;
        return occupied;
    }

    void miter_frame_tip(editor::Vector &inout point, const PresentationInput &in input,
                         const Bounds &in shape, const array<Peer> &in nearby, const array<CornerJoin> &in joins,
                         int type, int frame_axis, double boundary, int tangent_axis, double tangent_middle,
                         double width) {
        for (uint index = 0; index < joins.length(); ++index) {
            CornerJoin join = joins[index];
            double edge = coordinate(point, join.edge_axis);
            double tangent = coordinate(point, join.tangent_axis);
            if (abs(edge - join.boundary) < 0.000001 && tangent >= join.tangent_minimum - 0.000001 &&
                tangent <= join.tangent_maximum + 0.000001) return;
        }
        double endpoint = coordinate(point, tangent_axis);
        int occupied = frame_corner_occupancy(input, shape, nearby, type, point, frame_axis, boundary,
                                              tangent_axis, 0.0625);
        if (occupied != 1 && occupied != 3) return;
        double inward = tangent_middle > endpoint ? 1 : -1;
        set_coordinate(point, tangent_axis, endpoint + inward * (occupied == 1 ? 1 : -1) * 0.05 * width);
    }

    double terrain_frame_miter(const PresentationInput &in input, const Bounds &in shape,
                               const array<Peer> &in nearby, int type,
                               const editor::Vector &in endpoint, const editor::Vector &in direction,
                               const editor::Vector &in tangent) {
        int direction_axis = direction.x != 0 ? 0 : direction.y != 0 ? 1 : 2;
        int tangent_axis = tangent.x != 0 ? 0 : tangent.y != 0 ? 1 : 2;
        int occupied = frame_corner_occupancy(input, shape, nearby, type, endpoint, direction_axis,
                                               coordinate(endpoint, direction_axis), tangent_axis, 0.125);
        return occupied == 3 ? 0.05 : occupied == 1 ? -0.05 : 0;
    }

    void terrain_frame_edges(editor::ScenePlan &inout result, const PresentationInput &in input,
                             const editor::Vector &in cell,
                             const editor::Vector &in normal, const editor::Vector &in direction,
                             const Bounds &in shape, const array<Peer> &in nearby,
                             uint visible, uint terrain, uint neighbor_terrain,
                             bool eligible, int type) {
        int normal_axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        int first_axis = normal_axis == 0 ? 1 : 0;
        int second_axis = normal_axis == 2 ? 1 : 2;
        int direction_axis = direction.x != 0 ? 0 : direction.y != 0 ? 1 : 2;
        int tangent_axis = 3 - normal_axis - direction_axis;
        int step = int(coordinate(direction, direction_axis));
        for (int first = 0; first < 4; ++first)
            for (int second = 0; second < 4; ++second) {
                if ((visible & (1 << (first * 4 + second))) == 0) continue;
                int next_first = first + (direction_axis == first_axis ? step : 0);
                int next_second = second + (direction_axis == second_axis ? step : 0);
                bool crosses_cell = next_first < 0 || next_first >= 4 || next_second < 0 || next_second >= 4;
                int wrapped_first = (next_first + 4) % 4;
                int wrapped_second = (next_second + 4) % 4;
                uint adjacent = crosses_cell ? neighbor_terrain : terrain;
                if ((adjacent & (1 << (wrapped_first * 4 + wrapped_second))) == 0) continue;
                double neighbor_position = coordinate(cell, direction_axis) +
                    ((direction_axis == first_axis ? next_first : next_second) + 0.5) * 0.25;
                if (neighbor_position < coordinate(shape.exact_minimum, direction_axis) ||
                    neighbor_position >= coordinate(shape.exact_maximum, direction_axis)) continue;
                editor::Vector edge = cell + editor::Vector(0.5, 0.5, 0.5);
                int direction_quarter = direction_axis == first_axis ? first : second;
                int tangent_quarter = tangent_axis == first_axis ? first : second;
                set_coordinate(edge, direction_axis, coordinate(cell, direction_axis) +
                               (direction_quarter + (step > 0 ? 1 : 0)) * 0.25);
                set_coordinate(edge, tangent_axis, coordinate(cell, tangent_axis) + (tangent_quarter + 0.5) * 0.25);
                editor::Vector tangent = direction.cross(normal);
                double first_miter = terrain_frame_miter(input, shape, nearby, type, edge + tangent * 0.125,
                                                         direction, tangent);
                double last_miter = terrain_frame_miter(input, shape, nearby, type, edge - tangent * 0.125,
                                                        direction, tangent);
                quarter_frame_edge(result, edge, tangent, normal, direction * -1,
                                   0.125, eligible, type, first_miter, last_miter);
            }
    }

    class ExtentSceneInput {
        editor::Item item;
        array<editor::Item> related;
        uint selected = 0;
    }

    editor::ScenePlan extent_scene(const ExtentSceneInput &in input) {
        editor::ScenePlan result;
        editor::Item parent = owner(input.related);
        if (parent.identity == 0 ||
            (input.selected != parent.identity && input.selected != input.item.identity &&
             parent.handle_state != 2 && input.item.handle_state != 2)) return result;
        editor::Model model;
        model.has_position = model.absolute_angles = model.extent = true;
        model.position = input.item.pose.cell + input.item.pose.offset + editor::Vector(0.5, 0.5, 0.5) -
                         input.item.pose.forward * 0.25 - input.item.pose.normal * 0.25;
        model.angles = model_angles(input.item.pose.forward * -1, input.item.pose.normal);
        bool selected = input.selected == input.item.identity || input.item.handle_state == 2;
        model.color = selected ? 0xffffffff : 0x9bffffff;
        model.overlay_alpha = (selected ? 155.0 : 100.0) / 255.0;
        result.models.insertLast(model);
        return result;
    }

    void anchor_guides(editor::ScenePlan &inout result, const PresentationInput &in input, int type) {
        if ((input.modes & 8) == 0 || !handles_visible(input)) return;
        editor::Item first = extent(input.related, 0), top = extent(input.related, 1),
                     last = extent(input.related, 2);
        if (first.identity == 0 || top.identity == 0 || last.identity == 0) return;
        editor::Vector common = input.item.pose.offset + editor::Vector(0.5, 0.5, 0.5) -
                                input.item.pose.forward * 0.48;
        editor::Vector parent_phase = pose_position(input.item.pose) - input.item.pose.cell;
        editor::Vector a = common + pose_position(first.pose) - parent_phase + first.pose.forward * 0.5;
        editor::Vector b = common + pose_position(last.pose) - parent_phase + last.pose.forward * 0.5;
        editor::Vector c = common + input.item.pose.cell - input.item.pose.normal * 0.5;
        editor::Vector d = common + pose_position(top.pose) - parent_phase + top.pose.forward * 0.5;
        for (int pass = 0; pass < 3; ++pass) {
            uint tint = pass == 0 ? (type == 1 ? 0x7c64e0f3 : 0x73edbe61) :
                        pass == 1 ? (type == 1 ? 0xe1e0eff6 : 0xe1f6efe0) :
                                    (type == 1 ? 0x46b7f1ff : 0x46ead8b2);
            editor::Guide horizontal(a, b, tint), vertical(c, d, tint);
            horizontal.width = vertical.width = pass == 0 ? 4 : pass == 1 ? 1 : 2;
            horizontal.always_depth = vertical.always_depth = pass == 2;
            result.guides.insertLast(horizontal);
            result.guides.insertLast(vertical);
        }
    }

    editor::ScenePlan scene(const PresentationInput &in input) {
        editor::ScenePlan result;
        editor::Vector normal = input.item.pose.forward, up = input.item.pose.normal;
        editor::Model model;
        model.has_position = true;
        model.position = input.item.pose.cell + input.item.pose.offset +
                         editor::Vector(0.5, 0.5, 0.5) - normal * 0.48;
        result.models.insertLast(model);
        if (input.terrain_facts.length() == 0) return result;
        Bounds shape = bounds(input.item, input.related, input.chamber_origin, input.chamber_size);
        array<Peer> nearby = peers(input, shape);
        array<CornerJoin> possible_joins = corner_joins(input, shape, nearby);
        array<editor::Vector> axes = directions();
        int type = barrier_type_index(input.item.property("BarrierType", "glass"));
        bool eligible = (parseInt(input.item.saved("errors", "0")) & 15) == 0;
        bool partial = false;
        for (int x = int(shape.minimum.x); x <= shape.maximum.x && !partial; ++x)
            for (int y = int(shape.minimum.y); y <= shape.maximum.y && !partial; ++y)
                for (int z = int(shape.minimum.z); z <= shape.maximum.z; ++z) {
                    uint mask = pane_quarter_mask(shape, editor::Vector(x, y, z), normal);
                    if (mask != 0 && mask != 65535) partial = true;
                }
        uint fact = 0;
        for (int x = int(shape.minimum.x); x <= shape.maximum.x; ++x)
            for (int y = int(shape.minimum.y); y <= shape.maximum.y; ++y)
                for (int z = int(shape.minimum.z); z <= shape.maximum.z; ++z) {
                    editor::Vector cell(x, y, z);
                    uint terrain = input.terrain_facts[fact++].solid_quarters;
                    uint mask = pane_quarter_mask(shape, cell, normal) & ~terrain;
                    bool solid = mask == 0;
                    array<CornerJoin> joins = visible_corner_joins(input, shape, cell, possible_joins);
                    bool corner_cell = cell_has_corner(joins, cell);
                    uint owner = 0x7fffffff;
                    for (uint i = 0; i < nearby.length(); ++i)
                        if ((nearby[i].eligible || nearby[i].identity == input.item.identity) &&
                            nearby[i].normal == normal && contains(nearby[i].shape, cell) &&
                            nearby[i].identity <= owner) owner = nearby[i].identity;
                    bool draw = !solid && (owner == input.item.identity || owner == 0x7fffffff);
                    for (uint i = 0; i < axes.length(); ++i) {
                        editor::Vector direction = axes[i];
                        if (direction.dot(normal) != 0) continue;
                        editor::Vector neighbor = cell + direction;
                        uint neighbor_terrain = input.terrain_facts[fact++].solid_quarters;
                        bool neighbor_solid = neighbor_terrain == 65535;
                        if (!draw) continue;
                        terrain_frame_edges(result, input, cell, normal, direction, shape, nearby, mask, terrain,
                                            neighbor_terrain, eligible, type);
                        bool same = false, negative = false, positive = false;
                        for (uint j = 0; j < nearby.length(); ++j) {
                            Peer other = nearby[j];
                            if (!other.eligible && other.identity != input.item.identity) continue;
                            bool inside = contains(other.shape, neighbor);
                            if (other.type == type && inside && other.normal == normal) same = true;
                            if (contains(shape, neighbor)) {
                                if (contains(other.shape, cell) && other.normal == direction * -1) negative = true;
                                if (inside && other.normal == direction) positive = true;
                            }
                        }
                        if (!negative && !positive && same && neighbor_solid == solid) continue;
                        int direction_axis = direction.x != 0 ? 0 : direction.y != 0 ? 1 : 2;
                        int normal_axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
                        int tangent_axis = 3 - direction_axis - normal_axis;
                        double sign = coordinate(direction, direction_axis);
                        double boundary = sign > 0 ? coordinate(shape.exact_maximum, direction_axis)
                                                   : coordinate(shape.exact_minimum, direction_axis);
                        double direction_low = coordinate(cell, direction_axis);
                        if (boundary <= direction_low - 0.000001 ||
                            boundary >= direction_low + 1.000001) continue;
                        double tangent_low = max(coordinate(shape.exact_minimum, tangent_axis),
                                                 coordinate(cell, tangent_axis));
                        double tangent_high = min(coordinate(shape.exact_maximum, tangent_axis),
                                                  coordinate(cell, tangent_axis) + 1);
                        if (tangent_high <= tangent_low) continue;
                        double width = negative ? 0.84 : positive ? 1.16 : 1;
                        editor::Vector tangent = direction.cross(normal);
                        int axis = int(i % 3);
                        uint bright = eligible ? color((type == 0 ? 190 : 100) + 30 * axis,
                                                       (type == 0 ? 190 : 100) + 30 * axis,
                                                       (type == 0 ? 190 : 100) + 30 * axis)
                                               : color(190 + 30 * axis, 100 + 30 * axis, 100 + 30 * axis);
                        uint dark = eligible ? color((type == 0 ? 150 : 75) + 15 * axis,
                                                     (type == 0 ? 150 : 75) + 15 * axis,
                                                     (type == 0 ? 150 : 75) + 15 * axis)
                                             : color(150 + 15 * axis, 100 + 15 * axis, 100 + 15 * axis);
                        uint base = eligible ? (type == 0 ? 0xffffffff : 0x96969696) : 0xff6464ff;
                        double segment_low = tangent_low;
                        while (segment_low < tangent_high - 0.000001) {
                            double segment_high = !corner_cell && terrain == 0 ? tangent_high :
                                min(tangent_high, (floor(segment_low * 4 + 0.000001) + 1) * 0.25);
                            if (!corner_cell && terrain == 0)
                                for (uint peer = 0; peer < nearby.length(); ++peer) {
                                    if (!nearby[peer].eligible || nearby[peer].normal != normal ||
                                        nearby[peer].type != type ||
                                        coordinate(nearby[peer].shape.minimum, normal_axis) !=
                                            coordinate(shape.minimum, normal_axis)) continue;
                                    double low = coordinate(nearby[peer].shape.exact_minimum, tangent_axis);
                                    double high = coordinate(nearby[peer].shape.exact_maximum, tangent_axis);
                                    if (low > segment_low + 0.000001) segment_high = min(segment_high, low);
                                    if (high > segment_low + 0.000001) segment_high = min(segment_high, high);
                                }
                            if (terrain != 0) {
                                int first_axis = normal_axis == 0 ? 1 : 0;
                                int second_axis = normal_axis == 2 ? 1 : 2;
                                int edge_quarter = int(floor((boundary - direction_low) * 4 +
                                                             (sign > 0 ? -0.000001 : 0.000001)));
                                int tangent_quarter = int(floor(((segment_low + segment_high) * 0.5 -
                                                                 coordinate(cell, tangent_axis)) * 4));
                                int first = direction_axis == first_axis ? edge_quarter : tangent_quarter;
                                int second = direction_axis == second_axis ? edge_quarter : tangent_quarter;
                                if (first < 0 || first >= 4 || second < 0 || second >= 4 ||
                                    (mask & (1 << (first * 4 + second))) == 0) {
                                    segment_low = segment_high;
                                    continue;
                                }
                            }
                            int corner = corner_join_at(joins, direction_axis, boundary,
                                                        (segment_low + segment_high) * 0.5);
                            if (corner >= 0) {
                                if (input.item.identity < joins[corner].peer_identity)
                                    corner_frame(result, input.item.pose, joins[corner], segment_low, segment_high,
                                                 eligible, type);
                                segment_low = segment_high;
                                continue;
                            }
                            double half_tangent = (segment_high - segment_low) * 0.5;
                            editor::Vector center = cell + editor::Vector(0.5, 0.5, 0.5);
                            set_coordinate(center, direction_axis, boundary - sign * 0.5 * width);
                            set_coordinate(center, tangent_axis, (segment_low + segment_high) * 0.5);
                            editor::Vector a =
                                center + tangent * half_tangent + direction * (0.5 * width) - normal * 0.5;
                            editor::Vector b =
                                center + tangent * half_tangent + direction * (0.5 * width) - normal * 0.4;
                            editor::Vector c =
                                center + tangent * half_tangent + direction * (0.45 * width) - normal * 0.45;
                            editor::Vector d =
                                center - tangent * half_tangent + direction * (0.5 * width) - normal * 0.5;
                            editor::Vector e =
                                center - tangent * half_tangent + direction * (0.5 * width) - normal * 0.4;
                            editor::Vector f =
                                center - tangent * half_tangent + direction * (0.45 * width) - normal * 0.45;
                            clamp_frame_tangent(a, tangent_axis, segment_low, segment_high);
                            clamp_frame_tangent(b, tangent_axis, segment_low, segment_high);
                            clamp_frame_tangent(c, tangent_axis, segment_low, segment_high);
                            clamp_frame_tangent(d, tangent_axis, segment_low, segment_high);
                            clamp_frame_tangent(e, tangent_axis, segment_low, segment_high);
                            clamp_frame_tangent(f, tangent_axis, segment_low, segment_high);
                            miter_frame_tip(c, input, shape, nearby, joins, type, direction_axis, boundary,
                                            tangent_axis, (segment_low + segment_high) * 0.5, width);
                            miter_frame_tip(f, input, shape, nearby, joins, type, direction_axis, boundary,
                                            tangent_axis, (segment_low + segment_high) * 0.5, width);
                            move_corner_endpoint(a, joins, normal_axis, direction_axis, boundary);
                            move_corner_endpoint(b, joins, normal_axis, direction_axis, boundary);
                            move_corner_endpoint(c, joins, normal_axis, direction_axis, boundary);
                            move_corner_endpoint(d, joins, normal_axis, direction_axis, boundary);
                            move_corner_endpoint(e, joins, normal_axis, direction_axis, boundary);
                            move_corner_endpoint(f, joins, normal_axis, direction_axis, boundary);
                            quad(result, f, d, a, c, base, bright, bright, base, true);
                            quad(result, c, b, e, f, bright, dark, dark, bright, true);
                            quad(result, b, a, d, e, dark, bright, bright, dark, true);
                            segment_low = segment_high;
                        }
                    }
                    if (!draw) continue;
                    uint pane_color = type != 0 ? 0xffffffff :
                        color(58, 164, 240, handles_visible(input) ? 120 : 36);

                    uint first_pane_face = result.quads.length();
                    if (mask == 65535 && !partial && !corner_cell) {
                        editor::Vector center =
                            cell + editor::Vector(0.5, 0.5, 0.5) - normal * 0.45;
                        editor::Vector side = normal.cross(up);
                        editor::Vector a = center + up * 0.5 + side * 0.5;
                        editor::Vector b = center - up * 0.5 + side * 0.5;
                        editor::Vector c = center - up * 0.5 - side * 0.5;
                        editor::Vector d = center + up * 0.5 - side * 0.5;
                        quad(result, a, b, c, d, pane_color, pane_color, pane_color, pane_color,
                             false, type != 0);
                        quad(result, a, d, c, b, pane_color, pane_color, pane_color, pane_color,
                             false, type != 0, true);
                    } else {
                        int axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
                        editor::Vector first =
                            axis == 0 ? editor::Vector(0, 1, 0) : editor::Vector(1, 0, 0);
                        editor::Vector second =
                            axis == 2 ? editor::Vector(0, 1, 0) : editor::Vector(0, 0, 1);
                        uint remaining = mask;
                        for (int quarter_first = 0; quarter_first < 4; ++quarter_first)
                            for (int quarter_second = 0; quarter_second < 4; ++quarter_second) {
                                uint first_bit = 1 << (quarter_first * 4 + quarter_second);
                                if ((remaining & first_bit) == 0) continue;
                                int end_second = quarter_second + 1;
                                while (!corner_cell && end_second < 4 &&
                                       (remaining & (1 << (quarter_first * 4 + end_second))) != 0)
                                    ++end_second;
                                int end_first = quarter_first + 1;
                                while (!corner_cell && end_first < 4) {
                                    bool complete = true;
                                    for (int column = quarter_second; column < end_second; ++column)
                                        if ((remaining & (1 << (end_first * 4 + column))) == 0)
                                            complete = false;
                                    if (!complete) break;
                                    ++end_first;
                                }
                                for (int row = quarter_first; row < end_first; ++row)
                                    for (int column = quarter_second; column < end_second; ++column)
                                        remaining &= ~(1 << (row * 4 + column));
                                int first_axis = axis == 0 ? 1 : 0;
                                int second_axis = axis == 2 ? 1 : 2;
                                double first_low = coordinate(cell, first_axis) + quarter_first * 0.25;
                                double first_high = coordinate(cell, first_axis) + end_first * 0.25;
                                double second_low = coordinate(cell, second_axis) + quarter_second * 0.25;
                                double second_high = coordinate(cell, second_axis) + end_second * 0.25;
                                double first_middle = (first_low + first_high) * 0.5;
                                double second_middle = (second_low + second_high) * 0.5;
                                first_low = corner_pane_boundary(joins, first_axis, first_low, second_middle);
                                first_high = corner_pane_boundary(joins, first_axis, first_high, second_middle);
                                second_low = corner_pane_boundary(joins, second_axis, second_low, first_middle);
                                second_high = corner_pane_boundary(joins, second_axis, second_high, first_middle);
                                editor::Vector center =
                                    cell + editor::Vector(0.5, 0.5, 0.5) -
                                    normal * 0.45;
                                set_coordinate(center, first_axis, (first_low + first_high) * 0.5);
                                set_coordinate(center, second_axis, (second_low + second_high) * 0.5);
                                editor::Vector half_first = first * ((first_high - first_low) * 0.5);
                                editor::Vector half_second = second * ((second_high - second_low) * 0.5);
                                editor::Vector a = center + half_first + half_second;
                                editor::Vector b = center - half_first + half_second;
                                editor::Vector c = center - half_first - half_second;
                                editor::Vector d = center + half_first - half_second;
                                double texture_u_min = first_low - coordinate(cell, first_axis);
                                double texture_u_max = first_high - coordinate(cell, first_axis);
                                double texture_v_min = second_low - coordinate(cell, second_axis);
                                double texture_v_max = second_high - coordinate(cell, second_axis);
                                quad(result, a, b, c, d, pane_color, pane_color, pane_color, pane_color,
                                     false, type != 0, false,
                                     texture_u_min, texture_u_max, texture_v_min, texture_v_max);
                                quad(result, a, d, c, b, pane_color, pane_color, pane_color, pane_color,
                                     false, type != 0, true,
                                     texture_u_min, texture_u_max, texture_v_min, texture_v_max);
                                if (type != 0 && corner_cell) {
                                    editor::Vector texture_origin = cell + editor::Vector(0.5, 0.5, 0.5);
                                    editor::Vector side = normal.cross(up);
                                    for (uint face = result.quads.length() - 2; face < result.quads.length(); ++face)
                                        for (uint vertex = 0; vertex < 4; ++vertex) {
                                            editor::Vector offset = result.quads[face].vertices[vertex] - texture_origin;
                                            result.quads[face].texture_coordinates[vertex] =
                                                editor::Vector(0.5 - offset.dot(up), 0.5 - offset.dot(side), 0);
                                        }
                                }
                            }
                    }
                    if (type == 0)
                        for (uint face = first_pane_face; face < result.quads.length(); ++face) {
                            result.quads[face].view_shaded = true;
                            result.quads[face].view_normal = normal;
                            result.quads[face].view_min_brightness = 0.75;
                        }
                }
        anchor_guides(result, input, type);
        return result;
    }

    editor::ScenePlan scene_pick(const PresentationInput &in input) {
        editor::ScenePlan result = scene(input);
        for (int index = int(result.quads.length()) - 1; index >= 0; --index)
            if (!result.quads[index].depth_write) result.quads.removeAt(index);
        return result;
    }
}
