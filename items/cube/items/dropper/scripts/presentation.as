namespace dropper {
    // Playback owns disappearance visibility
    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan plan;
        if (!input.item.hidden && (input.item.enabled() || (input.modes & 32) == 0)) {
            editor::Model model;
            plan.models.insertLast(model);
        }
        return plan;
    }

    editor::AnimationPlan animation(const editor::AnimationInput &in input) {
        editor::AnimationPlan plan;
        plan.editing = input.was_editing; plan.enabled = input.was_enabled; plan.visible = input.was_visible;
        if (input.initialized) {
            plan.editing = false; plan.enabled = false; plan.visible = false;
            if (input.restored) {
                plan.enabled = input.enabled;
                plan.visible = input.enabled;
            }
        }
        if (!input.available)
            return plan;
        if (plan.enabled != input.enabled) {
            plan.append("replace", input.sequences[input.enabled ? editor::ANIM_REAPPEAR : editor::ANIM_DISAPPEAR],
                        input.identity, !input.enabled, 0);
            plan.visible = true;
            plan.enabled = input.enabled;
        }
        if (plan.editing != input.editing) {
            plan.append(input.editing ? "replace" : "enqueue",
                        input.sequences[input.editing ? editor::ANIM_EDITING_ACTIVATE : editor::ANIM_EDITING_DEACTIVATE]);
            plan.editing = input.editing;
        }
        return plan;
    }

    editor::BooleanResult animation_completed(const editor::AnimationCompletion &in input) {
        editor::BooleanResult result;
        result.value = input.visible && !(input.hide_on_completion && input.argument == 0);
        return result;
    }

    class ValidationInput {
        editor::Item item;
        uint errors = 0;
        int standard_inputs = 0;
    }

    editor::ValidationPlan validate(const ValidationInput &in input) {
        editor::ValidationPlan result;
        if (!input.item.enabled())
            return result;
        result.errors = input.errors & ~16;
        if (input.item.enabled() && input.standard_inputs == 0 &&
            (input.item.property("AutoDrop", "1") == "0" || input.item.property("AutoRespawn", "1") == "0"))
            result.errors |= 16;
        return result;
    }

    editor::IndicatorPlan indicator(const editor::IndicatorInput &in input) {
        editor::IndicatorPlan result;
        result.mode = input.timed && input.standard_inputs == 1 ? 2 : input.ordinary_mode;
        return result;
    }
}
