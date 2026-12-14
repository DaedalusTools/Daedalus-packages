namespace security_camera_monitor {
    editor::Vector template_direction(const editor::Pose &in pose, const editor::Vector &in value) {
        return pose.normal * value.x + pose.forward.cross(pose.normal) * value.y + pose.forward * value.z;
    }

    editor::Vector side_center(const editor::FinalTileTemplateSide &in side) {
        editor::Vector minimum = side.plane_points[0], maximum = minimum;
        for (uint index = 1; index < side.plane_points.length(); ++index) {
            editor::Vector point = side.plane_points[index];
            if (point.x < minimum.x) minimum.x = point.x;
            if (point.y < minimum.y) minimum.y = point.y;
            if (point.z < minimum.z) minimum.z = point.z;
            if (point.x > maximum.x) maximum.x = point.x;
            if (point.y > maximum.y) maximum.y = point.y;
            if (point.z > maximum.z) maximum.z = point.z;
        }
        return (minimum + maximum) * 0.5;
    }

    editor::FinalTileBrushSide cover_side(const editor::FinalTileTemplateSide &in source,
                                         const editor::Pose &in pose, const editor::Vector &in translation) {
        editor::FinalTileBrushSide result;
        for (uint index = 0; index < source.plane_points.length(); ++index)
            result.plane_points.insertLast(template_direction(pose, source.plane_points[index]) + translation);
        result.u_axis = source.u_axis;
        result.v_axis = source.v_axis;
        result.u_axis.direction = template_direction(pose, source.u_axis.direction);
        result.v_axis.direction = template_direction(pose, source.v_axis.direction);
        result.u_axis.offset -= result.u_axis.direction.dot(translation) / result.u_axis.scale;
        result.v_axis.offset -= result.v_axis.direction.dot(translation) / result.v_axis.scale;
        result.rotation = source.rotation;
        result.lightmap_scale = source.lightmap_scale;
        result.smoothing_groups = source.smoothing_groups;
        return result;
    }

    double wrapped_offset(double value) {
        return value - floor(value / 512) * 512;
    }

    double wrapped_tile_offset(double value, double maximum) {
        return value - floor(value / maximum) * maximum;
    }

    editor::FinalTileEdits finish_sliding_covers(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (!input.is_surface_ownership_validated || input.patterns.length() != 2) {
            result.diagnostic = "Monitor covers require validated source ownership and both source tile patterns.";
            return result;
        }
        editor::FinalTileTemplateGroup flat, bevel;
        for (uint index = 0; index < input.tiling_template_groups.length(); ++index) {
            const editor::FinalTileTemplateGroup group = input.tiling_template_groups[index];
            if (group.id == "flat_norm") flat = group;
            if (group.id == "bevel_norm") bevel = group;
        }
        if (!input.has_tiling_template || flat.sides.length() != 6 || bevel.sides.length() != 6) {
            result.diagnostic = "Monitor covers require the selected flat/bevel normal tiling templates.";
            return result;
        }
        int front_index = -1, back_index = -1;
        for (uint index = 0; index < flat.sides.length(); ++index) {
            editor::Vector center = side_center(flat.sides[index]);
            if (center.x > 1) front_index = int(index);
            if (center.x < -1) back_index = int(index);
        }
        if (front_index < 0 || back_index < 0) {
            result.diagnostic = "Monitor tiling template has no front/back planes.";
            return result;
        }

        // monitor_{clean,p1}.cfg CreatePanel and tiling.py::make_tile/gen_tile_temp:
        // four-unit covers bevel only the exterior, never their common seam.
        editor::FinalTileGeometryEdit geometry;
        editor::Vector world_u = abs(input.item.pose.normal.x) > 0.5
            ? editor::Vector(0, 1, 0) : editor::Vector(1, 0, 0);
        editor::Vector world_v(0, 0, 1);
        editor::Vector raw_u = input.item.pose.forward.cross(input.item.pose.normal);
        bool raw_u_is_positive = raw_u.dot(world_u) > 0;
        for (int panel = 0; panel < 2; ++panel) {
          const editor::FinalTilePattern pattern = input.patterns[panel];
          for (uint rectangle_index = 0; rectangle_index < pattern.rectangles.length(); ++rectangle_index) {
            const editor::FinalTilePatternRectangle rectangle = pattern.rectangles[rectangle_index];
            string color = tile_color(rectangle.kind);
            if (color == "" && rectangle.kind != "nodraw") {
                result.diagnostic = "Monitor cover source pattern has an unsupported tile kind: " + rectangle.kind;
                return result;
            }
            double width = (rectangle.maximum_quarter.x - rectangle.minimum_quarter.x) * 32;
            double height = (rectangle.maximum_quarter.y - rectangle.minimum_quarter.y) * 32;
            editor::Vector center = frame_world(input.item.pose, input.origin, editor::Vector(panel * 128, 0, -64)) +
                world_u * ((rectangle.minimum_quarter.x + rectangle.maximum_quarter.x) * 16 - 64) +
                world_v * ((rectangle.minimum_quarter.y + rectangle.maximum_quarter.y) * 16 - 64);
            bool bevel_u_min = rectangle.minimum_quarter.x == 0;
            bool bevel_u_max = rectangle.maximum_quarter.x == 4;
            bool bevel_v_min = panel == 0 && rectangle.minimum_quarter.y == 0;
            bool bevel_v_max = panel == 1 && rectangle.maximum_quarter.y == 4;
            editor::FinalTileBrush brush;
            brush.destination = editor::FINAL_TILE_ENTITY_BRUSH;
            brush.entity_target = input.target + (panel == 0 ? "-plat_bottom" : "-plat_top");
            editor::FinalTileBrushSide front = cover_side(flat.sides[front_index], input.item.pose,
                                                        center - input.item.pose.normal * 2);
            double horizontal = center.dot(world_u);
            double u_wrap = rectangle.tile_size == "4x4" ? 128 :
                rectangle.tile_size == "2x2" || rectangle.tile_size == "2x1" ? 256 : 512;
            double v_wrap = rectangle.tile_size == "4x4" ? 128 : rectangle.tile_size == "2x2" ? 256 : 512;
            front.u_axis.offset = wrapped_tile_offset(4 * (floor(horizontal / 128) * 128 - horizontal + width / 2), u_wrap);
            front.v_axis.offset = wrapped_tile_offset(4 * (floor(center.z / 128) * 128 - center.z + height / 2), v_wrap);
            if (rectangle.kind == "nodraw") front.material.material = resource::material_name("tool_materials:nodraw");
            else {
                front.material.kind = editor::FINAL_TILE_NORMAL_TILE_MATERIAL;
                front.material.palette = color + ".wall";
                front.material.tile_size = rectangle.tile_size;
                front.material.sample_position = center;
                front.material.sample_normal = input.item.pose.normal;
            }
            brush.sides.insertLast(front);

            editor::FinalTileTemplateSide back_source = flat.sides[back_index];
            back_source.u_axis.offset = back_source.v_axis.offset = 0;
            back_source.u_axis.scale = (128.0 - (bevel_u_min ? 4 : 0) - (bevel_u_max ? 4 : 0)) / 512.0;
            back_source.v_axis.scale = (128.0 - (bevel_v_min ? 4 : 0) - (bevel_v_max ? 4 : 0)) / 512.0;
            editor::Vector back_translation = center - input.item.pose.normal * 2 +
                world_u * (bevel_u_min ? -60 : -64) + world_v * (bevel_v_min ? -60 : -64);
            editor::FinalTileBrushSide back = cover_side(back_source, input.item.pose, back_translation);
            back.u_axis.offset = wrapped_offset(back.u_axis.offset);
            back.v_axis.offset = wrapped_offset(back.v_axis.offset);
            back.material.kind = editor::FINAL_TILE_PANEL_BACKING_MATERIAL;
            back.material.sample_position = center;
            back.material.sample_normal = input.item.pose.normal;
            brush.sides.insertLast(back);
            for (int edge = 0; edge < 4; ++edge) {
                bool horizontal_edge = edge < 2;
                int direction = edge % 2 == 0 ? -1 : 1;
                bool should_bevel = horizontal_edge
                    ? ((direction < 0) == raw_u_is_positive ? bevel_u_min : bevel_u_max)
                    : (direction < 0 ? bevel_v_min : bevel_v_max);
                const editor::FinalTileTemplateGroup group = should_bevel ? bevel : flat;
                int selected = -1;
                for (uint index = 0; index < group.sides.length(); ++index) {
                    editor::Vector face_center = side_center(group.sides[index]);
                    double length = sqrt(face_center.dot(face_center));
                    editor::Vector face_direction = face_center * (1.0 / length);
                    if (round(face_direction.x) != 0) continue;
                    if (horizontal_edge ? round(face_direction.y) == direction && round(face_direction.z) == 0
                        : round(face_direction.z) == direction && round(face_direction.y) == 0)
                        selected = int(index);
                }
                if (selected < 0) {
                    result.diagnostic = "Monitor tiling template is missing an exterior/seam plane.";
                    return result;
                }
                editor::Vector local_direction = horizontal_edge
                    ? editor::Vector(0, direction, 0) : editor::Vector(0, 0, direction);
                editor::Vector translation = center + template_direction(input.item.pose,
                    local_direction * ((horizontal_edge ? width : height) / 2 - 16) + editor::Vector(-2, 0, 0));
                editor::FinalTileBrushSide side = cover_side(group.sides[selected], input.item.pose, translation);
                side.u_axis.offset = wrapped_offset(side.u_axis.offset);
                side.v_axis.offset = 0;
                side.material.kind = editor::FINAL_TILE_PANEL_EDGE_MATERIAL;
                side.material.sample_position = center;
                side.material.sample_normal = input.item.pose.normal;
                brush.sides.insertLast(side);
            }
            geometry.added_brushes.insertLast(brush);
          }
        }
        result.geometry_edits.insertLast(geometry);
        editor::Vector first = frame_world(input.item.pose, input.origin, editor::Vector(-64, -64, -64));
        editor::Vector last = frame_world(input.item.pose, input.origin, editor::Vector(192, 64, -64));
        editor::SurfacePatch source;
        source.minimum = editor::Vector(first.x < last.x ? first.x : last.x,
                                        first.y < last.y ? first.y : last.y,
                                        first.z < last.z ? first.z : last.z);
        source.maximum = editor::Vector(first.x > last.x ? first.x : last.x,
                                        first.y > last.y ? first.y : last.y,
                                        first.z > last.z ? first.z : last.z);
        source.normal = input.item.pose.normal;
        result.removal_patches.insertLast(source);
        return result;
    }
}
