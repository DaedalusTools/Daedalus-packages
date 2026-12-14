namespace faith_plate {
    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        editor::Model model; result.models.insertLast(model);
        if (is_target(input.item) || input.partner.identity == 0 || (input.modes & 8) == 0) return result;
        bool selected = input.selected == input.item.identity || input.selected == input.partner.identity;
        if ((input.modes & 4) != 0 && !selected) return result;
        if (input.item.pose.cell == input.partner.pose.cell && input.item.pose.normal == input.partner.pose.normal)
            return result;
        editor::Vector start = surface(input.item), end = surface(input.partner) +
                             phase(input.partner.pose) - phase(input.item.pose);
        if (input.item.saved("Error3", "0") != "0" || (parseInt(input.item.saved("errors", "0")) & 8) != 0) {
            editor::Guide error(start, end, 0xda1747f7); error.width = 3; error.error_link = true;
            result.guides.insertLast(error); return result;
        }
        if (projection_aligned(input.item, input.partner)) {
            editor::Guide state; state.state_call = true; result.guides.insertLast(state);
            editor::Vector finish = control(input.item, input.partner, true) - phase(input.item.pose);
            editor::Guide dashed(start, finish, 0xff635b55, true);
            dashed.width = 3; dashed.gradient = true; dashed.end_color = 0x225e5e5e;
            result.guides.insertLast(dashed);
            editor::Guide solid(start, finish, 0xbccbbeb1);
            solid.width = 3; solid.gradient = true; solid.end_color = 0x26b3aba3;
            result.guides.insertLast(solid); result.guides.insertLast(state);
            return result;
        }
        // Alternate preview samples across the 21 ballistic segments.
        editor::Vector delta = (end - start) * editor::CELL_SIZE;
        float duration = math::max(128.0f, float(math::vector_length(delta))) /
                         float(parseFloat(input.item.property("CatapultSpeed", "500")));
        editor::Vector velocity = delta * (1.0f / duration / editor::CELL_SIZE) +
                                  editor::Vector(0, 0, duration * 300 / editor::CELL_SIZE);
        uint color = 0x4bffffff;
        if (selected) color = (input.modes & 4) != 0 ? 0x64ffffff : 0xffffffff;
        for (int index = 0; index < 21; index += 2) {
            float first_time = index * duration / 21, last_time = (index + 1) * duration / 21;
            editor::Vector first = start + velocity * first_time -
                                   editor::Vector(0, 0, first_time * .5 * first_time * GRAVITY / editor::CELL_SIZE);
            editor::Vector last = start + velocity * last_time -
                                  editor::Vector(0, 0, last_time * .5 * last_time * GRAVITY / editor::CELL_SIZE);
            editor::Guide guide(first, last, color); guide.width = 3; result.guides.insertLast(guide);
        }
        return result;
    }
}
