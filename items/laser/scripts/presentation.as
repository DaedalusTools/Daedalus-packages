namespace math {
    import double vector_length(const editor::Vector &in value) from "math";
}

namespace laser {
    class SceneInput {
        editor::Item item;
        uint modes = 40, selected = 0;
        array<editor::Vector> terrain_hits;
    }

    uint rgba(int red, int green, int blue, int alpha) {
        return uint(red) | (uint(green) << 8) | (uint(blue) << 16) | (uint(alpha) << 24);
    }

    editor::ScenePlan scene(const SceneInput &in input, bool offset) {
        editor::ScenePlan result;
        if (input.item.hidden)
            return result;

        editor::Model model;
        model.index = input.item.subtype >= 0 && input.item.subtype < 5 ? input.item.subtype : 0;
        result.models.insertLast(model);
        if ((input.modes & 8) == 0 || input.terrain_hits.length() == 0)
            return result;

        double opacity = input.selected == input.item.identity ? 1.0 : 0.5;
        editor::Vector center(0.5, 0.5, 0.5);
        editor::Vector offset_vector = offset ? input.item.pose.forward * 0.25 : editor::Vector();
        editor::Vector first = input.item.draw_position + center - input.item.pose.normal * 0.5 - offset_vector;
        editor::Vector last = input.terrain_hits[0] + center + input.item.pose.normal * 0.5 - offset_vector;
        editor::Vector delta = last - first;
        int dash_count = input.item.property("StartEnabled", "1") == "0"
                             ? int(math::vector_length(delta) * 5 + 0.5)
                             : 0;

        editor::Guide outer(first, last, rgba(255, 173, 163, int(145 * opacity)));
        outer.width = int(5 * opacity);
        outer.world_dash_count = dash_count;
        result.guides.insertLast(outer);
        editor::Guide inner(first, last, rgba(206, 42, 42, int(205 * opacity)));
        inner.width = int(2 * opacity);
        inner.world_dash_count = dash_count;
        result.guides.insertLast(inner);

        double radius = 0.02;
        editor::Vector diagonal = editor::Vector(radius, radius, radius);
        editor::Vector cross_diagonal = editor::Vector(radius, -radius, -radius);
        uint marker_color = rgba(255, 69, 39, int(255 * opacity));
        editor::Guide first_marker(last - diagonal, last + diagonal, marker_color);
        first_marker.width = 5;
        result.guides.insertLast(first_marker);
        editor::Guide second_marker(last - cross_diagonal, last + cross_diagonal, marker_color);
        second_marker.width = 5;
        result.guides.insertLast(second_marker);
        return result;
    }

    editor::ScenePlan center_scene(const SceneInput &in input) {
        return scene(input, false);
    }

    editor::ScenePlan offset_scene(const SceneInput &in input) {
        // Offset emitters shift both beam endpoints.
        return scene(input, true);
    }
}
