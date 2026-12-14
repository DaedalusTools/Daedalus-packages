namespace light_bridge {
    class SceneInput {
        editor::Item item;
        uint modes = 40, selected = 0;
        array<editor::Vector> projection_hits;
        bool reverse_facing = false;
    }

    class SceneViewInput {
        editor::Item item;
        uint modes = 40, selected = 0;
        array<editor::Vector> projection_hits;
        editor::Vector camera_forward;
    }

    SceneInput scene_parameters(const SceneViewInput &in input) {
        SceneInput result;
        result.item = input.item;
        result.modes = input.modes;
        result.selected = input.selected;
        result.projection_hits = input.projection_hits;
        result.reverse_facing = input.camera_forward.dot(input.item.pose.forward) > 0;
        return result;
    }

    uint rgba(int red, int green, int blue, int alpha) {
        return uint(red) | (uint(green) << 8) | (uint(blue) << 16) | (uint(alpha) << 24);
    }

    editor::SceneQueries scene_queries(const editor::ItemInput &in input) {
        editor::SceneQueries result;
        if (!input.item.hidden)
            result.projection_rays.insertLast(field_ray(input.item));
        return result;
    }

    editor::ScenePlan scene(const SceneInput &in input) {
        // Draw the inclusive field and its camera-facing pick plane.
        editor::ScenePlan result;
        if (input.item.hidden)
            return result;
        result.models.insertLast(editor::Model());
        if ((input.modes & 8) == 0 || input.projection_hits.length() == 0)
            return result;

        bool enabled = input.item.property("StartEnabled", "1") == "1";
        double opacity = input.selected == input.item.identity || input.item.handle_state != 0 ? 1 : 0.5;
        editor::Vector normal = input.item.pose.normal;
        editor::Vector tangent = input.item.pose.forward;
        editor::Vector lateral = tangent.cross(normal) * 0.25;
        editor::Vector axial = normal * 0.5;
        editor::Vector facing = input.reverse_facing ? tangent * -1 : tangent;
        int distance = int((input.projection_hits[0] - input.item.pose.cell).dot(normal));
        for (int step = 0; step <= distance; ++step) {
            editor::Vector cell = input.item.pose.cell + normal * step;
            editor::Vector base = input.item.draw_position + editor::Vector(0.5, 0.5, 0.5) + normal * step;
            editor::Vector a = base + axial + lateral, b = base + axial - lateral;
            editor::Vector c = base - axial - lateral, d = base - axial + lateral;
            editor::SceneFace face;
            face.vertices = {a, b, c, d};
            face.pickable = true;
            face.pick_cell = cell;
            face.pick_normal = facing;
            if (facing.z == 1 && input.item.pose.offset.z > 0)
                face.pick_cell = face.pick_cell + facing;
            double fraction = 0.5;
            if (input.item.pose.offset.z != 0) {
                fraction -= abs(input.item.pose.offset.z);
                if (tangent.z < 0)
                    fraction = -fraction;
            }
            face.pick_offset = int(fraction * 128);
            if (enabled)
                face.color = rgba(103, 228, 228, int(opacity * 120));
            uint edge_color = enabled ? rgba(98, 183, 183, int(opacity * 200))
                                      : rgba(113, 158, 161, int(opacity * 200));
            editor::Guide left(a, d, edge_color), right(b, c, edge_color);
            left.width = right.width = enabled ? 1 : 2;
            face.guides = {left, right};
            if (step == distance) {
                editor::Guide cap(a, b, rgba(255, 255, 255, int(opacity * 170)));
                cap.width = 7;
                face.guides.insertLast(cap);
            }
            result.faces.insertLast(face);
        }
        return result;
    }
}
