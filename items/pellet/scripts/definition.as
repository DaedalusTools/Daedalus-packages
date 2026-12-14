namespace pellet_shared {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "TimerDelay") {
            result.control = "timer";
        } else if (!(input.property == "AutoRespawn" || input.property == "StartEnabled")) {
            result.control = "none";
        }
        return result;
    }

    int timer_delay(const editor::Item &in item) {
        return int(parseInt(item.property("TimerDelay", "0")));
    }

    bool has_infinite_timer(int timer) {
        return timer == 0 || timer > 30;
    }

    bool has_timed_timer(int timer) {
        return timer > 0 && timer <= 30;
    }

    array<editor::Field> editor_sounds(const string &in created, const string &in editing_activate,
                                       const string &in editing_deactivate, const string &in deleted) {
        return {
            editor::Field("SOUND_CREATED", created),
            editor::Field("SOUND_EDITING_ACTIVATE", editing_activate),
            editor::Field("SOUND_EDITING_DEACTIVATE", editing_deactivate),
            editor::Field("SOUND_DELETED", deleted)
        };
    }

    editor::Variant editor_variant(const string &in id, const string &in name, const string &in tooltip,
                                    const string &in icon, const string &in model,
                                    const array<editor::Field> &in sounds, bool in_palette = true) {
        editor::Variant result;
        result.id = id;
        result.name = name;
        result.tooltip = tooltip;
        result.icon = icon;
        result.in_palette = in_palette;
        result.models.insertLast(editor::Asset(model));
        result.sounds = sounds;
        return result;
    }

    editor::OccupancyPlan occupancy(const editor::OccupancyInput &in input) {
        editor::OccupancyPlan result;
        result.replace_voxels = true;
        editor::OccupiedVoxel voxel;
        voxel.position = input.item.pose.cell;
        voxel.anchor = true;
        voxel.collide_type = 0;
        voxel.collide_against = 0;
        result.voxels.insertLast(voxel);
        return result;
    }

    editor::FeaturePlan features(const string &in first, const string &in second = "") {
        editor::FeaturePlan result;
        result.features.insertLast(first);
        if (second != "") result.features.insertLast(second);
        return result;
    }
}
