namespace funnel {
    editor::CollisionShape solid_shape(const editor::SourceSolid &in solid, const string &in tag) {
        editor::CollisionShape result;
        result.convex = true;
        result.contents = 1;
        result.tag = tag + solid.identity;
        result.minimum = result.maximum = solid.vertices[0];
        for (uint index = 0; index < solid.vertices.length(); ++index) {
            editor::Vector point = solid.vertices[index];
            result.minimum = editor::Vector(point.x < result.minimum.x ? point.x : result.minimum.x,
                                             point.y < result.minimum.y ? point.y : result.minimum.y,
                                             point.z < result.minimum.z ? point.z : result.minimum.z);
            result.maximum = editor::Vector(point.x > result.maximum.x ? point.x : result.maximum.x,
                                             point.y > result.maximum.y ? point.y : result.maximum.y,
                                             point.z > result.maximum.z ? point.z : result.maximum.z);
        }
        for (uint index = 0; index < solid.faces.length(); ++index) {
            editor::Plane plane;
            plane.normal = solid.faces[index].normal;
            plane.distance = plane.normal.dot(solid.faces[index].points[0]);
            result.planes.insertLast(plane);
        }
        return result;
    }

    void append_collisions(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        editor::CollisionSource contribution;
        contribution.origin = input.origin;
        contribution.forward = input.item.pose.forward;
        contribution.normal = input.item.pose.normal;
        // editoritems.py::generate_collisions: occupied mount surface, not the runtime model's hull.
        editor::CollisionShape mount;
        mount.minimum = editor::Vector(-64, -64, -64);
        mount.maximum = editor::Vector(64, 64, -64);
        mount.contents = 253;
        mount.tag = "generated";
        contribution.shapes.insertLast(mount);
        editor::SourceTemplate body = source(input, "body"), frame = source(input, "frame");
        for (uint index = 0; index < body.solids.length(); ++index) {
            bool collision = false;
            for (uint face = 0; face < body.solids[index].faces.length(); ++face) {
                string material = body.solids[index].faces[face].material;
                collision = collision || (material != "TOOLS/TOOLSHINT" && material != "TOOLS/TOOLSSKIP");
            }
            if (collision) contribution.shapes.insertLast(solid_shape(body.solids[index], "emitter_"));
        }
        for (uint brush = 0; brush < result.brushes.length(); ++brush)
            for (uint index = 0; index < frame.solids.length(); ++index)
                if (result.brushes[brush].solids.find(frame.solids[index].identity) >= 0)
                    contribution.shapes.insertLast(solid_shape(frame.solids[index], "frame_"));
        result.collision_sources.insertLast(contribution);
        result.known_collision_reservation_contents = 511;
    }
}
