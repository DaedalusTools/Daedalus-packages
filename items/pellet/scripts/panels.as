namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) from "math";
    import double vector_length(const editor::Vector &in value) from "math";
}

namespace pellet_panels {
    // Launcher and catcher panels use the same quarter-grid tile layout.
    enum PanelConstants {
        QUARTERS = 4,
        TILE_COUNT = 16,
        QUARTER_UNITS = 32,
        HALF_TILE_UNITS = 64,
        PANEL_OFFSET_UNITS = 8,
        PANEL_THICKNESS_UNITS = 8
    }

    class TileRectangle {
        int minimum_u, minimum_v, maximum_u, maximum_v;
        string kind, tile_size;
    }

    double component(const editor::Vector &in value, int axis) {
        return axis == 0 ? value.x : axis == 1 ? value.y : value.z;
    }

    void set_component(editor::Vector &inout value, int axis, double coordinate) {
        if (axis == 0) value.x = coordinate;
        else if (axis == 1) value.y = coordinate;
        else value.z = coordinate;
    }

    int normal_axis(const editor::Vector &in normal) {
        return normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
    }

    int u_axis(int axis) {
        return axis == 0 ? 1 : 0;
    }

    int v_axis(int axis) {
        return axis == 2 ? 1 : 2;
    }

    editor::Vector phase(const editor::Item &in item) {
        return editor::Vector(item.pose.phase_x * QUARTER_UNITS,
                              item.pose.phase_y * QUARTER_UNITS,
                              item.pose.phase_z * QUARTER_UNITS);
    }

    editor::Vector tile_center(const editor::ExportInput &in input) {
        return input.origin - input.item.pose.normal * HALF_TILE_UNITS + phase(input.item);
    }

    editor::Vector tile_center(const editor::FinalTileInput &in input) {
        return input.origin - input.item.pose.normal * HALF_TILE_UNITS + phase(input.item);
    }

    editor::Vector tile_position(const editor::ExportInput &in input, int u, int v) {
        editor::Vector position = tile_center(input);
        const int axis = normal_axis(input.item.pose.normal);
        set_component(position, u_axis(axis),
                      component(position, u_axis(axis)) + u * QUARTER_UNITS - 48);
        set_component(position, v_axis(axis),
                      component(position, v_axis(axis)) + v * QUARTER_UNITS - 48);
        return position;
    }

    editor::Vector tile_position(const editor::FinalTileInput &in input, int u, int v) {
        editor::Vector position = tile_center(input);
        const int axis = normal_axis(input.item.pose.normal);
        set_component(position, u_axis(axis),
                      component(position, u_axis(axis)) + u * QUARTER_UNITS - 48);
        set_component(position, v_axis(axis),
                      component(position, v_axis(axis)) + v * QUARTER_UNITS - 48);
        return position;
    }

    void add_probe(editor::FinalTileQueries &inout result,
                   const editor::Vector &in position, const editor::Vector &in normal) {
        editor::FinalTileProbe probe;
        probe.position = position;
        probe.normal = normal;
        result.probes.insertLast(probe);
    }

    editor::SourceTemplate catcher_template(const editor::ExportInput &in input) {
        for (uint index = 0; index < input.templates.length(); ++index)
            if (input.templates[index].resource == "pellet:catcher_base")
                return input.templates[index];
        return editor::SourceTemplate();
    }

    editor::FinalTileQueries emitter_tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        result.purpose = "pellet_emitter";
        for (int u = 0; u < QUARTERS; ++u)
            for (int v = 0; v < QUARTERS; ++v)
                add_probe(result, tile_position(input, u, v), input.item.pose.normal);
        return result;
    }

    editor::FinalTileQueries catcher_tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        result.purpose = "pellet_catcher";
        for (int u = 0; u < QUARTERS; ++u)
            for (int v = 0; v < QUARTERS; ++v)
                if (u == 0 || u == QUARTERS - 1 || v == 0 || v == QUARTERS - 1)
                    add_probe(result, tile_position(input, u, v), input.item.pose.normal);

        editor::SourceTemplate source = catcher_template(input);
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "bee2_template_colorpicker") continue;
            editor::Vector position = input.origin + math::rotate_local(marker.position, input.item.pose) +
                                     phase(input.item);
            add_probe(result, position, input.item.pose.normal);
        }
        return result;
    }

    string resolved_tile_kind(const editor::FinalTileFact &in tile) {
        if (!tile.presence_is_resolved) return "";
        if (tile.kind == "void") return "void";
        if (!tile.has_source_tile_entry) return "";
        if (tile.kind == "white" || tile.kind == "white_4x4" || tile.kind == "black" ||
            tile.kind == "black_4x4" || tile.kind == "nodraw")
            return tile.kind;
        if (tile.kind == "goo_side_white") return "white_goo_side";
        if (tile.kind == "goo_side_black") return "black_goo_side";
        return "";
    }

    bool is_white(const string &in kind) {
        return kind == "white" || kind == "white_4x4" || kind == "white_goo_side";
    }

    editor::FinalTileBrushTileKind tile_surface_kind(const string &in kind) {
        if (kind == "white") return editor::FINAL_TILE_WHITE;
        if (kind == "black") return editor::FINAL_TILE_BLACK;
        if (kind == "white_4x4") return editor::FINAL_TILE_WHITE_4X4;
        if (kind == "black_4x4") return editor::FINAL_TILE_BLACK_4X4;
        if (kind == "white_goo_side") return editor::FINAL_TILE_WHITE_GOO_SIDE;
        if (kind == "black_goo_side") return editor::FINAL_TILE_BLACK_GOO_SIDE;
        if (kind == "nodraw") return editor::FINAL_TILE_NODRAW;
        return editor::FINAL_TILE_NO_TILE;
    }

    bool rectangle_matches(const array<string> &in kinds, int minimum_u, int minimum_v,
                           int maximum_u, int maximum_v, const string &in kind) {
        if (kind == "void") return false;
        for (int u = minimum_u; u < maximum_u; ++u)
            for (int v = minimum_v; v < maximum_v; ++v)
                if (kinds[u * QUARTERS + v] != kind) return false;
        return true;
    }

    void add_rectangle(array<string> &inout kinds, int minimum_u, int minimum_v,
                       int maximum_u, int maximum_v, const string &in tile_size,
                       array<TileRectangle> &inout rectangles) {
        string kind = kinds[minimum_u * QUARTERS + minimum_v];
        if (!rectangle_matches(kinds, minimum_u, minimum_v, maximum_u, maximum_v, kind)) return;
        for (int u = minimum_u; u < maximum_u; ++u)
            for (int v = minimum_v; v < maximum_v; ++v)
                kinds[u * QUARTERS + v] = "void";
        TileRectangle rectangle;
        rectangle.minimum_u = minimum_u;
        rectangle.minimum_v = minimum_v;
        rectangle.maximum_u = maximum_u;
        rectangle.maximum_v = maximum_v;
        rectangle.kind = kind;
        rectangle.tile_size = kind == "white_4x4" || kind == "black_4x4" ? "4x4" : tile_size;
        rectangles.insertLast(rectangle);
    }

    bool rectangle_before(const TileRectangle &in first, const TileRectangle &in second) {
        if (first.minimum_u != second.minimum_u) return first.minimum_u < second.minimum_u;
        if (first.minimum_v != second.minimum_v) return first.minimum_v < second.minimum_v;
        if (first.maximum_u != second.maximum_u) return first.maximum_u > second.maximum_u;
        return first.maximum_v > second.maximum_v;
    }

    void add_strip_candidate(const array<string> &in kinds, int minimum_u, int minimum_v,
                             int maximum_u, int maximum_v, array<TileRectangle> &inout rectangles) {
        string kind = kinds[minimum_u * QUARTERS + minimum_v];
        if (!rectangle_matches(kinds, minimum_u, minimum_v, maximum_u, maximum_v, kind)) return;
        TileRectangle rectangle;
        rectangle.minimum_u = minimum_u;
        rectangle.minimum_v = minimum_v;
        rectangle.maximum_u = maximum_u;
        rectangle.maximum_v = maximum_v;
        rectangle.kind = kind;
        rectangle.tile_size = "4x4";
        rectangles.insertLast(rectangle);
    }

    array<TileRectangle> tile_rectangles(array<string> kinds, bool is_wall) {
        array<TileRectangle> rectangles;
        add_rectangle(kinds, 0, 0, 4, 4, "1x1", rectangles);
        if (is_wall) {
            array<int> wall_bounds = {0, 0, 4, 4, 0, 0, 2, 4, 2, 0, 4, 4, 1, 0, 3, 4};
            for (uint index = 0; index < wall_bounds.length(); index += 4)
                add_rectangle(kinds, wall_bounds[index], wall_bounds[index + 1],
                              wall_bounds[index + 2], wall_bounds[index + 3], "2x1", rectangles);
        }
        array<int> double_bounds = {
            0, 0, 2, 4, 0, 0, 4, 2, 0, 2, 4, 4, 2, 0, 4, 4,
            1, 0, 3, 4, 0, 1, 4, 3, 0, 0, 2, 2, 2, 0, 4, 2,
            0, 2, 2, 4, 2, 2, 4, 4, 0, 1, 4, 3, 1, 1, 3, 3,
            1, 0, 3, 2, 1, 2, 3, 4, 0, 1, 2, 3, 2, 1, 4, 3
        };
        for (uint index = 0; index < double_bounds.length(); index += 4)
            add_rectangle(kinds, double_bounds[index], double_bounds[index + 1],
                          double_bounds[index + 2], double_bounds[index + 3], "2x2", rectangles);

        array<TileRectangle> strips;
        for (int position = 0; position < QUARTERS; ++position) {
            add_strip_candidate(kinds, position, 0, position + 1, 4, strips);
            add_strip_candidate(kinds, 0, position, 4, position + 1, strips);
            add_strip_candidate(kinds, position, 2, position + 1, 4, strips);
            add_strip_candidate(kinds, 2, position, 4, position + 1, strips);
            add_strip_candidate(kinds, position, 0, position + 1, 2, strips);
            add_strip_candidate(kinds, 0, position, 2, position + 1, strips);
            add_strip_candidate(kinds, position, 1, position + 1, 3, strips);
            add_strip_candidate(kinds, 1, position, 3, position + 1, strips);
        }
        for (uint pass = 0; pass < strips.length(); ++pass)
            for (uint index = 1; index < strips.length(); ++index)
                if (rectangle_before(strips[index], strips[index - 1])) {
                    TileRectangle swap = strips[index - 1];
                    strips[index - 1] = strips[index];
                    strips[index] = swap;
                }
        for (uint index = 0; index < strips.length(); ++index)
            add_rectangle(kinds, strips[index].minimum_u, strips[index].minimum_v,
                          strips[index].maximum_u, strips[index].maximum_v, "4x4", rectangles);
        for (int u = 0; u < QUARTERS; ++u)
            for (int v = 0; v < QUARTERS; ++v)
                add_rectangle(kinds, u, v, u + 1, v + 1, "4x4", rectangles);
        return rectangles;
    }

    bool find_group(const editor::FinalTileInput &in input, const string &in id,
                    editor::FinalTileTemplateGroup &out group) {
        for (uint index = 0; index < input.tiling_template_groups.length(); ++index)
            if (input.tiling_template_groups[index].id == id) {
                group = input.tiling_template_groups[index];
                return true;
            }
        return false;
    }

    editor::Vector template_rotation(const editor::Vector &in point, const editor::Vector &in normal) {
        if (normal == editor::Vector(1, 0, 0)) return point;
        if (normal == editor::Vector(-1, 0, 0)) return editor::Vector(-point.x, -point.y, point.z);
        if (normal == editor::Vector(0, 1, 0)) return editor::Vector(-point.y, point.x, point.z);
        if (normal == editor::Vector(0, -1, 0)) return editor::Vector(point.y, -point.x, point.z);
        if (normal == editor::Vector(0, 0, 1)) return editor::Vector(point.y, point.z, point.x);
        return editor::Vector(-point.y, point.z, -point.x);
    }

    bool side_normal(const editor::FinalTileTemplateSide &in side, editor::Vector &out normal) {
        if (side.plane_points.length() != 3) return false;
        normal = (side.plane_points[2] - side.plane_points[0]).cross(
            side.plane_points[1] - side.plane_points[0]);
        double length = math::vector_length(normal);
        if (length <= 0.000001) return false;
        normal = normal * (1.0 / length);
        return true;
    }

    void translate_side(editor::FinalTileTemplateSide &inout side, const editor::Vector &in offset) {
        for (uint index = 0; index < side.plane_points.length(); ++index)
            side.plane_points[index] = side.plane_points[index] + offset;
        side.u_axis.offset -= side.u_axis.direction.dot(offset) / side.u_axis.scale;
        side.v_axis.offset -= side.v_axis.direction.dot(offset) / side.v_axis.scale;
    }

    void transform_side(editor::FinalTileTemplateSide &inout side, const editor::Vector &in normal) {
        for (uint index = 0; index < side.plane_points.length(); ++index)
            side.plane_points[index] = template_rotation(side.plane_points[index], normal);
        side.u_axis.direction = template_rotation(side.u_axis.direction, normal);
        side.v_axis.direction = template_rotation(side.v_axis.direction, normal);
    }

    double modulo(double value, double modulus) {
        return value - floor(value / modulus) * modulus;
    }

    editor::FinalTileMaterial fixed_material(const string &in material) {
        editor::FinalTileMaterial result;
        result.kind = editor::FINAL_TILE_FIXED_MATERIAL;
        result.material = material;
        return result;
    }

    editor::FinalTileMaterial sampled_material(editor::FinalTileMaterialKind kind,
                                               const editor::Vector &in center,
                                               const editor::Vector &in normal,
                                               const string &in palette = "",
                                               const string &in tile_size = "") {
        editor::FinalTileMaterial result;
        result.kind = kind;
        result.sample_position = center;
        result.sample_normal = normal;
        result.palette = palette;
        result.tile_size = tile_size;
        return result;
    }

    bool append_panel_brush(const editor::FinalTileInput &in input, const TileRectangle &in rectangle,
                            const editor::Vector &in center, const editor::Vector &in normal,
                            editor::FinalTileGeometryEdit &inout geometry, string &out diagnostic) {
        editor::FinalTileTemplateGroup faces, edge_faces;
        if (!find_group(input, "flat_norm", faces) || !find_group(input, "flat_thick", edge_faces)) {
            diagnostic = "Clean pellet panel requires selected flat-normal and flat-thick tiling geometry.";
            return false;
        }
        const int axis = normal_axis(normal);
        const int horizontal_axis = u_axis(axis), vertical_axis = v_axis(axis);
        const double width = (rectangle.maximum_u - rectangle.minimum_u) * QUARTER_UNITS;
        const double height = (rectangle.maximum_v - rectangle.minimum_v) * QUARTER_UNITS;
        editor::FinalTileBrush brush;
        brush.destination = editor::FINAL_TILE_WORLD_BRUSH;
        bool found_front = false, found_back = false;
        for (uint index = 0; index < faces.sides.length(); ++index) {
            editor::FinalTileTemplateSide side = faces.sides[index];
            transform_side(side, normal);
            editor::Vector direction;
            if (!side_normal(side, direction)) {
                diagnostic = "Clean pellet panel tiling template has a malformed face plane.";
                return false;
            }
            if (abs(component(direction, axis)) < 0.999) continue;
            const bool is_front = direction.dot(normal) > 0;
            if ((is_front && found_front) || (!is_front && found_back)) {
                diagnostic = "Clean pellet panel tiling template repeats a front or backing plane.";
                return false;
            }
            if (is_front) {
                translate_side(side, center - normal * 2);
                const double u_size = rectangle.tile_size == "1x1" ? 4 :
                                      rectangle.tile_size == "4x4" ? 1 : 2;
                const double v_size = rectangle.tile_size == "1x1" || rectangle.tile_size == "2x1" ? 4 :
                                      rectangle.tile_size == "4x4" ? 1 : 2;
                const double block_u = floor(component(center, horizontal_axis) / 128) * 128;
                const double block_v = floor(component(center, vertical_axis) / 128) * 128;
                side.u_axis.offset = modulo(
                    component(side.u_axis.direction, horizontal_axis) *
                    (block_u - component(center, horizontal_axis) + width / 2) / side.u_axis.scale, u_size * 128);
                side.v_axis.offset = modulo(
                    component(side.v_axis.direction, vertical_axis) *
                    (block_v - component(center, vertical_axis) + height / 2) / side.v_axis.scale, v_size * 128);
            } else {
                side.u_axis.scale = 0.25;
                side.v_axis.scale = 0.25;
                side.u_axis.offset = 0;
                side.v_axis.offset = 0;
                translate_side(side, center + normal * (2 - PANEL_THICKNESS_UNITS));
            }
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
                    output.material = fixed_material(resource::material_name("tool_materials:nodraw"));
                    output.lightmap_scale = 8;
                } else {
                    string surface = normal.z == 0 ? "wall" : normal.z > 0 ? "floor" : "ceiling";
                    string color = is_white(rectangle.kind) ? "white" : "black";
                    output.material = sampled_material(
                        editor::FINAL_TILE_NORMAL_TILE_MATERIAL, center - phase(input.item), normal,
                        color + "." + surface, rectangle.tile_size);
                }
                output.is_editable_tile = true;
                output.tile_surface_kind = tile_surface_kind(rectangle.kind);
                found_front = true;
            } else {
                output.material = sampled_material(
                    editor::FINAL_TILE_PANEL_BACKING_MATERIAL, center - phase(input.item), normal);
                found_back = true;
            }
            brush.sides.insertLast(output);
        }
        if (!found_front || !found_back) {
            diagnostic = "Clean pellet panel tiling template requires front and backing planes.";
            return false;
        }

        for (int edge = 0; edge < 4; ++edge) {
            bool found_edge = false;
            for (uint index = 0; index < edge_faces.sides.length(); ++index) {
                editor::FinalTileTemplateSide side = edge_faces.sides[index];
                transform_side(side, normal);
                editor::Vector direction;
                if (!side_normal(side, direction)) {
                    diagnostic = "Clean pellet panel tiling template has a malformed edge plane.";
                    return false;
                }
                const int edge_axis = edge < 2 ? horizontal_axis : vertical_axis;
                const int edge_sign = edge % 2 == 0 ? -1 : 1;
                if (component(direction, edge_axis) * edge_sign < 0.5) continue;
                if (found_edge) {
                    diagnostic = "Clean pellet panel tiling template repeats a generated edge plane.";
                    return false;
                }
                editor::Vector offset = center - normal * (PANEL_THICKNESS_UNITS * 0.5);
                const double extent = edge < 2 ? width : height;
                set_component(offset, edge_axis, component(offset, edge_axis) +
                              edge_sign * (extent * 0.5 - 16));
                translate_side(side, offset);
                side.u_axis.offset = modulo(side.u_axis.offset, 512);
                side.v_axis.offset = 0;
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
                output.material = sampled_material(
                    editor::FINAL_TILE_PANEL_EDGE_MATERIAL, center - phase(input.item), normal);
                brush.sides.insertLast(output);
                found_edge = true;
            }
            if (!found_edge) {
                diagnostic = "Clean pellet panel tiling template is missing a generated edge plane.";
                return false;
            }
        }
        if (brush.sides.length() != 6) {
            diagnostic = "Clean pellet generated panel tile requires six authored planes.";
            return false;
        }
        const editor::Vector phase_offset = phase(input.item);
        for (uint side = 0; side < brush.sides.length(); ++side) {
            // Front UVs already use the phased world coordinates; export restores only the geometry.
            if (!brush.sides[side].is_editable_tile) {
                brush.sides[side].u_axis.offset -=
                    brush.sides[side].u_axis.direction.dot(phase_offset) / brush.sides[side].u_axis.scale;
                brush.sides[side].v_axis.offset -=
                    brush.sides[side].v_axis.direction.dot(phase_offset) / brush.sides[side].v_axis.scale;
            }
            for (uint point = 0; point < brush.sides[side].plane_points.length(); ++point)
                brush.sides[side].plane_points[point] =
                    brush.sides[side].plane_points[point] - phase_offset;
        }
        geometry.added_brushes.insertLast(brush);
        return true;
    }

    void add_source_patch(editor::FinalTileEdits &inout result,
                          const editor::Vector &in phased_position,
                          const editor::Vector &in normal, const editor::Item &in item,
                          bool is_removal) {
        editor::SurfacePatch patch;
        patch.minimum = patch.maximum = phased_position - phase(item);
        const int axis = normal_axis(normal);
        for (int component_index = 0; component_index < 3; ++component_index)
            if (component_index != axis) {
                set_component(patch.minimum, component_index,
                              component(patch.minimum, component_index) - QUARTER_UNITS / 2);
                set_component(patch.maximum, component_index,
                              component(patch.maximum, component_index) + QUARTER_UNITS / 2);
            }
        patch.normal = normal;
        if (is_removal) result.removal_patches.insertLast(patch);
        else result.nodraw_patches.insertLast(patch);
    }

    editor::Vector rectangle_center(const editor::FinalTileInput &in input,
                                    int minimum_u, int minimum_v,
                                    int maximum_u, int maximum_v) {
        editor::Vector center = tile_center(input);
        const int axis = normal_axis(input.item.pose.normal);
        set_component(center, u_axis(axis), component(center, u_axis(axis)) +
                      (minimum_u + maximum_u - 1) * QUARTER_UNITS / 2 - 48);
        set_component(center, v_axis(axis), component(center, v_axis(axis)) +
                      (minimum_v + maximum_v - 1) * QUARTER_UNITS / 2 - 48);
        return center + input.item.pose.normal * PANEL_OFFSET_UNITS;
    }

    bool make_tile_kinds(const editor::FinalTileInput &in input, bool is_catcher,
                         array<string> &out kinds, array<editor::Vector> &out positions,
                         string &out diagnostic) {
        kinds.resize(TILE_COUNT);
        positions.resize(TILE_COUNT);
        if ((!is_catcher && input.tiles.length() != TILE_COUNT) ||
            (is_catcher && input.tiles.length() != TILE_COUNT)) {
            diagnostic = is_catcher ?
                "Clean catcher requires twelve ring and four ColorPicker tile samples." :
                "Clean emitter requires sixteen complete final tile samples.";
            return false;
        }
        uint tile_index = 0;
        for (int u = 0; u < QUARTERS; ++u)
            for (int v = 0; v < QUARTERS; ++v) {
                const bool included = !is_catcher ||
                    u == 0 || u == QUARTERS - 1 || v == 0 || v == QUARTERS - 1;
                if (!included) {
                    kinds[u * QUARTERS + v] = "void";
                    positions[u * QUARTERS + v] = tile_position(input, u, v);
                    continue;
                }
                string kind = resolved_tile_kind(input.tiles[tile_index]);
                if (kind == "") {
                    diagnostic = "Clean pellet panel requires resolved source tile presence and TileDef provenance.";
                    return false;
                }
                kinds[u * QUARTERS + v] = kind;
                positions[u * QUARTERS + v] = input.tiles[tile_index].position;
                ++tile_index;
            }
        return true;
    }

    bool add_panel_geometry(const editor::FinalTileInput &in input, bool is_catcher,
                            array<string> &inout kinds, editor::FinalTileEdits &inout result,
                            string &out diagnostic) {
        array<TileRectangle> rectangles = tile_rectangles(kinds, input.item.pose.normal.z == 0);
        if (rectangles.length() == 0) return true;
        editor::FinalTileGeometryEdit geometry;
        for (uint index = 0; index < rectangles.length(); ++index) {
            TileRectangle rectangle = rectangles[index];
            editor::Vector center = rectangle_center(
                input, rectangle.minimum_u, rectangle.minimum_v,
                rectangle.maximum_u, rectangle.maximum_v);
            if (!append_panel_brush(input, rectangle, center, input.item.pose.normal, geometry, diagnostic))
                return false;
        }
        result.geometry_edits.insertLast(geometry);
        return true;
    }

    array<int> marker_faces(const editor::SourceMarker &in marker) {
        array<int> result;
        string text = marker.field("faces");
        uint index = 0;
        while (index < text.length()) {
            if (text[index] == 32 || (text[index] >= 9 && text[index] <= 13)) {
                ++index;
                continue;
            }
            uint end = index;
            while (end < text.length() && text[end] != 32 &&
                   (text[end] < 9 || text[end] > 13)) ++end;
            string word = text.substr(index, end - index);
            uint consumed = 0;
            int64 face = parseInt(word, 10, consumed);
            if (consumed != word.length() || face <= 0) return array<int>();
            result.insertLast(int(face));
            index = end;
        }
        return result;
    }

    bool add_catcher_template(const editor::FinalTileInput &in input,
                              editor::FinalTileEdits &inout result, string &out diagnostic) {
        editor::SourceTemplate source;
        bool found = false;
        for (uint index = 0; index < input.templates.length(); ++index)
            if (input.templates[index].resource == "pellet:catcher_base") {
                source = input.templates[index];
                found = true;
                break;
            }
        if (!found || source.solids.length() == 0 || source.collision_solids.length() != 0) {
            diagnostic = "Clean catcher requires its selected authored center-panel template.";
            return false;
        }
        editor::TemplateBrush brush;
        brush.resource = source.resource;
        brush.origin = input.origin;
        brush.forward = input.item.pose.forward;
        brush.normal = input.item.pose.normal;
        brush.detail = true;
        array<bool> removed_quarters(TILE_COUNT, false);
        array<int> selected_faces;
        uint picker_index = 0;
        const int axis = normal_axis(input.item.pose.normal);
        const int horizontal_axis = u_axis(axis), vertical_axis = v_axis(axis);
        for (uint index = 0; index < source.solids.length(); ++index)
            brush.solids.insertLast(source.solids[index].identity);
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "bee2_template_colorpicker") continue;
            if (picker_index >= 4 || marker.field("angles") != "-90 0 0" ||
                marker.field("grid_snap") != "0" || marker.field("priority") != "0" ||
                marker.field("remove_brush") != "1" || marker.field("use_pattern") != "1" ||
                marker.group != "") {
                diagnostic = "Clean catcher has an unsupported authored ColorPicker declaration.";
                return false;
            }
            array<int> faces = marker_faces(marker);
            if (faces.length() == 0) {
                diagnostic = "Clean catcher ColorPicker requires resolved authored face identities.";
                return false;
            }
            for (uint face_index = 0; face_index < faces.length(); ++face_index) {
                for (uint previous = 0; previous < selected_faces.length(); ++previous)
                    if (faces[face_index] == selected_faces[previous]) {
                        diagnostic = "Clean catcher ColorPicker faces must be unique.";
                        return false;
                    }
                selected_faces.insertLast(faces[face_index]);
            }
            editor::Vector local = math::rotate_local(marker.position, input.item.pose);
            if (abs(local.dot(input.item.pose.normal) + HALF_TILE_UNITS) > 0.000001) {
                diagnostic = "Clean catcher ColorPicker must sample the mounted surface plane.";
                return false;
            }
            const double u_value = (component(local, horizontal_axis) + 48) / QUARTER_UNITS;
            const double v_value = (component(local, vertical_axis) + 48) / QUARTER_UNITS;
            const int u = int(round(u_value)), v = int(round(v_value));
            if (abs(u_value - u) > 0.000001 || abs(v_value - v) > 0.000001 ||
                u < 1 || u > 2 || v < 1 || v > 2) {
                diagnostic = "Clean catcher ColorPicker must select a unique inner 32-unit tile quarter.";
                return false;
            }
            const uint quarter = uint(u * QUARTERS + v);
            if (removed_quarters[quarter]) {
                diagnostic = "Clean catcher ColorPickers must select unique inner tile quarters.";
                return false;
            }
            removed_quarters[quarter] = true;
            editor::Vector position = input.origin + local + phase(input.item);
            add_source_patch(result, position, input.item.pose.normal, input.item, true);

            const editor::FinalTileFact tile = input.tiles[12 + picker_index];
            const string kind = resolved_tile_kind(tile);
            if (kind == "" || kind == "void" || kind == "nodraw") {
                diagnostic = "Clean catcher ColorPicker requires a resolved source Normal tile.";
                return false;
            }
            editor::PatternRequest pattern;
            pattern.faces = faces;
            pattern.position = marker.position;
            pattern.normal = editor::Vector(0, 0, 1);
            brush.patterns.insertLast(pattern);
            ++picker_index;
        }
        if (picker_index != 4) {
            diagnostic = "Clean catcher requires four authored ColorPickers for its inner tile quarters.";
            return false;
        }
        for (int u = 1; u <= 2; ++u)
            for (int v = 1; v <= 2; ++v)
                if (!removed_quarters[u * QUARTERS + v]) {
                    diagnostic = "Clean catcher ColorPickers must cover all four inner tile quarters.";
                    return false;
                }
        result.authored_brushes.insertLast(brush);
        return true;
    }

    editor::FinalTileEdits finish_emitter_tiles(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (input.purpose != "pellet_emitter") {
            result.diagnostic = "Clean emitter received an unexpected final-tile query purpose.";
            return result;
        }
        array<string> kinds;
        array<editor::Vector> positions;
        if (!make_tile_kinds(input, false, kinds, positions, result.diagnostic)) return result;
        for (uint index = 0; index < kinds.length(); ++index)
            if (kinds[index] != "void")
                add_source_patch(result, positions[index], input.item.pose.normal, input.item, false);
        if (!add_panel_geometry(input, false, kinds, result, result.diagnostic)) return result;
        return result;
    }

    editor::FinalTileEdits finish_catcher_tiles(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (input.purpose != "pellet_catcher") {
            result.diagnostic = "Clean catcher received an unexpected final-tile query purpose.";
            return result;
        }
        array<string> kinds;
        array<editor::Vector> positions;
        if (!make_tile_kinds(input, true, kinds, positions, result.diagnostic)) return result;
        if (!add_catcher_template(input, result, result.diagnostic)) return result;
        if (!add_panel_geometry(input, true, kinds, result, result.diagnostic)) return result;
        return result;
    }
}
