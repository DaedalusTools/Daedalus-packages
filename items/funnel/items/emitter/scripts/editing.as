namespace funnel {
    class SceneInput {
        editor::Item item;
        uint modes = 40, selected = 0;
        array<editor::Vector> projection_hits;
        array<string> disabled_scene_details;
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

    editor::EditPlan connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan result;
        int polarity = 0;
        for (uint index = 0; index < input.connections.length(); ++index)
            if (input.connections[index].target == input.item.identity &&
                input.connections[index].relationship == "CONNECTION_TBEAM_POLARITY")
                ++polarity;
        result.property(input.item.identity, "ConnectionCountPolarity", "" + polarity, false);
        if (input.relationship == "CONNECTION_STANDARD" &&
            (input.added ? !input.restoring && input.standard_inputs == 1 : input.standard_inputs == 0))
            result.property(input.item.identity, "StartEnabled", input.added ? "0" : "1");
        return result;
    }

    editor::SceneQueries scene_queries(const editor::ScenePassInput &in input) {
        editor::SceneQueries result;
        if (!input.item.hidden && (input.modes & 8) != 0) {
            editor::ProjectionRay ray;
            ray.start = input.item.pose.cell;
            ray.direction = input.item.pose.normal;
            ray.flags = 0x20;
            result.projection_rays.insertLast(ray);
        }
        return result;
    }

    editor::Vector rotate(const editor::Vector &in point, const editor::Vector &in axis, float cosine, float sine) {
        editor::Vector cross = axis.cross(point);
        float product = float(axis.dot(point)) * (1 - cosine);
        return editor::Vector(float(point.x) * cosine + float(cross.x) * sine + float(axis.x) * product,
                              float(point.y) * cosine + float(cross.y) * sine + float(axis.y) * product,
                              float(point.z) * cosine + float(cross.z) * sine + float(axis.z) * product);
    }

    enum SceneColorConstants {
        MAIN_ENABLED_NORMAL = 0x00ff8326,
        MAIN_ENABLED_REVERSED = 0x00397bff,
        MAIN_DISABLED_NORMAL = 0x50ab693d,
        MAIN_DISABLED_REVERSED = 0x505076c2,
        INNER_NORMAL = 0x00f2dcce,
        INNER_REVERSED = 0x00cdf5ff
    }

    editor::ScenePlan scene(const SceneInput &in input) {
        editor::ScenePlan result;
        if (input.item.hidden)
            return result;
        double spin_degrees_per_second =
            input.disabled_scene_details.find("funnel:spin") >= 0 ? 0 : -12;
        editor::Model emitter;
        emitter.spin_degrees_per_second = spin_degrees_per_second;
        result.models.insertLast(emitter);
        if ((input.modes & 8) == 0 || input.projection_hits.length() == 0)
            return result;
        // Zoom changes guide width, not animation speed.
        bool enabled = input.item.property("StartEnabled", "1") == "1";
        bool reverse = input.item.property("StartReversed", "0") == "1";
        bool selected = input.selected == input.item.identity || input.item.handle_state != 0;
        int alpha = selected ? 170 : 120;
        float width = enabled ? float(selected ? 7 : 5) : 2;
        editor::Vector normal = input.item.pose.normal;
        editor::Vector difference = input.projection_hits[0] - input.item.draw_position;
        int samples = int(math::vector_length(difference) + 0.5) * 6 + 3;
        editor::Vector base = input.item.draw_position + editor::Vector(0.5, 0.5, 0.5) -
                              normal * 0.115;
        uint main = enabled ? (uint(alpha) << 24) |
                                  (reverse ? MAIN_ENABLED_REVERSED : MAIN_ENABLED_NORMAL)
                            : (reverse ? MAIN_DISABLED_REVERSED : MAIN_DISABLED_NORMAL);
        uint inner = (uint(alpha - 20) << 24) | (reverse ? INNER_REVERSED : INNER_NORMAL);
        float phase_radians = 120 * math::radians_per_degree();
        float step_radians = (55.0 / 3.0) * math::radians_per_degree();
        float phase_cosine = cos(phase_radians), phase_sine = sin(phase_radians);
        float step_cosine = cos(step_radians), step_sine = sin(step_radians);
        for (int pass = 0; pass < (enabled ? 2 : 1); ++pass)
            for (int phase = 0; phase < 3; ++phase) {
                editor::Vector radius = input.item.pose.forward * (pass == 0 ? 0.5 : 0.502);
                for (int turn = 0; turn < phase; ++turn)
                    radius = rotate(radius, normal, phase_cosine, phase_sine);
                for (int index = 0; index < samples; ++index) {
                    editor::Vector previous = radius;
                    radius = rotate(radius, normal, step_cosine, step_sine);
                    editor::Guide guide(base + normal * float(index / 6.0) + previous,
                                        base + normal * float((index + 1) / 6.0) + radius,
                                        pass == 0 ? main : inner);
                    guide.width = pass == 0 ? int(width) : 1;
                    guide.zoom_width_scale = pass == 0 && enabled ? -3 : 0;
                    guide.spin_origin = base;
                    guide.spin_axis = normal;
                    guide.spin_degrees_per_second = spin_degrees_per_second;
                    result.guides.insertLast(guide);
                }
            }
        return result;
    }
}
