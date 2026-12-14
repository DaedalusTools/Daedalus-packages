namespace floor_button {
    enum CollisionContents { SOLID = 1, GLASS = 8, SOLID_AND_GLASS = SOLID | GLASS }

    double rounded(double value) { return value < 0 ? double(int(value - 0.5)) : double(int(value + 0.5)); }

    void append_collisions(editor::ExportPlan &inout result, const editor::ExportInput &in input,
                           const editor::SourceTemplate &in source) {
        editor::CollisionSource contribution;
        contribution.origin = input.origin;
        contribution.forward = input.item.pose.forward;
        contribution.normal = input.item.pose.normal;
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            bool convex = marker.class_name == "bee2_collision_volume";
            if (!convex && marker.class_name != "bee2_collision_bbox") continue;
            if (marker.group != "") {
                result.diagnostic = "Floor button collision source does not support conditional visgroups.";
                return;
            }
            string solid = marker.field("coll_solid", "missing"), glass = marker.field("coll_glass", "missing");
            if ((solid != "0" && solid != "1") || (glass != "0" && glass != "1")) {
                result.diagnostic = "Floor button source requires explicit SOLID and GLASS collision flags.";
                return;
            }
            for (uint field = 0; field < marker.fields.length(); ++field)
                if (marker.fields[field].name.substr(0, 5) == "coll_" &&
                    marker.fields[field].name != "coll_solid" && marker.fields[field].name != "coll_glass" &&
                    marker.fields[field].value != "0") {
                    result.diagnostic = "Floor button source declares an unsupported collision content.";
                    return;
                }
            uint contents = (solid == "1" ? SOLID : 0) | (glass == "1" ? GLASS : 0);
            if (contents == 0) continue;
            for (uint selected = 0; selected < marker.solids.length(); ++selected)
                for (uint candidate = 0; candidate < source.solids.length(); ++candidate) {
                    editor::SourceSolid source_solid = source.solids[candidate];
                    if (source_solid.identity != marker.solids[selected]) continue;
                    editor::CollisionShape shape;
                    shape.contents = contents;
                    shape.convex = convex;
                    shape.tag = "" + source_solid.identity;
                    shape.minimum = shape.maximum = source_solid.faces[0].points[0];
                    for (uint face = 0; face < source_solid.faces.length(); ++face) {
                        editor::SourceFace side = source_solid.faces[face];
                        for (uint vertex = 0; vertex < side.points.length(); ++vertex) {
                            editor::Vector point = side.points[vertex];
                            if (point.x < shape.minimum.x) shape.minimum.x = point.x;
                            if (point.y < shape.minimum.y) shape.minimum.y = point.y;
                            if (point.z < shape.minimum.z) shape.minimum.z = point.z;
                            if (point.x > shape.maximum.x) shape.maximum.x = point.x;
                            if (point.y > shape.maximum.y) shape.maximum.y = point.y;
                            if (point.z > shape.maximum.z) shape.maximum.z = point.z;
                        }
                        if (convex) {
                            editor::Plane plane;
                            plane.normal = side.normal;
                            plane.distance = side.normal.dot(side.points[0]);
                            shape.planes.insertLast(plane);
                        }
                    }
                    if (convex) {
                        shape.minimum = editor::Vector(rounded(shape.minimum.x), rounded(shape.minimum.y), rounded(shape.minimum.z));
                        shape.maximum = editor::Vector(rounded(shape.maximum.x), rounded(shape.maximum.y), rounded(shape.maximum.z));
                    }
                    contribution.shapes.insertLast(shape);
                }
        }
        if (contribution.shapes.length() == 0) {
            result.diagnostic = "Floor button selected template has no authored SOLID/GLASS collision shapes.";
            return;
        }
        result.known_collision_contents = SOLID_AND_GLASS;
        result.collision_sources.insertLast(contribution);
    }

}
