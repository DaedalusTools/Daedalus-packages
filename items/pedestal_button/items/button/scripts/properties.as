import bool is_valid_delay(int64) from "timer";
import string style_at(double, double, double) from "clean";

namespace pedestal_button {
    // Timer choices are no reset or 3 to 30 seconds.
    editor::EditPlan property_changed(const editor::PropertyInput &in input) {
        editor::EditPlan result;
        if (input.property == "TimerDelay" && !is_valid_delay(parseInt(input.item.property("TimerDelay"))))
            result.diagnostic = "Choose no reset or 3 to 30 seconds.";
        return result;
    }

    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "TimerDelay")
            result.control = "timer";
        else
            result.control = "none";
        return result;
    }

    string appearance_at(double world_x, double world_y, double world_z) {
        return style_at(world_x, world_y, world_z);
    }
}
