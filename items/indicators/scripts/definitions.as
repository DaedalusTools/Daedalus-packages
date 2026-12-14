namespace indicators {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "TimerDelay") {
            result.control = "timer";
        } else {
            result.control = "none";
        }
        return result;
    }

    editor::InstanceInput input_port(const string &in activate, const string &in deactivate) {
        editor::InstanceInput result;
        result.channel = "CONNECTION_STANDARD";
        result.activate.insertLast(editor::Field(activate, ""));
        result.deactivate.insertLast(editor::Field(deactivate, ""));
        return result;
    }




    editor::InstanceParameters panel_parameters(const editor::Item &in item) {
        editor::InstanceParameters result;
        result.values.insertLast(editor::Field("$indicator_name", "-"));
        result.values.insertLast(editor::Field("$is_timer", item.property("IsTimer", "0")));
        result.values.insertLast(editor::Field("$timer_delay", item.property("TimerDelay", "3")));
        return result;
    }


}
