namespace math {
    import double degrees_per_radian() from "math";
    import double radians_per_degree() from "math";
}

namespace turret {
    enum SceneColorConstants {
        CURRENT_NEAR_COLOR = 0x5f2c36ff,
        MATCHED_NEAR_COLOR = 0x1e2c36ff,
        CURRENT_FAR_COLOR = 0x1e2c36d7,
        MATCHED_FAR_COLOR = 0x0a2c36d7,
        EDGE_COLOR_RGB = 0x001818ff,
        CURRENT_EDGE_ALPHA = 0x82,
        MATCHED_EDGE_ALPHA = 0x64
    }

    class SceneInput {
        editor::Item item, current;
        uint modes = 40;
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        return editor::EditPlan();
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = true;
        return result;
    }

    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        return editor::OccupancyPlan();
    }

    editor::ScenePlan scene(const SceneInput &in input) {
        editor::ScenePlan result;
        if (input.item.hidden)
            return result;
        editor::Model model;
        model.absolute_angles = true;
        // Rotate the floor-mounted handle in five-degree steps.
        float handle_radians = float(-double(input.item.handle_state) * 5 * math::radians_per_degree());
        float cosine = cos(handle_radians), sine = sin(handle_radians);
        float facing_x = float(input.item.pose.forward.x), facing_y = float(input.item.pose.forward.y);
        float rotated_x = cosine * facing_x - sine * facing_y;
        float rotated_y = sine * facing_x + cosine * facing_y;
        model.angles.y = float(atan2(double(rotated_y), double(rotated_x))) *
                         float(math::degrees_per_radian());
        result.models.insertLast(model);
        bool current = input.current.identity == input.item.identity && input.current.identity != 0;
        bool matching = input.current.identity != 0 && input.current.type == input.item.type;
        if ((input.modes & 8) == 0 || (!current && !matching))
            return result;

        // Draw the fan on both sides, then add rays along its edges.
        editor::Vector origin = input.item.draw_position + editor::Vector(0.5, 0.5, 0.1825);
        array<editor::Vector> near_points, far_points;
        for (int index = 0; index < 25; ++index) {
            float radians = float((model.angles.y - 60 + index * 5) * math::radians_per_degree());
            editor::Vector radius(-7 * cos(radians), -7 * sin(radians), 0);
            near_points.insertLast(origin + radius * 0.128);
            far_points.insertLast(origin + radius);
        }
        uint near_color = current ? CURRENT_NEAR_COLOR : MATCHED_NEAR_COLOR;
        uint far_color = current ? CURRENT_FAR_COLOR : MATCHED_FAR_COLOR;
        for (uint index = 1; index < near_points.length(); ++index) {
            editor::SceneQuad front, back;
            front.vertices = {near_points[index], near_points[index - 1], far_points[index - 1], far_points[index]};
            back.vertices = {near_points[index - 1], near_points[index], far_points[index], far_points[index - 1]};
            front.colors = back.colors = {near_color, near_color, far_color, far_color};
            result.quads.insertLast(front);
            result.quads.insertLast(back);
        }
        uint edge_color = (uint(current ? CURRENT_EDGE_ALPHA : MATCHED_EDGE_ALPHA) << 24) |
                          EDGE_COLOR_RGB;
        for (uint index = 0; index < 25; index += 24) {
            editor::Guide edge(near_points[index], far_points[index], edge_color);
            edge.width = current ? 2 : 1;
            result.guides.insertLast(edge);
        }
        return result;
    }
}
