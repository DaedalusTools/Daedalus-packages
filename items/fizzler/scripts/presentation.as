namespace math {
    import double degrees_per_radian() from "math";
}

namespace fizzler {
    editor::OccupancyInput scene_occupancy_input(const editor::ModelInput &in input) {
        editor::OccupancyInput request;
        request.item = input.item;
        request.related = input.related;
        request.grid_units = input.grid_units;
        request.walks = input.walks;
        request.column_hits = input.column_hits;
        return request;
    }

    editor::SurfaceWalkQueries scene_walk_queries(const editor::ModelInput &in input) {
        if (input.item.child == "extent") return editor::SurfaceWalkQueries();
        return occupancy_walk_queries(scene_occupancy_input(input));
    }

    editor::ColumnRayQueries scene_column_queries(const editor::ModelInput &in input) {
        if (input.item.child != "extent") {
            editor::ColumnRayQueries result = occupancy_column_queries(scene_occupancy_input(input));
            editor::ColumnRay center;
            center.start = input.item.pose.cell;
            center.direction = input.item.pose.normal;
            center.columns = field_columns(input.item, input.grid_units);
            result.rays.insertLast(center);
            return result;
        }
        editor::ColumnRayQueries result;
        editor::Item owner = extent_owner(input.related);
        if (owner.identity == 0) return result;
        editor::ColumnRay ray;
        ray.start = owner.pose.cell;
        ray.direction = owner.pose.normal;
        ray.columns = field_columns(owner, input.grid_units);
        result.rays.insertLast(ray);
        return result;
    }

    uint scene_color(const editor::ModelInput &in input, uint color) {
        if (input.item.property("HazardType", "fizzler") == "fizzler" && input.item.has_preview_color)
            return (color & 0xff000000) | (input.item.preview_color & 0x00ffffff);
        return color;
    }

    editor::Vector model_angles(const editor::Vector &in forward, const editor::Vector &in up) {
        editor::Vector left = up.cross(forward);
        double horizontal = math::horizontal_length(forward);
        double degrees = math::degrees_per_radian();
        return editor::Vector(atan2(-forward.z, horizontal) * degrees,
                              (horizontal <= 0.001 ? atan2(-left.x, left.y) : atan2(forward.y, forward.x)) * degrees,
                              horizontal <= 0.001 ? 0 :
                                  atan2(left.z, left.y * forward.x - left.x * forward.y) * degrees);
    }

    void quad(editor::ScenePlan &inout result, const editor::Vector &in a, const editor::Vector &in b,
              const editor::Vector &in c, const editor::Vector &in d, uint first, uint second) {
        editor::SceneQuad face;
        face.vertices = {a, b, c, d};
        face.colors = {first, first, second, second};
        result.quads.insertLast(face);
        // The item renderer culls back faces, so submit the opposite winding too.
        editor::SceneQuad reverse_face;
        reverse_face.vertices = {d, c, b, a};
        reverse_face.colors = {second, second, first, first};
        result.quads.insertLast(reverse_face);
    }

    void guide(editor::ScenePlan &inout result, const editor::Vector &in first, const editor::Vector &in last,
               uint color, double width, bool always_depth = false) {
        editor::Guide line(first, last, color);
        line.width = width;
        line.always_depth = always_depth;
        result.guides.insertLast(line);
    }

    editor::Vector extent_center(const editor::Item &in owner, const editor::Item &in extent,
                                 const editor::Vector &in end, double clear) {
        editor::Vector tangent = extent.pose.forward;
        return (owner.pose.cell + end) * 0.5 +
               tangent * (extent.pose.cell - owner.pose.cell).dot(tangent) + owner.pose.normal * (clear * 0.5);
    }

    bool selected(const editor::ModelInput &in input, const editor::Item &in item) {
        return item.identity != 0 && (input.selected == item.identity || item.handle_state == 2);
    }

    void center_guide(const editor::ModelInput &in input, editor::ScenePlan &inout result,
                      const editor::Item &in first, const editor::Item &in second, bool soft) {
        editor::ColumnRayResult ray = input.column_hits[input.column_hits.length() - 1];
        editor::Vector offset = editor::Vector(0.5, 0.5, 0.5) + input.item.pose.offset;
        editor::Vector start = extent_center(input.item, first, ray.end, ray.clear) + offset + first.pose.forward * 0.3;
        editor::Vector end = extent_center(input.item, second, ray.end, ray.clear) + offset + second.pose.forward * 0.3;
        bool deadly = input.item.property("HazardType", "fizzler") != "fizzler";
        if (soft)
            guide(result, start, end, scene_color(input, deadly ? 0x46b3b8e9 : 0x46ead8b2), 2, true);
        else {
            guide(result, start, end, scene_color(input, deadly ? 0x73626fec : 0x73edbe61), 4, true);
            guide(result, start, end, scene_color(input, deadly ? 0xe1e7e7fd : 0xe1f6efe0), 1, true);
        }
    }

    void extent_scene(const editor::ModelInput &in input, editor::ScenePlan &inout result) {
        editor::Item owner = extent_owner(input.related);
        editor::Item first = extent_in_slot(input.partner_related, 0), second = extent_in_slot(input.partner_related, 1);
        if (owner.identity == 0 || first.identity == 0 || second.identity == 0 || input.column_hits.length() == 0)
            return;
        if (!selected(input, owner) && !selected(input, first) && !selected(input, second)) return;
        editor::Vector center = extent_center(owner, input.item, input.column_hits[0].end, input.column_hits[0].clear);
        editor::Model model;
        model.has_position = true;
        model.position = center + editor::Vector(0.5, 0.5, 0.5) + owner.pose.offset -
                         input.item.pose.forward * 0.5 + input.item.pose.normal * 0.16;
        model.absolute_angles = true;
        model.angles = model_angles(input.item.pose.forward * -1, input.item.pose.normal);
        model.extent = true;
        uint alpha = (input.modes & 4) != 0 ? (selected(input, input.item) ? 155 : 100) :
                                                (selected(input, input.item) ? 255 : 155);
        model.color = (alpha << 24) | 0x00ffffff;
        model.overlay_alpha = (selected(input, input.item) ? 155.0 : 100.0) / 255;
        result.models.insertLast(model);
    }

    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        if (input.item.child == "extent") {
            extent_scene(input, result);
            return result;
        }
        editor::Model primary;
        result.models.insertLast(primary);
        if ((input.modes & 8) == 0) return result;
        editor::Item first_extent = extent_in_slot(input.related, 0), second_extent = extent_in_slot(input.related, 1);
        bool complete = first_extent.identity != 0 && second_extent.identity != 0;
        bool is_selected = complete && (selected(input, input.item) || selected(input, first_extent) ||
                                        selected(input, second_extent));
        bool soft = (input.modes & 4) != 0;
        if (soft && !is_selected) return result;
        editor::OccupancyInput request = scene_occupancy_input(input);
        array<editor::Vector> rows = row_cells(request);
        if (input.column_hits.length() != rows.length() * 2 + 1) return result;
        editor::Vector normal = input.item.pose.normal, tangent = input.item.pose.forward;
        editor::Vector offset = input.item.pose.offset, center_offset = editor::Vector(0.5, 0.5, 0.5) + offset;
        editor::Vector raw_cross = tangent.cross(normal), raw = input.item.pose.cell;
        bool deadly = input.item.property("HazardType", "fizzler") != "fizzler";
        bool enabled = input.item.property("StartEnabled", input.item.enabled() ? "1" : "0") != "0";
        bool highlighted = input.is_hovered || is_selected;
        uint fill = scene_color(input, deadly ? 0x182060ff : 0x18f0a43a);
        uint fine = scene_color(input, deadly ? 0x3c2040ff : 0x3cfff0c1);
        uint broad = scene_color(input, deadly ? 0x1e8b66ff : 0x1e8b663b);
        uint disabled = scene_color(input, deadly ? (highlighted ? 0xf0ac9cff : 0x80ae93ff) :
                                                         (highlighted ? 0xf0ac9c8e : 0x80ae9384));
        uint stripe = scene_color(input, (soft ? 0x17000000 : 0x4b000000) | (deadly ? 0x004040ff : 0x00f0a43a));
        editor::Vector side = (raw * 2).dot(raw_cross) < 1 ? raw_cross * -1 : raw_cross;
        if (soft && is_selected) center_guide(input, result, first_extent, second_extent, true);
        if (enabled) {
            editor::Vector anchor = raw + center_offset;
            uint near_color = scene_color(input, deadly ? 0x000000ff : 0x00cc8d3a);
            uint far_color = scene_color(input, deadly ? 0xb40000ff : 0xb4cc8d3a);
            quad(result, anchor + (side * -1 + normal) * 0.45, anchor + (side + normal) * 0.45,
                 anchor + (side - normal) * 0.45, anchor + (side * -1 - normal) * 0.45, near_color, far_color);
        }
        for (uint row = 0; row < rows.length(); ++row) {
            editor::Vector first = rows[row] == raw ? raw : input.column_hits[row * 2].end;
            editor::Vector last = input.column_hits[row * 2 + 1].end;
            double near_clear = rows[row] == raw ? 0 : input.column_hits[row * 2].clear;
            double far_clear = input.column_hits[row * 2 + 1].clear;
            editor::Vector start = first + center_offset - normal * (0.48 + near_clear);
            editor::Vector end = last + center_offset + normal * (0.48 + far_clear);
            if (is_selected) {
                editor::Vector outward = (first + raw).dot(raw_cross) < 1 ? raw_cross : raw_cross * -1;
                for (int edge = 0; edge < 2; ++edge) {
                    if (rows.length() != 1 && ((row != 0 && edge == 0) ||
                                               (row != rows.length() - 1 && edge == 1)))
                        continue;
                    side = outward * (edge == 0 ? 1 : -1);
                    editor::Vector outer = side * 0.45, inner = outer * 0.75;
                    quad(result, start + outer, start + inner, end + inner, end + outer, stripe, stripe);
                }
            }
            editor::Vector edge = side * 0.45;
            editor::Vector a = start + edge, b = start - edge, c = end - edge, d = end + edge;
            if (enabled) {
                quad(result, a, b, c, d, fill, fill);
                guide(result, a, d, fine, 1); guide(result, b, c, fine, 1);
                guide(result, a, d, broad, 5); guide(result, b, c, broad, 5);
            } else {
                guide(result, a, d, disabled, 2); guide(result, b, c, disabled, 2);
            }
            if (!soft) {
                editor::Model endpoint;
                endpoint.has_position = true;
                editor::Vector emitter_offset = normal * 0.5;
                endpoint.position = last + center_offset + normal * (0.5 + far_clear) - emitter_offset;
                endpoint.absolute_angles = true;
                endpoint.angles = model_angles(tangent, normal * -1);
                endpoint.color = 0x64ffffff;
                result.models.insertLast(endpoint);
                if (first != raw) {
                    endpoint.position = first + center_offset - normal * (0.5 + near_clear) + emitter_offset;
                    endpoint.angles = input.item.angles;
                    result.models.insertLast(endpoint);
                }
            }
        }
        if (is_selected) center_guide(input, result, first_extent, second_extent, false);
        return result;
    }
}
