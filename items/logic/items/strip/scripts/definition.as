namespace logic_gate {
    enum DefinitionConstants {
        CELL_EDGE = 8,
        CONNECTION_OUTSIDE = -1,
        SIGNAGE_INSIDE = 2,
        SIGNAGE_FAR = 5,
        SIGNAGE_OUTSIDE = 9,
        SIGNAGE_BEYOND = -2,
        CONNECTION_PRIORITY_INNER = 0,
        CONNECTION_PRIORITY_OUTER = 1
    }

    void add_variant(editor::Definition &inout result, const string &in id, const string &in operation,
                     const string &in name, const string &in tooltip, const string &in icon,
                     const string &in model) {
        editor::Variant variant;
        variant.id = id;
        variant.name = name;
        variant.tooltip = tooltip;
        variant.icon = "logic.strip:" + icon;
        variant.models.insertLast(editor::Asset(model));
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceButton"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandButton"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseButton"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveButton")
        };
        result.variants.insertLast(variant);
    }

    void add_connection_point(editor::Definition &inout result, const editor::Vector &in position,
                              const editor::Vector &in direction, const editor::Vector &in signage,
                              int priority = CONNECTION_PRIORITY_INNER, int group = 0) {
        editor::ConnectionPoint point;
        point.position = position;
        point.direction = direction;
        point.signage_offset = signage;
        point.priority = priority;
        point.group = group;
        result.connection_points.insertLast(point);
    }

    void add_strip_points(editor::Definition &inout result) {
        add_connection_point(result, editor::Vector(2, 1, 0), editor::Vector(1, 0, 0), editor::Vector(1, 0, 0),
                             CONNECTION_PRIORITY_OUTER, 0);
        add_connection_point(result, editor::Vector(2, 3, 0), editor::Vector(1, 0, 0), editor::Vector(1, 2, 0),
                             CONNECTION_PRIORITY_INNER, 0);
        add_connection_point(result, editor::Vector(2, 4, 0), editor::Vector(1, 0, 0), editor::Vector(1, 5, 0),
                             CONNECTION_PRIORITY_INNER, 0);
        add_connection_point(result, editor::Vector(2, 6, 0), editor::Vector(1, 0, 0), editor::Vector(1, 7, 0),
                             CONNECTION_PRIORITY_OUTER, 0);
        add_connection_point(result, editor::Vector(5, 1, 0), editor::Vector(-1, 0, 0), editor::Vector(6, 0, 0),
                             CONNECTION_PRIORITY_OUTER, 1);
        add_connection_point(result, editor::Vector(5, 3, 0), editor::Vector(-1, 0, 0), editor::Vector(6, 2, 0),
                             CONNECTION_PRIORITY_INNER, 1);
        add_connection_point(result, editor::Vector(5, 4, 0), editor::Vector(-1, 0, 0), editor::Vector(6, 5, 0),
                             CONNECTION_PRIORITY_INNER, 1);
        add_connection_point(result, editor::Vector(5, 6, 0), editor::Vector(-1, 0, 0), editor::Vector(6, 7, 0),
                             CONNECTION_PRIORITY_OUTER, 1);
        add_connection_point(result, editor::Vector(4, CONNECTION_OUTSIDE, 0), editor::Vector(0, 1, 0),
                             editor::Vector(3, SIGNAGE_BEYOND, 0), CONNECTION_PRIORITY_OUTER, 2);
        add_connection_point(result, editor::Vector(4, CELL_EDGE, 0), editor::Vector(0, -1, 0),
                             editor::Vector(3, SIGNAGE_OUTSIDE, 0), CONNECTION_PRIORITY_OUTER, 3);
    }

    editor::Definition strip_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "lg";
        result.handle = editor::HANDLE_EIGHT_POSITIONS;
        result.subtype_property = "GateOperation";
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);
        result.input_channels = {"CONNECTION_STANDARD"};
        result.output_channels = {"CONNECTION_STANDARD"};
        result.hidden_properties = {"GateOperation", "ConnectionCount"};

        const array<string> operations = {"AND", "OR", "NOT"};
        const array<string> variants = {"and", "or", "not"};
        const array<string> strip_icons = {"strip_and_icon", "strip_or_icon", "strip_not_icon"};
        const array<string> models = {
            "logic:strip_and_model",
            "logic:strip_or_model",
            "logic:strip_not_model"
        };
        const array<string> labels = {"Logic Strip AND", "Logic Strip OR", "Logic Strip NOT"};
        const array<string> tooltips = {"LOGIC STRIP AND", "LOGIC STRIP OR", "LOGIC STRIP NOT"};
        for (uint index = 0; index < 3; ++index) {
            add_variant(result, variants[index], operations[index], labels[index], tooltips[index],
                        strip_icons[index], models[index]);
        }
        add_strip_points(result);
        return result;
    }
}
