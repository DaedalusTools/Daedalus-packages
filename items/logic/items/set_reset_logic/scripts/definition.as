namespace set_reset_logic {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (!(input.property == "StartEnabled"))
            result.control = "none";
        return result;
    }

    enum DefinitionConstants {
        CELL_EDGE = 8,
        CONNECTION_OUTSIDE = -1,
        SIGNAGE_INSIDE = 2,
        SIGNAGE_FAR = 5,
        SIGNAGE_OUTSIDE = 9,
        SIGNAGE_BEYOND = -2
    }

    void add_variant(editor::Definition &inout result, const string &in id, const string &in name,
                     const string &in icon, const string &in model) {
        editor::Variant variant;
        variant.id = id;
        variant.name = variant.tooltip = name;
        variant.icon = "logic.set_reset_logic:" + icon;
        variant.models.insertLast(editor::Asset(model));
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceButton"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandButton"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseButton"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveButton")
        };
        result.variants.insertLast(variant);
    }

    void add_connection_point(editor::Definition &inout result, const editor::Vector &in direction,
                              const editor::Vector &in position, const editor::Vector &in signage,
                              int priority = 0, int group = 0) {
        editor::ConnectionPoint point;
        point.direction = direction;
        point.position = position;
        point.signage_offset = signage;
        point.priority = priority;
        point.group = group;
        result.connection_points.insertLast(point);
    }

    void add_strip_points(editor::Definition &inout result) {
        add_connection_point(result, editor::Vector(1, 0, 0), editor::Vector(2, 1, 0), editor::Vector(1, 0, 0), 1, 0);
        add_connection_point(result, editor::Vector(1, 0, 0), editor::Vector(2, 3, 0), editor::Vector(1, 2, 0), 0, 0);
        add_connection_point(result, editor::Vector(1, 0, 0), editor::Vector(2, 4, 0), editor::Vector(1, 5, 0), 0, 0);
        add_connection_point(result, editor::Vector(1, 0, 0), editor::Vector(2, 6, 0), editor::Vector(1, 7, 0), 1, 0);
        add_connection_point(result, editor::Vector(-1, 0, 0), editor::Vector(5, 1, 0), editor::Vector(6, 0, 0), 1, 1);
        add_connection_point(result, editor::Vector(-1, 0, 0), editor::Vector(5, 3, 0), editor::Vector(6, 2, 0), 0, 1);
        add_connection_point(result, editor::Vector(-1, 0, 0), editor::Vector(5, 4, 0), editor::Vector(6, 5, 0), 0, 1);
        add_connection_point(result, editor::Vector(-1, 0, 0), editor::Vector(5, 6, 0), editor::Vector(6, 7, 0), 1, 1);
        add_connection_point(result, editor::Vector(0, 1, 0), editor::Vector(4, CONNECTION_OUTSIDE, 0),
                             editor::Vector(3, SIGNAGE_BEYOND, 0), 1, 2);
        add_connection_point(result, editor::Vector(0, -1, 0), editor::Vector(4, CELL_EDGE, 0),
                             editor::Vector(3, SIGNAGE_OUTSIDE, 0), 1, 3);
    }

    editor::Definition strip_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "tsdual";
        result.handle = editor::HANDLE_EIGHT_POSITIONS;
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);
        // input_ab/editoritems.txt authors these subtype values and A/B ports.
        result.subtype_property = "InputRole";
        result.input_channels = {"CONNECTION_STANDARD", "A", "B"};
        result.output_channels.insertLast("CONNECTION_STANDARD");

        add_variant(result, "input_a", "Input A", "input_a_icon", "logic:strip_input_a_model");
        add_variant(result, "input_b", "Input B", "input_b_icon", "logic:strip_input_b_model");
        add_variant(result, "latch", "Set/Reset Latch", "latch_icon", "logic:strip_latch_model");
        add_strip_points(result);
        return result;
    }
}
