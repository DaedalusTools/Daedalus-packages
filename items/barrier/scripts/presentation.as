namespace math {
    import double degrees_per_radian() from "math";
}

namespace barrier {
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

    void quarter_frame_edge(editor::ScenePlan &inout result, const editor::Vector &in edge,
                            const editor::Vector &in tangent, const editor::Vector &in normal,
                            const editor::Vector &in inward, double half_length,
                            bool eligible, int type) {
        uint bright = eligible ? color((type == 0 ? 220 : 130), (type == 0 ? 220 : 130),
                                       (type == 0 ? 220 : 130))
                               : color(220, 130, 130);
        uint dark = eligible ? color((type == 0 ? 165 : 90), (type == 0 ? 165 : 90),
                                     (type == 0 ? 165 : 90))
                             : color(165, 115, 115);
        editor::Vector a = edge + tangent * half_length - normal * 0.5;
        editor::Vector b = edge + tangent * half_length - normal * 0.4;
        editor::Vector c = edge + tangent * half_length + inward * 0.05 - normal * 0.45;
        editor::Vector d = edge - tangent * half_length - normal * 0.5;
        editor::Vector e = edge - tangent * half_length - normal * 0.4;
        editor::Vector f = edge - tangent * half_length + inward * 0.05 - normal * 0.45;
        quad(result, f, d, a, c, bright, bright, bright, bright, true);
        quad(result, c, b, e, f, bright, dark, dark, bright, true);
        quad(result, b, a, d, e, dark, bright, bright, dark, true);
    }

    editor::Vector frame_point(const editor::Pose &in pose, int first, int second,
                               double first_position, double second_position) {
        editor::Vector result = pose.cell + editor::Vector(0.5, 0.5, 0.5) + pose.forward * 0.03;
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
                                input.item.pose.forward * 0.45;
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
                         editor::Vector(0.5, 0.5, 0.5) - normal * 0.45;
        result.models.insertLast(model);
        if (input.terrain_facts.length() == 0) return result;
        Bounds shape = bounds(input.item, input.related, input.chamber_origin, input.chamber_size);
        array<Peer> nearby = peers(input, shape);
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
                    uint mask = pane_quarter_mask(shape, cell, normal) &
                                ~input.terrain_facts[fact++].solid_quarters;
                    bool solid = mask == 0;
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
                        bool neighbor_solid = input.terrain_facts[fact++].solid_quarters == 65535;
                        if (!draw) continue;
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
                        double half_tangent = (tangent_high - tangent_low) * 0.5;
                        editor::Vector center = cell + editor::Vector(0.5, 0.5, 0.5) + normal * 0.03;
                        set_coordinate(center, direction_axis, boundary - sign * 0.5 * width);
                        set_coordinate(center, tangent_axis, (tangent_low + tangent_high) * 0.5);
                        editor::Vector a =
                            center + tangent * half_tangent + direction * (0.5 * width) - normal * 0.5;
                        editor::Vector b =
                            center + tangent * half_tangent + direction * (0.5 * width) - normal * 0.4;
                        editor::Vector c =
                            center + tangent * half_tangent + direction * (0.45 * width) - normal * 0.47;
                        editor::Vector d =
                            center - tangent * half_tangent + direction * (0.5 * width) - normal * 0.5;
                        editor::Vector e =
                            center - tangent * half_tangent + direction * (0.5 * width) - normal * 0.4;
                        editor::Vector f =
                            center - tangent * half_tangent + direction * (0.45 * width) - normal * 0.47;
                        clamp_frame_tangent(a, tangent_axis, tangent_low, tangent_high);
                        clamp_frame_tangent(b, tangent_axis, tangent_low, tangent_high);
                        clamp_frame_tangent(c, tangent_axis, tangent_low, tangent_high);
                        clamp_frame_tangent(d, tangent_axis, tangent_low, tangent_high);
                        clamp_frame_tangent(e, tangent_axis, tangent_low, tangent_high);
                        clamp_frame_tangent(f, tangent_axis, tangent_low, tangent_high);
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
                        quad(result, f, d, a, c, base, bright, bright, base, true);
                        quad(result, c, b, e, f, bright, dark, dark, bright, true);
                        quad(result, b, a, d, e, dark, bright, bright, dark, true);
                    }
                    if (!draw) continue;
                    uint pane_color = type != 0 ? 0xffffffff :
                        color(58, 164, 240, handles_visible(input) ? 120 : 36);

                    uint first_pane_face = result.quads.length();
                    if (mask == 65535 && !partial) {
                        editor::Vector center =
                            cell + editor::Vector(0.5, 0.5, 0.5) - normal * 0.42;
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
                                while (end_second < 4 &&
                                       (remaining & (1 << (quarter_first * 4 + end_second))) != 0)
                                    ++end_second;
                                int end_first = quarter_first + 1;
                                while (end_first < 4) {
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
                                editor::Vector center =
                                    cell + editor::Vector(0.5, 0.5, 0.5) -
                                    normal * 0.42;
                                set_coordinate(center, first_axis, (first_low + first_high) * 0.5);
                                set_coordinate(center, second_axis, (second_low + second_high) * 0.5);
                                editor::Vector half_first = first * ((first_high - first_low) * 0.5);
                                editor::Vector half_second = second * ((second_high - second_low) * 0.5);
                                editor::Vector a = center + half_first + half_second;
                                editor::Vector b = center - half_first + half_second;
                                editor::Vector c = center - half_first - half_second;
                                editor::Vector d = center + half_first - half_second;
                                double texture_u_min = quarter_first * 0.25;
                                double texture_u_max = end_first * 0.25;
                                double texture_v_min = quarter_second * 0.25;
                                double texture_v_max = end_second * 0.25;
                                quad(result, a, b, c, d, pane_color, pane_color, pane_color, pane_color,
                                     false, type != 0, false,
                                     texture_u_min, texture_u_max, texture_v_min, texture_v_max);
                                quad(result, a, d, c, b, pane_color, pane_color, pane_color, pane_color,
                                     false, type != 0, true,
                                     texture_u_min, texture_u_max, texture_v_min, texture_v_max);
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
