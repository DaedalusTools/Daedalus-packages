namespace cube {

    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan plan;
        if (input.item.hidden)
            return plan;
        editor::Model model;
        model.index = input.item.enabled() && (input.modes & 32) != 0 ? 1 : 0;
        model.absolute_angles = true;
        model.angles = editor::Vector(
            input.item.angles.x + round(input.item.render_angles.x),
            input.item.angles.y + round(input.item.render_angles.y),
            input.item.angles.z + round(input.item.render_angles.z));
        plan.models.insertLast(model);

        if ((input.modes & 8) == 0 || input.partner.identity == 0)
            return plan;
        editor::Vector center(0.5, 0.5, 0.5);
        if (!input.item.enabled()) {
            if (input.item.property("CubeType") != "reflection" || !input.is_hovered)
                return plan;
            double radius = input.viewport_width > input.viewport_height ? input.viewport_width : input.viewport_height;
            double yaw = (input.item.angles.y + input.item.render_angles.y) * math::radians_per_degree();
            editor::Vector direction(-radius * cos(yaw), -radius * sin(yaw), 0);
            editor::Vector origin = input.item.draw_position + editor::Vector(0.5, 0.5, 0.1625);
            plan.guides.insertLast(editor::Guide(origin + direction * 0.0095,
                                                 origin + direction, 0x6e1818e1));
            return plan;
        }
        bool selected = input.selected == input.item.identity || input.item.handle_state == 2 ||
                        input.selected == input.partner.identity || input.partner.handle_state == 2;
        uint color = selected ? 0x8073e1e1 : 0x4b737373;
        editor::Vector origin = input.partner.pose.cell + center;
        editor::Vector last = input.item.draw_position + center;
        editor::Vector delta = last - origin;
        double distance = math::vector_length(delta);
        editor::Vector first = distance > 0.3674479453807368
            ? origin + delta * (0.3674479453807368 / distance) : last;
        if (input.item.saved("CubeObstructed", "0") == "0") {
            plan.guides.insertLast(editor::Guide(first, last, color));
            return plan;
        }
        string encoded = input.item.saved("CubeObstructionCell");
        int first_space = encoded.findFirst(" ");
        int second_space = encoded.findFirst(" ", first_space + 1);
        editor::Vector obstruction(parseFloat(encoded.substr(0, first_space)),
                                   parseFloat(encoded.substr(first_space + 1, second_space - first_space - 1)),
                                   parseFloat(encoded.substr(second_space + 1)));
        editor::Vector hit = obstruction + center + input.item.pose.normal *
            (parseFloat(input.item.saved("CubeObstructionFraction")) - 0.15);
        plan.guides.insertLast(editor::Guide(first, hit, color));
        plan.guides.insertLast(editor::Guide(hit, last, color, true));
        editor::Vector lateral = input.item.pose.forward.cross(input.item.pose.normal) * 0.15;
        editor::Vector tangent = input.item.pose.forward * 0.15;
        plan.guides.insertLast(editor::Guide(hit + lateral + tangent, hit - lateral - tangent, color));
        plan.guides.insertLast(editor::Guide(hit + lateral - tangent, hit - lateral + tangent, color));
        return plan;
    }

    editor::AnimationPlan animation(const editor::AnimationInput &in input) {
        editor::AnimationPlan plan;
        plan.editing = input.was_editing; plan.enabled = input.was_enabled; plan.visible = input.was_visible;
        bool enabled = input.enabled && !input.preview;
        if (input.initialized) {
            plan.editing = false; plan.enabled = false; plan.visible = true;
            if (input.restored) {
                plan.enabled = enabled;
                if (enabled)
                    plan.append("replace", input.sequences[editor::ANIM_FALLING_IDLE]);
            }
        }
        if (!input.available)
            return plan;
        if (plan.enabled != enabled) {
            bool vertical = input.active_event == editor::ANIM_EDITING_ACTIVATE ||
                            input.active_event == editor::ANIM_FALLING_EDITING_ACTIVATE ||
                            input.active_event == editor::ANIM_GROUND_TO_FALLING_EDITING ||
                            input.active_event == editor::ANIM_FALLING_TO_GROUND_EDITING;
            int event = enabled
                ? (vertical ? editor::ANIM_GROUND_TO_FALLING_EDITING : editor::ANIM_GROUND_TO_FALLING)
                : (vertical ? editor::ANIM_FALLING_TO_GROUND_EDITING : editor::ANIM_FALLING_TO_GROUND);
            plan.append("clear_pending");
            if (event != input.active_event)
                plan.append("enqueue", input.sequences[event]);
            plan.enabled = enabled;
        }
        if (plan.editing != input.editing) {
            int event = enabled
                ? (input.editing ? editor::ANIM_FALLING_EDITING_ACTIVATE : editor::ANIM_FALLING_EDITING_DEACTIVATE)
                : (input.editing ? editor::ANIM_EDITING_ACTIVATE : editor::ANIM_EDITING_DEACTIVATE);
            plan.append(input.editing ? "replace" : "enqueue", input.sequences[event]);
            plan.editing = input.editing;
        }
        return plan;
    }

    editor::BooleanResult animation_completed(const editor::AnimationCompletion &in input) {
        editor::BooleanResult result;
        result.value = input.visible;
        return result;
    }

    // Enabled droppers hide the inherited cube handle.
    editor::HandlePlan handles(const editor::HandleInput &in input) {
        editor::HandlePlan result;
        bool enabled = input.item.property("DropperEnabled", "1") != "0";
        result.handle = enabled ? int(editor::HANDLE_NONE) :
                        (input.item.property("CubeType") == "reflection" ? int(editor::HANDLE_THIRTY_SIX_DIRECTIONS) : input.default_handle);
        result.state = enabled && input.requested_state <= 2 ? input.requested_state + 9 : input.requested_state;
        return result;
    }

    // Replace inherited error bits 0-3 with this item's collision result.
    editor::ValidationPlan validate(const editor::ValidationInput &in input) {
        editor::ValidationPlan result;
        result.errors = input.errors & ~15;
        bool invalid = input.collision;
        for (uint i = 0; i < input.solids.length() && !invalid; ++i)
            invalid = input.solids[i].solid != input.solids[i].expected;
        if (invalid)
            result.errors |= 1;
        return result;
    }
}
