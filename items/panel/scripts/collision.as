namespace math {
    import double min(double first, double second) from "math";
    import double max(double first, double second) from "math";
}

namespace panel {
    bool collision_contents(const editor::SourceMarker &in marker, uint &out contents) {
        array<string> names = {
            "solid", "decoration", "grating", "glass", "bridge",
            "fizzler", "temporary", "antlines", "oob"
        };
        contents = 0;
        for (uint index = 0; index < names.length(); ++index) {
            string value = marker.field("coll_" + names[index], "0");
            if (value != "0" && value != "1")
                return false;
            if (value == "1")
                contents |= uint(1) << index;
        }
        return true;
    }

    editor::Vector component_minimum(const editor::Vector &in first, const editor::Vector &in second) {
        return editor::Vector(math::min(first.x, second.x), math::min(first.y, second.y),
                              math::min(first.z, second.z));
    }

    editor::Vector component_maximum(const editor::Vector &in first, const editor::Vector &in second) {
        return editor::Vector(math::max(first.x, second.x), math::max(first.y, second.y),
                              math::max(first.z, second.z));
    }

    editor::CollisionShape panel_collision_shape(const editor::SourceSolid &in source, uint contents, bool convex) {
        editor::CollisionShape result;
        result.contents = contents;
        result.convex = convex;
        if (source.faces.length() == 0 || source.faces[0].points.length() < 3)
            return result;
        result.minimum = result.maximum = source.faces[0].points[0];
        for (uint face_index = 0; face_index < source.faces.length(); ++face_index) {
            const editor::SourceFace face = source.faces[face_index];
            if (face.points.length() < 3)
                return editor::CollisionShape();
            for (uint point_index = 0; point_index < face.points.length(); ++point_index) {
                result.minimum = component_minimum(result.minimum, face.points[point_index]);
                result.maximum = component_maximum(result.maximum, face.points[point_index]);
            }
            if (convex) {
                editor::Plane plane;
                plane.normal = face.normal;
                plane.distance = face.normal.dot(face.points[0]);
                result.planes.insertLast(plane);
            }
        }
        if (convex) {
            editor::Vector center = (result.minimum + result.maximum) * 0.5;
            for (uint plane_index = 0; plane_index < result.planes.length(); ++plane_index)
                if (result.planes[plane_index].normal.dot(center) < result.planes[plane_index].distance) {
                    result.planes[plane_index].normal = result.planes[plane_index].normal * -1;
                    result.planes[plane_index].distance *= -1;
                }
        }
        result.tag = "" + source.identity;
        return result;
    }

    bool find_panel_collision_solid(const editor::SourceTemplate &in source, int identity,
                                    editor::SourceSolid &out solid) {
        // Visible marker brushes are in solids; hidden collision brushes are kept separately.
        for (uint index = 0; index < source.solids.length(); ++index)
            if (source.solids[index].identity == identity) {
                solid = source.solids[index];
                return true;
            }
        for (uint index = 0; index < source.collision_solids.length(); ++index)
            if (source.collision_solids[index].identity == identity) {
                solid = source.collision_solids[index];
                return true;
            }
        return false;
    }

    string append_panel_collision(editor::ExportPlan &inout result,
                                  const editor::ExportInput &in input,
                                  const string &in selected_group) {
        int collision_source_index = -1;
        for (uint source_index = 0; source_index < input.templates.length(); ++source_index)
            if (input.templates[source_index].resource == "panel:templates_angled_pan_coll") {
                if (collision_source_index >= 0)
                    return "Panel collision resource was supplied more than once.";
                collision_source_index = int(source_index);
            }
        if (collision_source_index < 0)
            return "Panel collision source template is missing.";

        const editor::SourceTemplate collision_source = input.templates[collision_source_index];
        editor::CollisionSource contribution;
        contribution.origin = input.origin;
        contribution.forward = input.item.pose.forward;
        contribution.normal = input.item.pose.normal;
        for (uint marker_index = 0; marker_index < collision_source.markers.length(); ++marker_index) {
            const editor::SourceMarker marker = collision_source.markers[marker_index];
            bool is_volume = marker.class_name == "bee2_collision_volume";
            if (!is_volume && marker.class_name != "bee2_collision_bbox")
                continue;
            if (marker.group != "" && marker.group != selected_group)
                continue;
            uint contents = 0;
            if (!collision_contents(marker, contents))
                return "Panel collision marker has invalid collision-content flags.";
            if (contents == 0)
                continue;
            for (uint selected_index = 0; selected_index < marker.solids.length(); ++selected_index) {
                editor::SourceSolid source;
                if (!find_panel_collision_solid(collision_source, marker.solids[selected_index], source))
                    return "Panel collision marker references a missing authored solid.";
                editor::CollisionShape shape = panel_collision_shape(source, contents, is_volume);
                if (shape.contents == 0 || (is_volume && shape.planes.length() < 4))
                    return "Panel collision source contains malformed authored geometry.";
                contribution.shapes.insertLast(shape);
            }
        }
        if (contribution.shapes.length() == 0)
            return "Selected Panel collision group contains no authored collision volumes.";
        result.collision_sources.insertLast(contribution);
        result.known_collision_contents = 9;
        result.known_collision_reservation_contents = 511;
        return "";
    }
}
