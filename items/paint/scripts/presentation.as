namespace paint {
    class PresentationInput {
        editor::Item item, partner;
        uint modes = 40, selected = 0;
        bool is_moving = false;
        int grid_units = 128, storage_units = 128;
        editor::Vector chamber_origin, chamber_size;
        array<editor::RegionFact> region_results;
        array<editor::Vector> terrain_hits;
    }
    class Destination {
        editor::Vector cell, lattice;
        int axis = 0, sign = 1, height = 0, group = 0;
    }
    editor::Vector normal(int axis, int sign) {
        return axis == 0 ? editor::Vector(sign, 0, 0) : editor::Vector(0, sign, 0);
    }
    bool show_destinations(const PresentationInput &in input) {
        return is_dropper(input.item) && input.item.enabled() && input.partner.identity != 0 &&
               input.partner.enabled() && input.is_moving &&
               (input.selected == input.item.identity || input.item.handle_state == 2);
    }
    // Fine lattices preserve the target's quarter-grid phase.
    array<Destination> destinations(const PresentationInput &in input) {
        array<Destination> result;
        if (!show_destinations(input)) return result;
        editor::Vector target = surface(input.partner.pose);
        bool coarse = input.storage_units == 128 && input.partner.pose.phase_x == 0 &&
                      input.partner.pose.phase_y == 0 && input.partner.pose.phase_z == 0;
        int step = coarse ? 4 : input.grid_units / 32;
        if (step < 1) step = 1;
        if (step > 4) step = 4;
        int group = 0;
        int height_begin = int(input.chamber_origin.z) * 4;
        int height_end = int(input.chamber_origin.z + input.chamber_size.z) * 4;
        for (int axis = 0; axis < 2; ++axis) {
            int side = 1 - axis;
            int along_begin = int(math::component(input.chamber_origin, axis));
            int along_end = along_begin + int(math::component(input.chamber_size, axis));
            double fine = (math::component(target, side) - .5) * 4;
            int rounded = int(floor(fine + .5));
            if (abs(fine - rounded) > .0001) continue;
            int column = int(floor(rounded / 4.0));
            int lateral = rounded - column * 4;
            for (int lattice = 0; lattice < (coarse ? 1 : 4); ++lattice)
                for (int sign = 1; sign >= -1; sign -= 2)
                    for (int along = along_begin; along < along_end; ++along) {
                        ++group;
                        for (int height = height_begin; height + 4 <= height_end; height += step) {
                            Destination destination;
                            destination.axis = axis; destination.sign = sign;
                            destination.height = height; destination.group = group;
                            math::set_component(destination.cell, axis, along);
                            math::set_component(destination.cell, side, column);
                            destination.cell.z = floor(height / 4.0);
                            math::set_component(destination.lattice, axis, lattice);
                            math::set_component(destination.lattice, side, lateral);
                            destination.lattice.z = height - int(destination.cell.z) * 4;
                            editor::Pose pose;
                            pose.cell = destination.cell; pose.normal = normal(axis, sign);
                            pose.phase_x = int(destination.lattice.x); pose.phase_y = int(destination.lattice.y);
                            pose.phase_z = int(destination.lattice.z);
                            if (feasible(pose, input.partner.pose)) result.insertLast(destination);
                        }
                    }
        }
        return result;
    }
    editor::Region region(const editor::Vector &in low, const editor::Vector &in size) {
        editor::Region result; result.minimum = low; result.maximum = low + size; return result;
    }
    editor::SceneQueries scene_queries(const PresentationInput &in input) {
        editor::SceneQueries result;
        result.ignores_room_dimensions = !show_destinations(input);
        if (input.partner.identity != 0 && is_dropper(input.item)) {
            editor::SceneRay ray; ray.pose = input.item.pose; result.terrain_rays.insertLast(ray);
            ray.pose = cached(input.item, input.partner);
            ray.pose.phase_x = input.item.pose.phase_x; ray.pose.phase_y = input.item.pose.phase_y;
            ray.pose.phase_z = input.item.pose.phase_z;
            result.terrain_rays.insertLast(ray);
            result.regions.insertLast(region((input.item.pose.cell - input.item.pose.normal) * 4,
                                             editor::Vector(4, 4, 4)));
        }
        array<Destination> candidates = destinations(input);
        for (uint index = 0; index < candidates.length(); ++index) {
            Destination candidate = candidates[index];
            editor::Vector low = candidate.cell * 4 + candidate.lattice;
            editor::Vector back = low, size(4, 4, 4);
            math::set_component(back, candidate.axis,
                           math::component(back, candidate.axis) + (candidate.sign > 0 ? -1 : 4));
            math::set_component(size, candidate.axis, 1);
            result.regions.insertLast(region(back, size));
            result.regions.insertLast(region(low, editor::Vector(4, 4, 4)));
            result.regions.insertLast(region((candidate.cell - normal(candidate.axis, candidate.sign)) * 4,
                                             editor::Vector(4, 4, 4)));
        }
        return result;
    }
    void destination_quad(editor::ScenePlan &inout result, const PresentationInput &in input,
                          const Destination &in candidate, int first, int last) {
        editor::Vector origin = candidate.cell + candidate.lattice * .25 - phase(input.item.pose);
        math::set_component(origin, candidate.axis,
                       math::component(origin, candidate.axis) + (candidate.sign < 0 ? 1 : 0) - .001 * candidate.sign);
        origin.z = first * .25 - phase(input.item.pose).z;
        editor::Vector side = candidate.axis == 0 ? editor::Vector(0, candidate.sign, 0)
                                                 : editor::Vector(-candidate.sign, 0, 0);
        if (side.x < 0 || side.y < 0) origin = origin - side;
        editor::Vector up(0, 0, (last - first) * .25);
        editor::SceneQuad quad;
        quad.vertices = {origin, origin + side, origin + side + up, origin + up};
        quad.colors = {0x7040ff40, 0x7040ff40, 0x7040ff40, 0x7040ff40};
        result.quads.insertLast(quad);
    }
    void append_destinations(editor::ScenePlan &inout result, const PresentationInput &in input) {
        array<Destination> candidates = destinations(input);
        if (input.region_results.length() != candidates.length() * 3 + 1) return;
        uint index = 0;
        while (index < candidates.length()) {
            Destination first_candidate = candidates[index];
            array<bool> rows(int(input.chamber_size.z) * 4, false);
            while (index < candidates.length() && candidates[index].group == first_candidate.group) {
                editor::RegionFact backing = input.region_results[index * 3 + 1];
                editor::RegionFact front = input.region_results[index * 3 + 2];
                editor::RegionFact probe = input.region_results[index * 3 + 3];
                if (backing.solid && front.inside && !front.any_solid && !front.occupied &&
                    !probe.embedded_occupied)
                    for (int row = candidates[index].height; row < candidates[index].height + 4; ++row)
                        rows[row - int(input.chamber_origin.z) * 4] = true;
                ++index;
            }
            for (uint row = 0; row < rows.length();) {
                if (!rows[row]) { ++row; continue; }
                uint end = row + 1;
                while (end < rows.length() && rows[end]) ++end;
                destination_quad(result, input, first_candidate, int(row) + int(input.chamber_origin.z) * 4,
                                 int(end) + int(input.chamber_origin.z) * 4);
                row = end;
            }
        }
    }

    editor::ScenePlan splat_scene(const editor::ItemInput &in input) {
        editor::ScenePlan result;
        editor::Model model;
        result.models.insertLast(model);
        return result;
    }

    editor::ScenePlan scene(const PresentationInput &in input) {
        editor::ScenePlan result;
        if (!is_dropper(input.item) || input.item.enabled()) {
            editor::Model model;
            if (is_dropper(input.item)) model.index = paint_type_index(input.item.property("PaintType", "erase"));
            result.models.insertLast(model);
        }
        if (!is_dropper(input.item) || !input.item.enabled() || input.partner.identity == 0) return result;
        append_destinations(result, input);
        if ((input.modes & 8) == 0) return result;
        editor::Pose endpoint = resolved(input.item, input.partner, input.terrain_hits,
                                         input.item.pose.normal.z == 0);
        editor::Vector start = surface(input.item.pose) - phase(input.item.pose);
        editor::Vector end = surface(endpoint) - phase(input.item.pose);
        if ((parseInt(input.item.saved("errors", "0")) & 15) != 0 ||
            (input.item.pose.normal.z == 0 &&
             ((input.region_results.length() != 0 && input.region_results[0].embedded_occupied) ||
              !feasible(input.item.pose, endpoint)))) {
            editor::Vector first = input.item.draw_position + editor::Vector(.5, .5, .5) - input.item.pose.normal * .5;
            editor::Vector last = input.partner.draw_position + editor::Vector(.5, .5, .5) -
                                  input.partner.pose.normal * .5 + phase(input.partner.pose) - phase(input.item.pose);
            editor::Guide error(first, last, 0xda1747f7); error.width = 3; error.error_link = true;
            result.guides.insertLast(error);
            return result;
        }
        uint color = (input.selected == input.item.identity || input.item.handle_state == 2 ||
                      input.selected == input.partner.identity || input.partner.handle_state == 2)
                         ? 0x80ffffff : 0x40ffffff;
        if (input.item.pose.normal.z != 0) {
            editor::Guide guide(start, end, color, true); guide.dash_pixels = 10;
            result.guides.insertLast(guide);
            return result;
        }
        if (input.item.saved("PaintTrajectoryValid", "") == "0") return result;
        double duration = parseFloat(input.item.saved("PaintDuration", "1"));
        double speed = parseFloat(input.item.saved("PaintSpeed", "1000"));
        if (input.item.saved("PaintTrajectoryValid", "") == "" && input.partner.enabled()) {
            editor::Vector delta = surface(endpoint) -
                                   (surface(input.item.pose) + input.item.pose.normal * .375);
            if (delta.z >= 0) return result;
            duration = sqrt(-delta.z * 256 / 600);
            speed = math::horizontal_length(delta) * 128 / duration;
        }
        editor::Vector velocity = input.item.pose.normal * (speed / 128);
        for (int index = 0; index < 21; index += 2) {
            double first_time = index * duration / 21, last_time = (index + 1) * duration / 21;
            editor::Vector first = start + velocity * first_time -
                                   editor::Vector(0, 0, first_time * first_time * 300 / 128);
            editor::Vector last = start + velocity * last_time -
                                  editor::Vector(0, 0, last_time * last_time * 300 / 128);
            editor::Guide guide(first, last, color); guide.width = 3; result.guides.insertLast(guide);
        }
        return result;
    }
}
