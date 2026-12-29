namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) from "math";
    import double horizontal_length(const editor::Vector &in value) from "math";
    import double vector_length(const editor::Vector &in value) from "math";
    import double degrees_per_radian() from "math";
    import editor::Vector minimum(const editor::Vector &in first, const editor::Vector &in second) from "math";
    import editor::Vector maximum(const editor::Vector &in first, const editor::Vector &in second) from "math";
    import editor::Vector frame_angles(const editor::Vector &in forward, const editor::Vector &in normal) from "math";
    import double radians_per_degree() from "math";
}

namespace panel {
    enum PanelFinalTileConstants {
        PANEL_QUARTERS = 4,
        PANEL_TILE_PROBES = 16,
        PANEL_QUARTER_UNITS = 32,
        PANEL_HALF_QUARTER_UNITS = 16,
        PANEL_HALF_TILE_UNITS = 64,
        PANEL_FLAT_SURFACE_OFFSET_UNITS = 8,
        PANEL_POCKET_BACK_HALF_UNITS = 60,
        PANEL_POCKET_BACK_DEPTH_UNITS = 128,
        PANEL_MOVING_SOLID_BACK_DEPTH_UNITS = 136,
        PANEL_POCKET_LINER_EXPOSURE_UNITS = 2,
        PANEL_FINAL_TILE_NORMAL = 1,
        PANEL_FINAL_TILE_BACKING = 2,
        PANEL_FINAL_TILE_EDGE = 3
    }

    class PanelTileRectangle {
        int minimum_u, minimum_v, maximum_u, maximum_v;
        string tile_size, kind;
    }

    class PanelResolvedTile {
        editor::Vector position;
        string kind;
    }

    double panel_component(const editor::Vector &in value, int axis) {
        return axis == 0 ? value.x : axis == 1 ? value.y : value.z;
    }

    void panel_set_component(editor::Vector &inout value, int axis, double coordinate) {
        if (axis == 0) value.x = coordinate;
        else if (axis == 1) value.y = coordinate;
        else value.z = coordinate;
    }

    editor::Vector panel_local_vector(const editor::Item &in item, const editor::Vector &in local) {
        return math::rotate_local(local, item.pose);
    }

    editor::Vector panel_unphased_position(const editor::FinalTileInput &in input,
                                           const editor::Vector &in local) {
        return input.origin + panel_local_vector(input.item, local);
    }

    editor::Vector panel_final_position(const editor::FinalTileInput &in input,
                                         const editor::Vector &in local) {
        return panel_unphased_position(input, local) +
               editor::Vector(input.item.pose.phase_x * PANEL_QUARTER_UNITS,
                              input.item.pose.phase_y * PANEL_QUARTER_UNITS,
                              input.item.pose.phase_z * PANEL_QUARTER_UNITS);
    }

    editor::Vector panel_phase_vector(const editor::Item &in item) {
        return editor::Vector(item.pose.phase_x * PANEL_QUARTER_UNITS,
                              item.pose.phase_y * PANEL_QUARTER_UNITS,
                              item.pose.phase_z * PANEL_QUARTER_UNITS);
    }

    editor::Vector panel_world_normal(const editor::Item &in item, const editor::Vector &in local) {
        return panel_local_vector(item, local);
    }

    editor::Vector panel_inverse_angles(const editor::Vector &in axis, double degrees) {
        editor::Vector facing = panel_rotate_vector(editor::Vector(1, 0, 0), axis, -degrees);
        editor::Vector lateral = panel_rotate_vector(editor::Vector(0, 1, 0), axis, -degrees);
        editor::Vector normal = panel_rotate_vector(editor::Vector(0, 0, 1), axis, -degrees);
        double horizontal = math::horizontal_length(facing);
        double factor = math::degrees_per_radian();
        double pitch = atan2(-facing.z, horizontal) * factor;
        double yaw = horizontal > 0.00000001 ? atan2(facing.y, facing.x) * factor :
                                               atan2(-lateral.x, lateral.y) * factor;
        double roll = horizontal > 0.00000001 ? atan2(lateral.z, normal.z) * factor : 0;
        return editor::Vector(pitch, yaw, roll);
    }

    editor::Region panel_pocket_cutout(const editor::FinalTileInput &in input, int back_depth, int half_extent) {
        editor::Region result;
        const int depth = back_depth + PANEL_POCKET_LINER_EXPOSURE_UNITS;
        result.minimum = editor::Vector(1000000000, 1000000000, 1000000000);
        result.maximum = editor::Vector(-1000000000, -1000000000, -1000000000);
        for (int corner = 0; corner < 8; ++corner) {
            editor::Vector local(
                (corner & 1) != 0 ? half_extent : -half_extent,
                (corner & 2) != 0 ? half_extent : -half_extent,
                (corner & 4) != 0 ? -PANEL_HALF_TILE_UNITS : -depth);
            editor::Vector point = input.origin + panel_local_vector(input.item, local);
            result.minimum = math::minimum(result.minimum, point);
            result.maximum = math::maximum(result.maximum, point);
        }
        return result;
    }

    editor::Vector panel_box_point(const editor::FinalTileInput &in input, const editor::Vector &in local) {
        return input.origin + panel_local_vector(input.item, local);
    }

    editor::FinalTileBrushSide panel_box_side(const editor::FinalTileInput &in input,
                                              const editor::Vector &in first,
                                              const editor::Vector &in second,
                                              const editor::Vector &in third,
                                              const editor::Vector &in u_direction,
                                              const editor::Vector &in v_direction) {
        editor::FinalTileBrushSide side;
        side.plane_points = {
            panel_box_point(input, first), panel_box_point(input, second), panel_box_point(input, third)
        };
        side.material = panel_fixed_material(resource::material_name("panel:backpanels"));
        side.u_axis.direction = panel_local_vector(input.item, u_direction);
        side.u_axis.offset = 0;
        side.u_axis.scale = 0.234375;
        side.v_axis.direction = panel_local_vector(input.item, v_direction);
        side.v_axis.offset = 0;
        side.v_axis.scale = 0.234375;
        side.rotation = 0;
        side.lightmap_scale = 16;
        side.smoothing_groups = 0;
        return side;
    }

    editor::FinalTileBrush panel_box_brush(const editor::FinalTileInput &in input,
                                           const editor::Vector &in minimum,
                                           const editor::Vector &in maximum) {
        editor::FinalTileBrush brush;
        brush.destination = editor::FINAL_TILE_WORLD_BRUSH;
        brush.entity_target = "";
        brush.collision_contents = 1;
        brush.sides.insertLast(panel_box_side(input,
            editor::Vector(minimum.x, minimum.y, minimum.z),
            editor::Vector(minimum.x, maximum.y, minimum.z),
            editor::Vector(minimum.x, minimum.y, maximum.z),
            editor::Vector(0, 0, 1), editor::Vector(0, 1, 0)));
        brush.sides.insertLast(panel_box_side(input,
            editor::Vector(maximum.x, minimum.y, minimum.z),
            editor::Vector(maximum.x, minimum.y, maximum.z),
            editor::Vector(maximum.x, maximum.y, minimum.z),
            editor::Vector(0, 1, 0), editor::Vector(0, 0, 1)));
        brush.sides.insertLast(panel_box_side(input,
            editor::Vector(minimum.x, minimum.y, minimum.z),
            editor::Vector(minimum.x, minimum.y, maximum.z),
            editor::Vector(maximum.x, minimum.y, minimum.z),
            editor::Vector(1, 0, 0), editor::Vector(0, 0, 1)));
        brush.sides.insertLast(panel_box_side(input,
            editor::Vector(minimum.x, maximum.y, minimum.z),
            editor::Vector(maximum.x, maximum.y, minimum.z),
            editor::Vector(minimum.x, maximum.y, maximum.z),
            editor::Vector(0, 0, 1), editor::Vector(1, 0, 0)));
        brush.sides.insertLast(panel_box_side(input,
            editor::Vector(minimum.x, minimum.y, minimum.z),
            editor::Vector(maximum.x, minimum.y, minimum.z),
            editor::Vector(minimum.x, maximum.y, minimum.z),
            editor::Vector(0, 1, 0), editor::Vector(1, 0, 0)));
        brush.sides.insertLast(panel_box_side(input,
            editor::Vector(minimum.x, minimum.y, maximum.z),
            editor::Vector(minimum.x, maximum.y, maximum.z),
            editor::Vector(maximum.x, minimum.y, maximum.z),
            editor::Vector(1, 0, 0), editor::Vector(0, 1, 0)));
        return brush;
    }

    void panel_append_pocket(const editor::FinalTileInput &in input, int back_depth,
                             editor::FinalTileGeometryEdit &inout geometry,
                             editor::FinalTileEdits &inout result) {
        const int half_extent = PANEL_HALF_TILE_UNITS;
        const int pocket_half_extent = PANEL_POCKET_BACK_HALF_UNITS;
        const int collar_width = half_extent - pocket_half_extent;
        const int outside = half_extent + collar_width;
        const int back = -back_depth;
        const int front = -PANEL_HALF_TILE_UNITS;
        for (int axis = 0; axis < 2; ++axis)
            for (int sign = -1; sign <= 1; sign += 2) {
                editor::Vector minimum(-outside, -outside, back);
                editor::Vector maximum(outside, outside, front);
                panel_set_component(minimum, axis, sign > 0 ? half_extent : -outside);
                panel_set_component(maximum, axis, sign > 0 ? outside : -half_extent);
                geometry.added_brushes.insertLast(panel_box_brush(input, minimum, maximum));

                minimum = editor::Vector(-outside, -outside, back - collar_width);
                maximum = editor::Vector(outside, outside, back);
                panel_set_component(minimum, axis, sign > 0 ? pocket_half_extent : -outside);
                panel_set_component(maximum, axis, sign > 0 ? outside : -pocket_half_extent);
                geometry.added_brushes.insertLast(panel_box_brush(input, minimum, maximum));
            }
        // Expose the liner and authored cap without making them coplanar with the remaining terrain.
        result.cutouts.insertLast(panel_pocket_cutout(input, back_depth,
                                                     half_extent + PANEL_POCKET_LINER_EXPOSURE_UNITS));
    }

    void panel_append_flip_pocket(const editor::FinalTileInput &in input,
                                  editor::FinalTileGeometryEdit &inout geometry,
                                  editor::FinalTileEdits &inout result) {
        const int extent = PANEL_HALF_TILE_UNITS;
        const int back = -PANEL_POCKET_BACK_DEPTH_UNITS;
        const int seal_depth = extent - PANEL_POCKET_BACK_HALF_UNITS;
        // The instance supplies the visible frame. Keep the liner behind it and inside the tile.
        for (int axis = 0; axis < 2; ++axis)
            for (int sign = -1; sign <= 1; sign += 2) {
                int span = axis == 0 ? extent : extent - 1;
                editor::Vector minimum(-span, -span, back);
                editor::Vector maximum(span, span, -extent - 2);
                panel_set_component(minimum, axis, sign > 0 ? extent - 1 : -extent);
                panel_set_component(maximum, axis, sign > 0 ? extent : -extent + 1);
                geometry.added_brushes.insertLast(panel_box_brush(input, minimum, maximum));

                span = axis == 0 ? extent : PANEL_POCKET_BACK_HALF_UNITS;
                minimum = editor::Vector(-span, -span, back - seal_depth);
                maximum = editor::Vector(span, span, back);
                panel_set_component(minimum, axis, sign > 0 ? PANEL_POCKET_BACK_HALF_UNITS : -extent);
                panel_set_component(maximum, axis, sign > 0 ? extent : -PANEL_POCKET_BACK_HALF_UNITS);
                geometry.added_brushes.insertLast(panel_box_brush(input, minimum, maximum));
            }
        result.cutouts.insertLast(panel_pocket_cutout(input, PANEL_POCKET_BACK_DEPTH_UNITS, extent));
    }

    editor::FinalTileEdits panel_finish_glass_backing(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (input.item.property("ConnectionCount", "0") == "0" &&
            input.item.property("StartDeployed", "1") == "0")
            return result;
        editor::FinalTileGeometryEdit geometry;
        panel_append_pocket(input, PANEL_POCKET_BACK_DEPTH_UNITS, geometry, result);
        result.geometry_edits.insertLast(geometry);
        return result;
    }

    int panel_normal_axis(const editor::Vector &in normal) {
        return normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
    }

    int panel_u_axis(int normal_axis) {
        return normal_axis == 0 ? 1 : 0;
    }

    int panel_v_axis(int normal_axis) {
        return normal_axis == 2 ? 1 : 2;
    }

    string panel_final_tile_kind(const editor::FinalTileFact &in tile) {
        if (!tile.presence_is_resolved || !tile.has_source_tile_entry)
            return "";
        if (tile.kind == "white" || tile.kind == "black" || tile.kind == "white_4x4" ||
            tile.kind == "black_4x4" || tile.kind == "nodraw" || tile.kind == "void")
            return tile.kind;
        return "";
    }

    string panel_flip_back_kind(const string &in kind, bool black_back) {
        if (kind == "white") return "black";
        if (kind == "white_4x4") return "black_4x4";
        if (kind == "black") return black_back ? "black" : "white";
        if (kind == "black_4x4") return black_back ? "black_4x4" : "white_4x4";
        return kind;
    }

    editor::FinalTileBrushTileKind panel_tile_surface_kind(const string &in kind) {
        if (kind == "white") return editor::FINAL_TILE_WHITE;
        if (kind == "black") return editor::FINAL_TILE_BLACK;
        if (kind == "white_4x4") return editor::FINAL_TILE_WHITE_4X4;
        if (kind == "black_4x4") return editor::FINAL_TILE_BLACK_4X4;
        if (kind == "white_goo_side") return editor::FINAL_TILE_WHITE_GOO_SIDE;
        if (kind == "black_goo_side") return editor::FINAL_TILE_BLACK_GOO_SIDE;
        if (kind == "unclassified") return editor::FINAL_TILE_UNCLASSIFIED;
        if (kind == "nodraw") return editor::FINAL_TILE_NODRAW;
        return editor::FINAL_TILE_NO_TILE;
    }

    bool panel_is_white_tile(const string &in kind) {
        return kind == "white" || kind == "white_4x4";
    }

    bool panel_is_editable_tile(const string &in kind) {
        return kind == "white" || kind == "black" || kind == "white_4x4" ||
               kind == "black_4x4";
    }

    void panel_try_tile_rectangle(array<string> &inout kinds, int minimum_u, int minimum_v,
                                  int maximum_u, int maximum_v, const string &in tile_size,
                                  array<PanelTileRectangle> &inout rectangles) {
        string kind = kinds[minimum_u * PANEL_QUARTERS + minimum_v];
        if (kind == "void") return;
        for (int u = minimum_u; u < maximum_u; ++u)
            for (int v = minimum_v; v < maximum_v; ++v)
                if (kinds[u * PANEL_QUARTERS + v] != kind)
                    return;
        for (int u = minimum_u; u < maximum_u; ++u)
            for (int v = minimum_v; v < maximum_v; ++v)
                kinds[u * PANEL_QUARTERS + v] = "void";
        PanelTileRectangle rectangle;
        rectangle.minimum_u = minimum_u;
        rectangle.minimum_v = minimum_v;
        rectangle.maximum_u = maximum_u;
        rectangle.maximum_v = maximum_v;
        rectangle.kind = kind;
        rectangle.tile_size = kind == "white_4x4" || kind == "black_4x4" ? "4x4" : tile_size;
        rectangles.insertLast(rectangle);
    }

    bool panel_rectangle_before(const PanelTileRectangle &in first, const PanelTileRectangle &in second) {
        if (first.minimum_u != second.minimum_u) return first.minimum_u < second.minimum_u;
        if (first.minimum_v != second.minimum_v) return first.minimum_v < second.minimum_v;
        if (first.maximum_u != second.maximum_u) return first.maximum_u > second.maximum_u;
        return first.maximum_v > second.maximum_v;
    }

    void panel_add_strip_candidate(const array<string> &in kinds, int minimum_u, int minimum_v,
                                   int maximum_u, int maximum_v, array<PanelTileRectangle> &inout rectangles) {
        string kind = kinds[minimum_u * PANEL_QUARTERS + minimum_v];
        if (kind == "void") return;
        for (int u = minimum_u; u < maximum_u; ++u)
            for (int v = minimum_v; v < maximum_v; ++v)
                if (kinds[u * PANEL_QUARTERS + v] != kind)
                    return;
        PanelTileRectangle rectangle;
        rectangle.minimum_u = minimum_u;
        rectangle.minimum_v = minimum_v;
        rectangle.maximum_u = maximum_u;
        rectangle.maximum_v = maximum_v;
        rectangle.kind = kind;
        rectangle.tile_size = "4x4";
        rectangles.insertLast(rectangle);
    }

    array<PanelTileRectangle> panel_tile_rectangles(array<string> kinds, bool is_wall) {
        array<PanelTileRectangle> rectangles;
        panel_try_tile_rectangle(kinds, 0, 0, 4, 4, "1x1", rectangles);
        if (is_wall) {
            array<int> wall_bounds = {0, 0, 4, 4, 0, 0, 2, 4, 2, 0, 4, 4, 1, 0, 3, 4};
            for (uint index = 0; index < wall_bounds.length(); index += 4)
                panel_try_tile_rectangle(kinds, wall_bounds[index], wall_bounds[index + 1],
                                         wall_bounds[index + 2], wall_bounds[index + 3], "2x1", rectangles);
        }
        array<int> double_bounds = {
            0, 0, 2, 4, 0, 0, 4, 2, 0, 2, 4, 4, 2, 0, 4, 4,
            1, 0, 3, 4, 0, 1, 4, 3, 0, 0, 2, 2, 2, 0, 4, 2,
            0, 2, 2, 4, 2, 2, 4, 4, 0, 1, 4, 3, 1, 1, 3, 3,
            1, 0, 3, 2, 1, 2, 3, 4, 0, 1, 2, 3, 2, 1, 4, 3
        };
        for (uint index = 0; index < double_bounds.length(); index += 4)
            panel_try_tile_rectangle(kinds, double_bounds[index], double_bounds[index + 1],
                                     double_bounds[index + 2], double_bounds[index + 3], "2x2", rectangles);

        array<PanelTileRectangle> strips;
        for (int position = 0; position < 4; ++position) {
            panel_add_strip_candidate(kinds, position, 0, position + 1, 4, strips);
            panel_add_strip_candidate(kinds, 0, position, 4, position + 1, strips);
            panel_add_strip_candidate(kinds, position, 2, position + 1, 4, strips);
            panel_add_strip_candidate(kinds, 2, position, 4, position + 1, strips);
            panel_add_strip_candidate(kinds, position, 0, position + 1, 2, strips);
            panel_add_strip_candidate(kinds, 0, position, 2, position + 1, strips);
            panel_add_strip_candidate(kinds, position, 1, position + 1, 3, strips);
            panel_add_strip_candidate(kinds, 1, position, 3, position + 1, strips);
        }
        for (uint pass = 0; pass < strips.length(); ++pass)
            for (uint index = 1; index < strips.length(); ++index)
                if (panel_rectangle_before(strips[index], strips[index - 1])) {
                    PanelTileRectangle swap = strips[index - 1];
                    strips[index - 1] = strips[index];
                    strips[index] = swap;
                }
        for (uint index = 0; index < strips.length(); ++index)
            panel_try_tile_rectangle(kinds, strips[index].minimum_u, strips[index].minimum_v,
                                     strips[index].maximum_u, strips[index].maximum_v, "4x4", rectangles);
        for (int u = 0; u < PANEL_QUARTERS; ++u)
            for (int v = 0; v < PANEL_QUARTERS; ++v)
                panel_try_tile_rectangle(kinds, u, v, u + 1, v + 1, "4x4", rectangles);
        return rectangles;
    }

    editor::Vector panel_rotate_about(const editor::Vector &in point, const editor::Vector &in center,
                                     const editor::Vector &in unit_axis, double degrees) {
        double radians = degrees * math::radians_per_degree();
        editor::Vector relative = point - center;
        editor::Vector rotated = relative * cos(radians) + unit_axis.cross(relative) * sin(radians) +
                                 unit_axis * (unit_axis.dot(relative) * (1 - cos(radians)));
        return center + rotated;
    }

    editor::Vector panel_rotate_vector(const editor::Vector &in value, const editor::Vector &in unit_axis,
                                       double degrees) {
        return panel_rotate_about(value, editor::Vector(), unit_axis, degrees);
    }

    editor::Vector panel_template_rotation(const editor::Vector &in point, const editor::Vector &in normal) {
        if (normal == editor::Vector(1, 0, 0)) return point;
        if (normal == editor::Vector(-1, 0, 0)) return editor::Vector(-point.x, -point.y, point.z);
        if (normal == editor::Vector(0, 1, 0)) return editor::Vector(-point.y, point.x, point.z);
        if (normal == editor::Vector(0, -1, 0)) return editor::Vector(point.y, -point.x, point.z);
        if (normal == editor::Vector(0, 0, 1)) return editor::Vector(point.y, point.z, point.x);
        return editor::Vector(-point.y, point.z, -point.x);
    }

    bool panel_side_normal(const editor::FinalTileTemplateSide &in side, editor::Vector &out normal) {
        if (side.plane_points.length() != 3) return false;
        editor::Vector first = side.plane_points[2] - side.plane_points[0];
        editor::Vector second = side.plane_points[1] - side.plane_points[0];
        normal = first.cross(second);
        double length = math::vector_length(normal);
        if (length <= 0.000001) return false;
        normal = normal * (1.0 / length);
        return true;
    }

    void panel_translate_template_side(editor::FinalTileTemplateSide &inout side,
                                       const editor::Vector &in offset) {
        for (uint index = 0; index < side.plane_points.length(); ++index)
            side.plane_points[index] = side.plane_points[index] + offset;
        side.u_axis.offset -= side.u_axis.direction.dot(offset) / side.u_axis.scale;
        side.v_axis.offset -= side.v_axis.direction.dot(offset) / side.v_axis.scale;
    }

    double panel_modulo(double value, double modulus) {
        return value - floor(value / modulus) * modulus;
    }

    bool panel_find_group(const editor::FinalTileInput &in input, const string &in id,
                          editor::FinalTileTemplateGroup &out group) {
        for (uint index = 0; index < input.tiling_template_groups.length(); ++index)
            if (input.tiling_template_groups[index].id == id) {
                group = input.tiling_template_groups[index];
                return true;
            }
        return false;
    }

    editor::FinalTileMaterial panel_fixed_material(const string &in material) {
        editor::FinalTileMaterial result;
        result.kind = editor::FINAL_TILE_FIXED_MATERIAL;
        result.material = material;
        return result;
    }

    void panel_configure_material(editor::FinalTileMaterial &inout material, int kind,
                                  const editor::FinalTileInput &in input,
                                  const editor::Vector &in sample_position,
                                  const editor::Vector &in sample_normal,
                                  const string &in palette = "", const string &in tile_size = "") {
        material.kind = kind == PANEL_FINAL_TILE_NORMAL ? editor::FINAL_TILE_NORMAL_TILE_MATERIAL :
                        kind == PANEL_FINAL_TILE_BACKING ? editor::FINAL_TILE_PANEL_BACKING_MATERIAL :
                                                           editor::FINAL_TILE_PANEL_EDGE_MATERIAL;
        material.sample_position = sample_position - panel_phase_vector(input.item);
        material.sample_normal = sample_normal;
        material.palette = palette;
        material.tile_size = tile_size;
    }

    bool panel_transform_template_side(editor::FinalTileTemplateSide &inout side,
                                       const editor::Vector &in normal) {
        if (side.plane_points.length() != 3) return false;
        for (uint index = 0; index < side.plane_points.length(); ++index)
            side.plane_points[index] = panel_template_rotation(side.plane_points[index], normal);
        side.u_axis.direction = panel_template_rotation(side.u_axis.direction, normal);
        side.v_axis.direction = panel_template_rotation(side.v_axis.direction, normal);
        return true;
    }

    bool panel_add_tile_side(editor::FinalTileBrush &inout brush, editor::FinalTileTemplateSide side,
                             const editor::FinalTileInput &in input,
                             const editor::Vector &in center, const editor::Vector &in normal,
                             const PanelTileRectangle &in rectangle, int thickness, bool beveled,
                             int side_index, bool is_front,
                             double rotation_degrees, const editor::Vector &in rotation_axis,
                             const editor::Vector &in hinge, bool use_backing, bool use_edge) {
        int normal_axis = panel_normal_axis(normal);
        int u_axis = panel_u_axis(normal_axis);
        int v_axis = panel_v_axis(normal_axis);
        double width = (rectangle.maximum_u - rectangle.minimum_u) * PANEL_QUARTER_UNITS;
        double height = (rectangle.maximum_v - rectangle.minimum_v) * PANEL_QUARTER_UNITS;
        array<bool> bevel_edges(4, false);
        bevel_edges[0] = beveled && rectangle.minimum_u == 0;
        bevel_edges[1] = beveled && rectangle.maximum_u == PANEL_QUARTERS;
        bevel_edges[2] = beveled && rectangle.minimum_v == 0;
        bevel_edges[3] = beveled && rectangle.maximum_v == PANEL_QUARTERS;

        if (is_front) {
            double u_size = rectangle.tile_size == "1x1" ? 4 : rectangle.tile_size == "4x4" ? 1 : 2;
            double v_size = rectangle.tile_size == "1x1" || rectangle.tile_size == "2x1" ? 4 :
                            rectangle.tile_size == "4x4" ? 1 : 2;
            double block_u = floor(panel_component(center, u_axis) / 128) * 128;
            double block_v = floor(panel_component(center, v_axis) / 128) * 128;
            side.u_axis.offset = panel_modulo(
                4 * (block_u - panel_component(center, u_axis) + width / 2), u_size * 128);
            side.v_axis.offset = panel_modulo(
                4 * (block_v - panel_component(center, v_axis) + height / 2), v_size * 128);
        } else if (use_backing) {
            side.u_axis.offset = 0;
            side.v_axis.offset = 0;
            side.u_axis.scale = (128 - 4 * ((bevel_edges[0] ? 1 : 0) +
                                            (bevel_edges[1] ? 1 : 0))) / 512.0;
            side.v_axis.scale = (128 - 4 * ((bevel_edges[2] ? 1 : 0) +
                                            (bevel_edges[3] ? 1 : 0))) / 512.0;
        } else if (use_edge) {
            side.u_axis.offset = panel_modulo(side.u_axis.offset, 512);
            side.v_axis.offset = 0;
        }

        editor::Vector offset = center;
        if (is_front) {
            offset = offset - normal * 2;
        } else if (use_backing) {
            panel_set_component(offset, normal_axis,
                                panel_component(offset, normal_axis) +
                                    (2 - thickness) * panel_component(normal, normal_axis));
            panel_set_component(offset, u_axis, panel_component(offset, u_axis) +
                                                   4 * (bevel_edges[0] ? 1 : 0) - PANEL_HALF_TILE_UNITS);
            panel_set_component(offset, v_axis, panel_component(offset, v_axis) +
                                                   4 * (bevel_edges[2] ? 1 : 0) - PANEL_HALF_TILE_UNITS);
        } else {
            int edge_axis = side_index < 4 ? u_axis : v_axis;
            int edge_sign = side_index % 2 == 0 ? -1 : 1;
            panel_set_component(offset, normal_axis,
                                panel_component(offset, normal_axis) -
                                    thickness * 0.5 * panel_component(normal, normal_axis));
            panel_set_component(offset, edge_axis,
                                panel_component(offset, edge_axis) +
                                    edge_sign * ((side_index < 4 ? width : height) / 2 - 16));
        }
        panel_translate_template_side(side, offset);

        if (rotation_degrees != 0) {
            for (uint index = 0; index < side.plane_points.length(); ++index)
                side.plane_points[index] = panel_rotate_about(side.plane_points[index], hinge,
                                                               rotation_axis, rotation_degrees);
            side.u_axis.direction = panel_rotate_vector(side.u_axis.direction, rotation_axis, rotation_degrees);
            side.v_axis.direction = panel_rotate_vector(side.v_axis.direction, rotation_axis, rotation_degrees);
            editor::Vector translated_hinge = hinge -
                panel_rotate_about(hinge, editor::Vector(), rotation_axis, rotation_degrees);
            side.u_axis.offset -= side.u_axis.direction.dot(translated_hinge) / side.u_axis.scale;
            side.v_axis.offset -= side.v_axis.direction.dot(translated_hinge) / side.v_axis.scale;
        }

        if (!is_front && !use_backing && !use_edge)
            return false;
        editor::FinalTileBrushSide output;
        output.plane_points = side.plane_points;
        output.u_axis.direction = side.u_axis.direction;
        output.u_axis.offset = side.u_axis.offset;
        output.u_axis.scale = side.u_axis.scale;
        output.v_axis.direction = side.v_axis.direction;
        output.v_axis.offset = side.v_axis.offset;
        output.v_axis.scale = side.v_axis.scale;
        output.rotation = side.rotation;
        output.lightmap_scale = side.lightmap_scale;
        output.smoothing_groups = side.smoothing_groups;
        if (is_front) {
            if (rectangle.kind == "nodraw") {
                output.material = panel_fixed_material(resource::material_name("tool_materials:nodraw"));
                output.lightmap_scale = 8;
            } else {
                string color = panel_is_white_tile(rectangle.kind) ? "white" : "black";
                string surface = normal.z == 0 ? "wall" : normal.z > 0 ? "floor" : "ceiling";
                panel_configure_material(output.material, PANEL_FINAL_TILE_NORMAL, input, center, normal,
                                         color + "." + surface, rectangle.tile_size);
            }
            output.is_editable_tile = panel_is_editable_tile(rectangle.kind);
            output.tile_surface_kind = output.is_editable_tile
                                           ? panel_tile_surface_kind(rectangle.kind)
                                           : editor::FINAL_TILE_NO_TILE;
        } else if (use_backing) {
            panel_configure_material(output.material, PANEL_FINAL_TILE_BACKING, input, center, normal);
        } else {
            panel_configure_material(output.material, PANEL_FINAL_TILE_EDGE, input, center, normal);
        }
        brush.sides.insertLast(output);
        return true;
    }

    bool panel_append_tile_brush(const editor::FinalTileInput &in input,
                                 const PanelTileRectangle &in rectangle,
                                 const editor::Vector &in center, const editor::Vector &in normal,
                                 const string &in entity_target, bool beveled, int thickness,
                                 double rotation_degrees, const editor::Vector &in rotation_axis,
                                 const editor::Vector &in hinge, bool replace_back_with_nodraw,
                                 bool replace_hinge_plane,
                                 bool inset_panel_edges, const editor::Vector &in surface_offset,
                                 editor::FinalTileGeometryEdit &inout geometry,
                                 uint &out brush_index, string &out diagnostic) {
        string thickness_name = thickness == 2 ? "thin" : thickness == 4 ? "norm" :
                                thickness == 8 ? "thick" : "";
        if (thickness_name == "") {
            diagnostic = "Panel surface requires a supported generated brush thickness.";
            return false;
        }
        editor::FinalTileTemplateGroup faces, edges, bevels;
        if (!panel_find_group(input, "flat_norm", faces) ||
            !panel_find_group(input, "flat_" + thickness_name, edges) ||
            !panel_find_group(input, "bevel_" + thickness_name, bevels)) {
            diagnostic = "Panel surface requires selected flat and bevel tiling geometry.";
            return false;
        }
        int axis = panel_normal_axis(normal);
        editor::FinalTileBrush brush;
        brush.destination = entity_target == "" ? editor::FINAL_TILE_WORLD_BRUSH : editor::FINAL_TILE_ENTITY_BRUSH;
        brush.entity_target = entity_target;
        array<bool> found(6, false);
        uint front_side_index = 0;
        for (uint index = 0; index < faces.sides.length(); ++index) {
            editor::FinalTileTemplateSide side = faces.sides[index];
            if (!panel_transform_template_side(side, normal)) {
                diagnostic = "Panel tiling template has a malformed face plane.";
                return false;
            }
            editor::Vector side_normal;
            if (!panel_side_normal(side, side_normal)) {
                diagnostic = "Panel tiling template has a degenerate face plane.";
                return false;
            }
            if (abs(panel_component(side_normal, axis)) < 0.999) continue;
            bool is_front = side_normal.dot(normal) > 0;
            int side_index = is_front ? 0 : 1;
            if (found[side_index]) {
                diagnostic = "Panel tiling template repeats a front or backing plane.";
                return false;
            }
            found[side_index] = true;
            if (is_front)
                front_side_index = brush.sides.length();
            if (!panel_add_tile_side(brush, side, input, center, normal, rectangle, thickness, beveled,
                                     side_index, is_front,
                                     rotation_degrees, rotation_axis, hinge, !is_front, false)) {
                diagnostic = "Panel tiling template cannot materialize a front or backing plane.";
                return false;
            }
            if (!is_front && replace_back_with_nodraw) {
                uint back_index = brush.sides.length() - 1;
                brush.sides[back_index].material = panel_fixed_material(resource::material_name("tool_materials:nodraw"));
            }
        }
        if (!found[0] || !found[1]) {
            diagnostic = "Panel tiling template requires one front and one backing plane.";
            return false;
        }
        if (front_side_index != 0) {
            editor::FinalTileBrushSide front = brush.sides[front_side_index];
            brush.sides[front_side_index] = brush.sides[0];
            brush.sides[0] = front;
        }
        for (int edge = 0; edge < 4; ++edge) {
            string group_id = (beveled && (edge == 0 ? rectangle.minimum_u == 0 :
                                           edge == 1 ? rectangle.maximum_u == PANEL_QUARTERS :
                                           edge == 2 ? rectangle.minimum_v == 0 :
                                                       rectangle.maximum_v == PANEL_QUARTERS))
                                  ? "bevel_" + thickness_name : "flat_" + thickness_name;
            editor::FinalTileTemplateGroup edge_group;
            if (!panel_find_group(input, group_id, edge_group)) {
                diagnostic = "Panel tiling template is missing a selected generated edge group.";
                return false;
            }
            int edge_axis = edge < 2 ? panel_u_axis(axis) : panel_v_axis(axis);
            int edge_sign = edge % 2 == 0 ? -1 : 1;
            bool found_edge = false;
            for (uint index = 0; index < edge_group.sides.length(); ++index) {
                editor::FinalTileTemplateSide side = edge_group.sides[index];
                if (!panel_transform_template_side(side, normal)) {
                    diagnostic = "Panel tiling template has a malformed edge plane.";
                    return false;
                }
                editor::Vector side_normal;
                if (!panel_side_normal(side, side_normal)) {
                    diagnostic = "Panel tiling template has a degenerate edge plane.";
                    return false;
                }
                if (panel_component(side_normal, edge_axis) * edge_sign < 0.5) continue;
                if (found_edge) {
                    diagnostic = "Panel tiling template repeats a generated edge plane.";
                    return false;
                }
                found_edge = true;
                if (!panel_add_tile_side(brush, side, input, center, normal, rectangle, thickness, beveled,
                                         edge + 2, false, rotation_degrees, rotation_axis, hinge,
                                         false, true)) {
                    diagnostic = "Panel tiling template cannot materialize a generated edge plane.";
                    return false;
                }
                if (inset_panel_edges) {
                    uint side_index = brush.sides.length() - 1;
                    editor::Vector edge_normal;
                    editor::FinalTileTemplateSide generated;
                    generated.plane_points = brush.sides[side_index].plane_points;
                    if (!panel_side_normal(generated, edge_normal)) {
                        diagnostic = "Flip panel generated an invalid perimeter plane.";
                        return false;
                    }
                    editor::Vector side_center = (generated.plane_points[0] +
                                                  generated.plane_points[1] +
                                                  generated.plane_points[2]) * (1.0 / 3.0);
                    bool is_perimeter = false;
                    for (int component = 0; component < 3; ++component)
                        if (component != axis &&
                            abs(round(panel_component(side_center, component) -
                                      panel_component(panel_final_position(input, editor::Vector(0, 0, -64)),
                                                      component))) == PANEL_HALF_TILE_UNITS)
                            is_perimeter = true;
                    if (is_perimeter) {
                        editor::Vector translation = edge_normal * -2;
                        for (uint point = 0; point < brush.sides[side_index].plane_points.length(); ++point)
                            brush.sides[side_index].plane_points[point] =
                                brush.sides[side_index].plane_points[point] + translation;
                        brush.sides[side_index].u_axis.offset -=
                            brush.sides[side_index].u_axis.direction.dot(translation) /
                            brush.sides[side_index].u_axis.scale;
                        brush.sides[side_index].v_axis.offset = 0;
                    }
                }
            }
            if (!found_edge) {
                diagnostic = "Panel tiling template is missing a selected generated edge face.";
                return false;
            }
        }
        if (brush.sides.length() != 6) {
            diagnostic = "Panel generated tile requires six authored planes.";
            return false;
        }
        if (replace_hinge_plane) {
            editor::Vector facing = panel_world_normal(input.item, editor::Vector(1, 0, 0));
            for (uint index = 2; index < brush.sides.length(); ++index) {
                editor::FinalTileTemplateSide side;
                side.plane_points = brush.sides[index].plane_points;
                editor::Vector before;
                if (!panel_side_normal(side, before)) continue;
                before = panel_rotate_vector(before, rotation_axis, -rotation_degrees);
                if (before.dot(facing) > -0.99) continue;
                editor::Vector edge_point = panel_rotate_vector(brush.sides[index].plane_points[0] - hinge,
                                                                 rotation_axis, -rotation_degrees);
                if (abs(edge_point.dot(facing)) > 0.00001) continue;
                brush.sides[index].plane_points = {
                    hinge + panel_local_vector(input.item, editor::Vector(64, 64, 0)),
                    hinge + panel_local_vector(input.item, editor::Vector(0, 64, 0)),
                    hinge + panel_local_vector(input.item, editor::Vector(0, -64, 0))
                };
                brush.sides[index].material = panel_fixed_material(resource::material_name("tool_materials:nodraw"));
                brush.sides[index].u_axis.direction =
                    input.item.pose.normal.cross(input.item.pose.forward);
                brush.sides[index].u_axis.offset = 0;
                brush.sides[index].u_axis.scale = 1;
                brush.sides[index].v_axis.direction = facing;
                brush.sides[index].v_axis.offset = 0;
                brush.sides[index].v_axis.scale = 1;
                break;
            }
        }
        editor::Vector phase = panel_phase_vector(input.item);
        for (uint side_index = 0; side_index < brush.sides.length(); ++side_index) {
            brush.sides[side_index].u_axis.offset -=
                brush.sides[side_index].u_axis.direction.dot(surface_offset) / brush.sides[side_index].u_axis.scale;
            brush.sides[side_index].v_axis.offset -=
                brush.sides[side_index].v_axis.direction.dot(surface_offset) / brush.sides[side_index].v_axis.scale;
            for (uint point = 0; point < brush.sides[side_index].plane_points.length(); ++point)
                brush.sides[side_index].plane_points[point] =
                    brush.sides[side_index].plane_points[point] + surface_offset - phase;
        }
        brush_index = geometry.added_brushes.length();
        geometry.added_brushes.insertLast(brush);
        return true;
    }

    editor::SurfacePatch panel_source_tile_patch(const editor::Vector &in phased_position,
                                                 const editor::Vector &in normal,
                                                 const editor::Item &in item) {
        editor::SurfacePatch result;
        result.minimum = phased_position - panel_phase_vector(item);
        result.maximum = result.minimum;
        int normal_axis = panel_normal_axis(normal);
        for (int axis = 0; axis < 3; ++axis)
            if (axis != normal_axis) {
                panel_set_component(result.minimum, axis,
                                    panel_component(result.minimum, axis) - PANEL_HALF_QUARTER_UNITS);
                panel_set_component(result.maximum, axis,
                                    panel_component(result.maximum, axis) + PANEL_HALF_QUARTER_UNITS);
            }
        result.normal = normal;
        return result;
    }

    string panel_vertical_source(const editor::FinalTileInput &in input, editor::SourceTemplate &out source) {
        for (uint index = 0; index < input.templates.length(); ++index)
            if (input.templates[index].resource == "panel:templates_angled_pan_90") {
                source = input.templates[index];
                return "";
            }
        return "Panel 90-degree transfer requires its captured authored picker template.";
    }

    bool panel_resolve_tiles(const editor::FinalTileInput &in input, bool is_vertical,
                             array<PanelResolvedTile> &out tiles,
                             array<editor::Vector> &out patch_positions,
                             string &out diagnostic) {
        tiles.resize(PANEL_TILE_PROBES);
        patch_positions.resize(PANEL_TILE_PROBES);
        if (!is_vertical) {
            if (input.tiles.length() != PANEL_TILE_PROBES) {
                diagnostic = "Panel surface requires sixteen complete final tile samples.";
                return false;
            }
            for (uint index = 0; index < PANEL_TILE_PROBES; ++index) {
                string kind = panel_final_tile_kind(input.tiles[index]);
                if (kind == "") {
                    diagnostic = "Panel surface requires resolved source tile presence and TileDef provenance.";
                    return false;
                }
                tiles[index].kind = kind;
                tiles[index].position = input.tiles[index].position;
                patch_positions[index] = input.tiles[index].position;
            }
            return true;
        }

        editor::SourceTemplate source;
        diagnostic = panel_vertical_source(input, source);
        if (diagnostic != "") return false;
        if (source.solids.length() != 0 || source.collision_solids.length() != 0) {
            diagnostic = "Panel 90-degree transfer requires its marker-only source template.";
            return false;
        }
        if (input.tiles.length() != PANEL_TILE_PROBES * 2) {
            diagnostic = "Panel 90-degree transfer requires sixteen source and sixteen picker samples.";
            return false;
        }
        array<string> picker_names;
        array<string> picker_kinds;
        array<editor::Vector> picker_positions;
        array<bool> picker_used(PANEL_TILE_PROBES, false);
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "bee2_template_conf" &&
                marker.class_name != "bee2_template_colorpicker" &&
                marker.class_name != "bee2_template_tilesetter") {
                diagnostic = "Panel 90-degree transfer has an unsupported source marker.";
                return false;
            }
            if (marker.class_name != "bee2_template_colorpicker") continue;
            if (picker_names.length() == PANEL_TILE_PROBES ||
                marker.field("angles") != "-90 0 0" || marker.field("grid_snap") != "0" ||
                marker.field("use_pattern") != "0" || marker.field("remove_brush") != "1" ||
                marker.field("priority") != "0" || marker.field("targetname") == "" ||
                marker.group != "" || marker.field("faces") != "" ||
                marker.field("tex_white") != "" || marker.field("tex_black") != "") {
                diagnostic = "Panel 90-degree transfer has an unsupported colorpicker declaration.";
                return false;
            }
            picker_names.insertLast(marker.field("targetname"));
            string kind = panel_final_tile_kind(input.tiles[PANEL_TILE_PROBES + picker_names.length() - 1]);
            if (kind == "") {
                diagnostic = "Panel 90-degree transfer requires resolved picker tile samples.";
                return false;
            }
            picker_kinds.insertLast(kind);
            picker_positions.insertLast(panel_unphased_position(input, marker.position));
        }
        if (picker_names.length() != PANEL_TILE_PROBES) {
            diagnostic = "Panel 90-degree transfer requires sixteen authored colorpickers.";
            return false;
        }
        editor::Vector target_normal = panel_world_normal(input.item, editor::Vector(-1, 0, 0));
        int normal_axis = panel_normal_axis(target_normal);
        int u_axis = panel_u_axis(normal_axis), v_axis = panel_v_axis(normal_axis);
        array<editor::Vector> target_positions;
        array<int> target_pickers;
        // Clean CreatePanel pos1/pos2 include the selected local Z=-64 offset.
        editor::Vector minimum = math::minimum(
            panel_unphased_position(input, editor::Vector(-64, 48, -48)),
            panel_unphased_position(input, editor::Vector(-64, -48, 48)));
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "bee2_template_tilesetter") continue;
            int picker_index = -1;
            for (uint picker = 0; picker < picker_names.length(); ++picker)
                if (picker_names[picker] == marker.field("color_picker"))
                    picker_index = int(picker);
            if (picker_index < 0 || marker.field("angles") != "0 270 90" ||
                marker.field("color") != "copy" || marker.field("force") != "1" ||
                marker.field("skin") != "4" || marker.field("color_picker") == "" || marker.group != "") {
                diagnostic = "Panel 90-degree transfer has an unsupported tile-setter declaration.";
                return false;
            }
            editor::Vector target = panel_unphased_position(input, marker.position);
            target_positions.insertLast(target);
            target_pickers.insertLast(picker_index);
        }
        if (target_positions.length() != PANEL_TILE_PROBES) {
            diagnostic = "Panel 90-degree transfer requires sixteen authored tile setters.";
            return false;
        }
        array<bool> found(PANEL_TILE_PROBES, false);
        for (uint index = 0; index < target_positions.length(); ++index) {
            editor::Vector target = target_positions[index];
            double u_position = (panel_component(target, u_axis) - panel_component(minimum, u_axis)) /
                                PANEL_QUARTER_UNITS;
            double v_position = (panel_component(target, v_axis) - panel_component(minimum, v_axis)) /
                                PANEL_QUARTER_UNITS;
            int u = int(round(u_position)), v = int(round(v_position));
            if (abs(panel_component(target, normal_axis) - panel_component(minimum, normal_axis)) > 0.000001 ||
                abs(u_position - u) > 0.000001 || abs(v_position - v) > 0.000001 ||
                u < 0 || u >= PANEL_QUARTERS || v < 0 || v >= PANEL_QUARTERS) {
                diagnostic = "Panel 90-degree transfer tile setters must cover the authored sixteen-quarter face.";
                return false;
            }
            uint quarter = uint(u * PANEL_QUARTERS + v);
            if (found[quarter]) {
                diagnostic = "Panel 90-degree transfer repeats a destination quarter.";
                return false;
            }
            found[quarter] = true;
            uint picker_index = uint(target_pickers[index]);
            string kind = picker_kinds[picker_index];
            tiles[quarter].kind = kind;
            tiles[quarter].position = target + panel_phase_vector(input.item);
            patch_positions[quarter] = picker_positions[uint(picker_index)] + panel_phase_vector(input.item);
            if (picker_used[picker_index]) {
                diagnostic = "Panel 90-degree transfer reuses an authored colorpicker.";
                return false;
            }
            picker_used[picker_index] = true;
        }
        for (uint index = 0; index < found.length(); ++index)
            if (!found[index] || !picker_used[index]) {
                diagnostic = "Panel 90-degree transfer requires sixteen uniquely mapped tile setters.";
                return false;
            }
        return true;
    }

    void panel_add_source_brushes(const editor::FinalTileInput &in input,
                                  const array<editor::FinalTileFact> &in tile_facts,
                                  editor::FinalTileGeometryEdit &inout geometry,
                                  string &out diagnostic) {
        for (uint tile_index = 0; tile_index < tile_facts.length(); ++tile_index)
            for (uint face_index = 0; face_index < tile_facts[tile_index].faces.length(); ++face_index) {
                editor::FinalTileFace face = tile_facts[tile_index].faces[face_index];
                if (face.owner != input.item.identity || face.is_terrain) continue;
                if (!input.is_surface_ownership_validated) {
                    diagnostic = "Panel source brush removal requires validated final-surface ownership.";
                    return;
                }
                bool already_added = false;
                for (uint index = 0; index < geometry.removed_source_brushes.length(); ++index)
                    if (geometry.removed_source_brushes[index].owner == face.owner &&
                        geometry.removed_source_brushes[index].brush == face.brush)
                        already_added = true;
                if (!already_added) {
                    editor::FinalTileSourceBrush reference;
                    reference.owner = face.owner;
                    reference.brush = face.brush;
                    geometry.removed_source_brushes.insertLast(reference);
                }
            }
    }

    void panel_append_source_patches(const array<PanelResolvedTile> &in tiles,
                                     const array<editor::Vector> &in patch_positions,
                                     const editor::Vector &in source_normal,
                                     const editor::Item &in item,
                                     editor::FinalTileEdits &inout result) {
        for (uint index = 0; index < tiles.length(); ++index) {
            editor::SurfacePatch patch = panel_source_tile_patch(patch_positions[index], source_normal, item);
            if (tiles[index].kind == "void")
                result.removal_patches.insertLast(patch);
            else
                result.nodraw_patches.insertLast(patch);
        }
    }

    bool panel_append_overlay_transfers(const editor::FinalTileInput &in input,
                                        const array<PanelTileRectangle> &in rectangles,
                                        const array<PanelResolvedTile> &in tiles,
                                        const array<editor::Vector> &in source_positions,
                                        const uint first_brush_index,
                                        editor::FinalTileEdits &inout result,
                                        string &out diagnostic) {
        if (!input.overlays_enabled) return true;
        if (input.overlay_source_results.length() != PANEL_TILE_PROBES) {
            diagnostic = "Panel surface requires sixteen source-overlay queries.";
            return false;
        }
        for (uint quarter = 0; quarter < tiles.length(); ++quarter) {
            if (!panel_is_editable_tile(tiles[quarter].kind))
                continue;
            int probe_index = -1;
            for (uint probe = 0; probe < PANEL_TILE_PROBES; ++probe)
                if (input.tiles[probe].position == source_positions[quarter])
                    probe_index = int(probe);
            if (probe_index < 0 || !input.overlay_source_results[probe_index].is_complete) {
                diagnostic = "Panel surface requires complete source-quarter overlay provenance.";
                return false;
            }
            uint rectangle_index = 0;
            int u = int(quarter) / PANEL_QUARTERS, v = int(quarter) % PANEL_QUARTERS;
            for (; rectangle_index < rectangles.length(); ++rectangle_index)
                if (u >= rectangles[rectangle_index].minimum_u && u < rectangles[rectangle_index].maximum_u &&
                    v >= rectangles[rectangle_index].minimum_v && v < rectangles[rectangle_index].maximum_v)
                    break;
            if (rectangle_index == rectangles.length()) {
                diagnostic = "Panel colored source quarter has no generated target tile.";
                return false;
            }
            editor::FinalTileGeneratedFaceReference target;
            target.geometry_edit_index = 0;
            target.brush_index = first_brush_index + rectangle_index;
            target.side_index = 0;
            for (uint source_index = 0;
                 source_index < input.overlay_source_results[probe_index].sources.length(); ++source_index) {
                editor::FinalOverlaySourceReference source =
                    input.overlay_source_results[probe_index].sources[source_index];
                uint transfer_index = 0;
                for (; transfer_index < result.overlay_transfers.length(); ++transfer_index) {
                    editor::FinalOverlayTransfer existing = result.overlay_transfers[transfer_index];
                    editor::FinalOverlaySourceReference previous =
                        input.overlay_source_results[existing.source_probe_index].sources[existing.source_index];
                    if (previous.owner_identity == source.owner_identity &&
                        previous.source_index == source.source_index && previous.collection == source.collection &&
                        previous.phase_x == source.phase_x && previous.phase_y == source.phase_y &&
                        previous.phase_z == source.phase_z)
                        break;
                }
                if (transfer_index == result.overlay_transfers.length()) {
                    editor::FinalOverlayTransfer transfer;
                    transfer.source_probe_index = uint(probe_index);
                    transfer.source_index = source_index;
                    result.overlay_transfers.insertLast(transfer);
                }
                bool has_target = false;
                for (uint index = 0; index < result.overlay_transfers[transfer_index].target_faces.length(); ++index)
                    if (result.overlay_transfers[transfer_index].target_faces[index].brush_index == target.brush_index)
                        has_target = true;
                if (!has_target)
                    result.overlay_transfers[transfer_index].target_faces.insertLast(target);
            }
        }
        return true;
    }

    bool panel_append_vertical_entity_transfers(const editor::FinalTileInput &in input,
                                                editor::FinalTileEdits &inout result,
                                                string &out diagnostic) {
        if (input.tile_entity_source_results.length() != 1 ||
            !input.tile_entity_source_results[0].is_complete) {
            diagnostic = "Panel 90-degree tile transfer requires one complete tile-entity source query.";
            return false;
        }
        editor::Vector side = input.item.pose.normal.cross(input.item.pose.forward);
        editor::Vector rotation_axis = side * -1;
        editor::Vector target_anchor = panel_unphased_position(input, editor::Vector(-64, 0, 0));
        editor::Vector target_normal = panel_world_normal(input.item, editor::Vector(-1, 0, 0));
        for (uint source_index = 0;
             source_index < input.tile_entity_source_results[0].sources.length(); ++source_index) {
            if (input.tile_entity_source_results[0].sources[source_index].placement_helper.is_present)
                continue;
            editor::FinalTileEntityTransfer transfer;
            transfer.source_probe_index = 0;
            transfer.source_index = source_index;
            transfer.target_anchor = target_anchor;
            transfer.target_normal = target_normal;
            transfer.rotation_x = panel_rotate_vector(editor::Vector(1, 0, 0), rotation_axis, 90);
            transfer.rotation_y = panel_rotate_vector(editor::Vector(0, 1, 0), rotation_axis, 90);
            transfer.rotation_z = panel_rotate_vector(editor::Vector(0, 0, 1), rotation_axis, 90);
            result.tile_entity_transfers.insertLast(transfer);
        }
        return true;
    }

    editor::Vector panel_panel_normal(const editor::FinalTileInput &in input, bool vertical) {
        return vertical ? panel_world_normal(input.item, editor::Vector(-1, 0, 0)) :
                          input.item.pose.normal;
    }

    bool panel_append_void_corner(const editor::FinalTileInput &in input,
                                   editor::FinalTileGeometryEdit &inout geometry, string &out diagnostic) {
        if (input.terrain_blocks.length() != 1 || input.terrain_blocks[0].kind == "unresolved") {
            diagnostic = "Deployed moving panel requires a complete final void-corner terrain query.";
            return false;
        }
        if (input.terrain_blocks[0].kind != "void")
            return true;
        // Selected Clean DeployedVoidCorner points use AddBrush's local Z=-64
        // offset: (-96,-64,-32)..(-64,64,0) becomes Z=-96..-64.
        editor::FinalTileBrush brush =
            panel_box_brush(input, editor::Vector(-96, -64, -96), editor::Vector(-64, 64, -64));
        editor::Vector center = panel_final_position(input, editor::Vector(-80, 0, -80));
        for (uint index = 0; index < brush.sides.length(); ++index) {
            editor::FinalTileTemplateSide side;
            side.plane_points = brush.sides[index].plane_points;
            editor::Vector normal;
            if (!panel_side_normal(side, normal)) {
                diagnostic = "Panel void corner requires six nondegenerate brush planes.";
                return false;
            }
            string surface = normal.z == 0 ? "wall" : normal.z > 0 ? "floor" : "ceiling";
            panel_configure_material(brush.sides[index].material, PANEL_FINAL_TILE_NORMAL,
                                     input, center, normal, "black." + surface, "4x4");
            brush.sides[index].u_axis.direction = normal.x != 0 ? editor::Vector(0, 1, 0) :
                                                                 editor::Vector(1, 0, 0);
            brush.sides[index].u_axis.offset = 0;
            brush.sides[index].u_axis.scale = 0.25;
            brush.sides[index].v_axis.direction = editor::Vector(0, 0, -1);
            brush.sides[index].v_axis.offset = 0;
            brush.sides[index].v_axis.scale = 0.25;
        }
        geometry.added_brushes.insertLast(brush);
        return true;
    }

    bool panel_append_placement_helpers(const editor::FinalTileInput &in input, bool is_flip,
                                        bool is_moving, int angle_degrees, bool starts_deployed,
                                        editor::FinalTileEdits &inout result, string &out diagnostic) {
        if (input.tile_entity_source_results.length() != 1 ||
            !input.tile_entity_source_results[0].is_complete) {
            diagnostic = "Panel placement helper requires one complete tile-entity source query.";
            return false;
        }
        editor::FinalPlacementHelperEdit edit;
        bool has_oriented_helper = false;
        editor::Vector up = input.item.pose.normal.z != 0 ? editor::Vector(1, 0, 0) :
                                                           editor::Vector(0, 0, 1);
        for (uint index = 0; index < input.tile_entity_source_results[0].sources.length(); ++index) {
            const editor::PlacementHelperSource helper =
                input.tile_entity_source_results[0].sources[index].placement_helper;
            if (!helper.is_present)
                continue;
            editor::FinalTileEntitySourceIndex source;
            source.source_probe_index = 0;
            source.source_index = index;
            edit.sources.insertLast(source);
            // TileDef.add_portal_helper() retains the last oriented helper;
            // later generic helpers cannot override its direction.
            if (helper.force_placement || helper.snap_to_helper_angles) {
                if (abs(helper.up.dot(input.item.pose.normal)) > 0.00001 ||
                    abs(math::vector_length(helper.up) - 1) > 0.00001) {
                    diagnostic = "Panel oriented placement helper requires a unit direction in the source face.";
                    return false;
                }
                up = helper.up;
                edit.selected_source_index = edit.sources.length() - 1;
                has_oriented_helper = true;
            } else if (!has_oriented_helper && edit.sources.length() == 1) {
                edit.selected_source_index = 0;
            }
        }
        if (edit.sources.length() == 0)
            return true;
        edit.target = input.target + "-placement_helper";
        edit.origin = panel_unphased_position(input, editor::Vector(0, 0, -PANEL_HALF_TILE_UNITS));
        edit.forward = input.item.pose.normal;
        edit.up = up;
        // Selected BEE2 tiling.Panel.export(): rotated top-center uses the
        // mounting forward vector, not the source helper's arbitrary origin.
        if (!is_flip && starts_deployed) {
            editor::Vector axis = input.item.pose.normal.cross(input.item.pose.forward) * -1;
            editor::Vector edge = input.item.pose.forward * PANEL_HALF_TILE_UNITS;
            edit.origin = edit.origin + panel_rotate_vector(edge, axis, angle_degrees) - edge;
            edit.forward = panel_rotate_vector(edit.forward, axis, angle_degrees);
            edit.up = panel_rotate_vector(edit.up, axis, angle_degrees);
        } else if (!is_flip && !is_moving) {
            edit.origin = edit.origin + input.item.pose.normal * PANEL_FLAT_SURFACE_OFFSET_UNITS;
        }
        if (is_flip)
            edit.attach_target = input.target + "-flipping_panel";
        else if (is_moving && !starts_deployed)
            edit.parent_target = input.target + "-panel_surface";
        result.placement_helper_edits.insertLast(edit);
        return true;
    }

    editor::FinalTileEdits panel_build_final_tiles(const editor::FinalTileInput &in input,
                                                    bool is_flip, bool is_moving,
                                                    int angle_degrees, bool starts_deployed) {
        editor::FinalTileEdits result;
        if (!input.has_tiling_template) {
            result.diagnostic = "Panel tile finishing requires the selected Clean tiling template.";
            return result;
        }
        bool vertical = !is_flip && !is_moving && starts_deployed && angle_degrees == 90;
        array<PanelResolvedTile> tiles;
        array<editor::Vector> patch_positions;
        string diagnostic;
        if (!panel_resolve_tiles(input, vertical, tiles, patch_positions, diagnostic)) {
            result.diagnostic = diagnostic;
            return result;
        }
        editor::Vector source_normal = input.item.pose.normal;
        editor::Vector panel_normal = panel_panel_normal(input, vertical);
        array<string> source_kinds(PANEL_TILE_PROBES);
        for (uint index = 0; index < tiles.length(); ++index)
            source_kinds[index] = tiles[index].kind;
        array<string> front_kinds(PANEL_TILE_PROBES);
        array<PanelTileRectangle> front_rectangles;
        array<PanelTileRectangle> back_rectangles;
        if (is_flip) {
            array<string> back_kinds(PANEL_TILE_PROBES);
            bool starts_reversed = input.item.property("StartReversed", "0") == "1";
            for (uint index = 0; index < tiles.length(); ++index) {
                front_kinds[index] = source_kinds[index];
                back_kinds[index] = panel_flip_back_kind(source_kinds[index], starts_reversed);
            }
            front_rectangles = panel_tile_rectangles(front_kinds, panel_normal.z == 0);
            back_rectangles = panel_tile_rectangles(back_kinds, panel_normal.z == 0);
        } else {
            front_kinds = source_kinds;
            front_rectangles = panel_tile_rectangles(front_kinds, panel_normal.z == 0);
        }
        editor::FinalTileGeometryEdit geometry;
        panel_add_source_brushes(input, input.tiles, geometry, diagnostic);
        if (diagnostic != "") {
            result.diagnostic = diagnostic;
            return result;
        }
        if (!is_flip)
            panel_append_source_patches(tiles, patch_positions, vertical ? source_normal : panel_normal,
                                        input.item, result);
        else
            panel_append_source_patches(tiles, patch_positions, panel_normal, input.item, result);

        editor::Vector grid_start = tiles[0].position;
        int normal_axis = panel_normal_axis(panel_normal);
        int u_axis = panel_u_axis(normal_axis), v_axis = panel_v_axis(normal_axis);
        editor::Vector side = input.item.pose.normal.cross(input.item.pose.forward);
        editor::Vector rotation_axis = side * -1;
        editor::Vector hinge = panel_final_position(input, editor::Vector(-64, 0, -64));
        bool flat_static = !is_flip && !is_moving && !starts_deployed;
        editor::Vector surface_offset = flat_static ?
            input.item.pose.normal * PANEL_FLAT_SURFACE_OFFSET_UNITS : editor::Vector();
        double rotation_degrees = !is_flip && !vertical && starts_deployed ? angle_degrees : 0;
        uint front_first_brush = geometry.added_brushes.length();
        for (uint rectangle_index = 0; rectangle_index < front_rectangles.length(); ++rectangle_index) {
            PanelTileRectangle rectangle = front_rectangles[rectangle_index];
            editor::Vector center = grid_start;
            panel_set_component(center, u_axis,
                                panel_component(center, u_axis) +
                                    (rectangle.minimum_u + rectangle.maximum_u - 1) *
                                        PANEL_HALF_QUARTER_UNITS);
            panel_set_component(center, v_axis,
                                panel_component(center, v_axis) +
                                    (rectangle.minimum_v + rectangle.maximum_v - 1) *
                                        PANEL_HALF_QUARTER_UNITS);
            int thickness = rectangle.kind == "nodraw" ? 4 : is_flip ? 4 : flat_static ? 8 : 2;
            bool beveled = !is_flip && is_moving;
            string entity_target = is_flip ? input.target + "-flipping_panel" :
                                             input.target + "-panel_surface";
            uint brush_index;
            if (!panel_append_tile_brush(input, rectangle, center, panel_normal, entity_target,
                                         beveled, thickness, rotation_degrees, rotation_axis, hinge,
                                         is_flip, !is_flip && !is_moving && starts_deployed && angle_degrees != 90,
                                         is_flip, surface_offset, geometry, brush_index, diagnostic)) {
                result.diagnostic = diagnostic;
                return result;
            }
        }
        if (is_flip) {
            for (uint rectangle_index = 0; rectangle_index < back_rectangles.length(); ++rectangle_index) {
                PanelTileRectangle rectangle = back_rectangles[rectangle_index];
                editor::Vector center = grid_start;
                panel_set_component(center, u_axis,
                                    panel_component(center, u_axis) +
                                        (rectangle.minimum_u + rectangle.maximum_u - 1) *
                                            PANEL_HALF_QUARTER_UNITS);
                panel_set_component(center, v_axis,
                                    panel_component(center, v_axis) +
                                        (rectangle.minimum_v + rectangle.maximum_v - 1) *
                                            PANEL_HALF_QUARTER_UNITS);
                uint brush_index;
                if (!panel_append_tile_brush(input, rectangle, center, panel_normal,
                                             input.target + "-flipping_panel_reverse",
                                             false, 4, 0, rotation_axis, hinge, true, false, true,
                                             editor::Vector(), geometry, brush_index, diagnostic)) {
                    result.diagnostic = diagnostic;
                    return result;
                }
            }
            panel_append_flip_pocket(input, geometry, result);
        } else if (flat_static) {
            // Selected Clean FlatSurface (angled_pan/vbsp_config.cfg) uses an
            // eight-unit offset/thickness and a four-unit NODRAW backing seal.
            PanelTileRectangle seal;
            seal.minimum_u = seal.minimum_v = 0;
            seal.maximum_u = seal.maximum_v = PANEL_QUARTERS;
            seal.tile_size = "4x4";
            seal.kind = "nodraw";
            editor::Vector center = panel_final_position(input, editor::Vector(0, 0, -64)) -
                                    panel_normal * PANEL_FLAT_SURFACE_OFFSET_UNITS;
            uint brush_index;
            if (!panel_append_tile_brush(input, seal, center, panel_normal, "", false, 4, 0,
                                         rotation_axis, hinge, true, false, false, surface_offset,
                                         geometry, brush_index, diagnostic)) {
                result.diagnostic = diagnostic;
                return result;
            }
        } else {
            // panel_angled.vmf has a deeper backing cap than the static *_surf.vmf instances.
            int back_depth = is_moving ? PANEL_MOVING_SOLID_BACK_DEPTH_UNITS : PANEL_POCKET_BACK_DEPTH_UNITS;
            panel_append_pocket(input, back_depth, geometry, result);
        }
        if (!is_flip && is_moving && starts_deployed &&
            !panel_append_void_corner(input, geometry, diagnostic)) {
            result.diagnostic = diagnostic;
            return result;
        }
        if (geometry.added_brushes.length() != 0 || geometry.removed_source_brushes.length() != 0)
            result.geometry_edits.insertLast(geometry);
        if (!is_flip) {
            // Selected MovingSurface has no move_bullseye; static Flat/AngledSurface enables it.
            if (!is_moving &&
                !panel_append_overlay_transfers(input, front_rectangles, tiles, patch_positions, front_first_brush,
                                                result, diagnostic)) {
                result.diagnostic = diagnostic;
                return result;
            }
            if (vertical && !panel_append_vertical_entity_transfers(input, result, diagnostic)) {
                result.diagnostic = diagnostic;
                return result;
            }
        }
        if (!panel_append_placement_helpers(input, is_flip, is_moving, angle_degrees,
                                            starts_deployed, result, diagnostic)) {
            result.diagnostic = diagnostic;
            return result;
        }
        return result;
    }

    editor::FinalTileEdits panel_finish_tiles(const editor::FinalTileInput &in input,
                                               bool is_flip, bool is_moving,
                                               int angle_degrees, bool starts_deployed) {
        editor::FinalTileEdits staged =
            panel_build_final_tiles(input, is_flip, is_moving, angle_degrees, starts_deployed);
        if (staged.diagnostic == "")
            return staged;
        editor::FinalTileEdits failure;
        failure.diagnostic = staged.diagnostic;
        return failure;
    }
}
