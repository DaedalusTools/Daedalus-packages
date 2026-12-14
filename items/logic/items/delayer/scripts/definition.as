namespace logic_delayer {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "TimerDelay") {
            result.control = "timer";
        } else if (!(input.property == "UseFractionalTiming")) {
            result.control = "none";
        }
        return result;
    }

    enum LogicDelayerEditorConstants {
        CONNECTION_EDGE = 8,
        STRIP_CONNECTION_NEAR = 1,
        STRIP_CONNECTION_MIDDLE_NEAR = 3,
        STRIP_CONNECTION_MIDDLE_FAR = 4,
        STRIP_CONNECTION_FAR = 6,
        STRIP_SIGNAGE_NEAR = 0,
        STRIP_SIGNAGE_MIDDLE_NEAR = 2,
        STRIP_SIGNAGE_MIDDLE_FAR = 5,
        STRIP_SIGNAGE_FAR = 7,
        CONNECTION_POINT_OUTSIDE = -1,
        CONNECTION_SIGNAGE_OUTSIDE = 9,
        CONNECTION_PRIORITY_OUTER = 1,
        CONNECTION_PRIORITY_INNER = 0
    }

    void add_variant(editor::Definition &inout result, const string &in mode, const string &in label,
                     const string &in tooltip, const string &in icon, const string &in selection_model) {
        editor::Variant variant;
        variant.id = mode;
        variant.name = label;
        variant.tooltip = tooltip;
        variant.icon = "logic.delayer:" + icon;
        variant.models.insertLast(editor::Asset(selection_model));
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
        result.variants.insertLast(variant);
    }

    void add_connection_point(editor::Definition &inout result, const editor::Vector &in position,
                              const editor::Vector &in direction, const editor::Vector &in signage_offset,
                              int priority, int group = 0) {
        editor::ConnectionPoint point;
        point.position = position;
        point.direction = direction;
        point.signage_offset = signage_offset;
        point.priority = priority;
        point.group = group;
        result.connection_points.insertLast(point);
    }

    void add_strip_connections(editor::Definition &inout result) {
        for (int slot = 0; slot < 4; ++slot) {
            const int position_y = slot == 0 ? STRIP_CONNECTION_NEAR : slot == 1 ? STRIP_CONNECTION_MIDDLE_NEAR
                                                   : slot == 2 ? STRIP_CONNECTION_MIDDLE_FAR : STRIP_CONNECTION_FAR;
            const int signage_y = slot == 0 ? STRIP_SIGNAGE_NEAR : slot == 1 ? STRIP_SIGNAGE_MIDDLE_NEAR
                                                   : slot == 2 ? STRIP_SIGNAGE_MIDDLE_FAR : STRIP_SIGNAGE_FAR;
            const int priority = slot == 0 || slot == 3 ? CONNECTION_PRIORITY_OUTER : CONNECTION_PRIORITY_INNER;
            add_connection_point(result, editor::Vector(2, position_y, 0), editor::Vector(1, 0, 0),
                                 editor::Vector(1, signage_y, 0), priority, 0);
        }
        for (int slot = 0; slot < 4; ++slot) {
            const int position_y = slot == 0 ? STRIP_CONNECTION_NEAR : slot == 1 ? STRIP_CONNECTION_MIDDLE_NEAR
                                                   : slot == 2 ? STRIP_CONNECTION_MIDDLE_FAR : STRIP_CONNECTION_FAR;
            const int signage_y = slot == 0 ? STRIP_SIGNAGE_NEAR : slot == 1 ? STRIP_SIGNAGE_MIDDLE_NEAR
                                                   : slot == 2 ? STRIP_SIGNAGE_MIDDLE_FAR : STRIP_SIGNAGE_FAR;
            const int priority = slot == 0 || slot == 3 ? CONNECTION_PRIORITY_OUTER : CONNECTION_PRIORITY_INNER;
            add_connection_point(result, editor::Vector(5, position_y, 0), editor::Vector(-1, 0, 0),
                                 editor::Vector(6, signage_y, 0), priority, 1);
        }
        add_connection_point(result, editor::Vector(4, CONNECTION_POINT_OUTSIDE, 0), editor::Vector(0, 1, 0),
                             editor::Vector(3, -STRIP_SIGNAGE_MIDDLE_NEAR, 0), CONNECTION_PRIORITY_OUTER, 2);
        add_connection_point(result, editor::Vector(4, CONNECTION_EDGE, 0), editor::Vector(0, -1, 0),
                             editor::Vector(3, CONNECTION_SIGNAGE_OUTSIDE, 0), CONNECTION_PRIORITY_OUTER, 3);
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "delay";
        result.handle = editor::HANDLE_EIGHT_POSITIONS;
        result.subtype_property = "DelayMode";
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);
        result.input_channels.insertLast("CONNECTION_STANDARD");
        result.output_channels.insertLast("CONNECTION_STANDARD");
        result.hidden_properties = {"ConnectionCount", "DelayMode"};

        add_variant(result, "both", "Delayer (Both)", "DELAYER - BOTH", "both_icon",
                    "logic:strip_both_model");
        add_variant(result, "rising", "Activation Delayer", "ON DELAYER", "rising_icon",
                    "logic:strip_rising_model");
        add_variant(result, "falling", "Shutdown Delayer", "OFF DELAYER", "falling_icon",
                    "logic:strip_falling_model");
        add_strip_connections(result);
        return result;
    }
}
