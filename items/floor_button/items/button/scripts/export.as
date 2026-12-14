namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) from "math";
}

namespace floor_button {
    int button_type_index(const string &in value) {
        const array<string> types = {"weighted", "cube", "sphere"};
        return types.find(value);
    }
    string resource(int subtype, const string &in suffix) {
        const array<string> names = {"weighted", "cube", "sphere"};
        return subtype >= 0 && subtype < 3 ? "floor_button.button:" + names[subtype] + suffix : "";
    }

    editor::SourceTemplate selected_template(const editor::ExportInput &in input) {
        string identity = resource(button_type_index(input.item.property("ButtonType", "weighted")), "_base");
        for (uint index = 0; index < input.templates.length(); ++index)
            if (input.templates[index].resource == identity) return input.templates[index];
        return editor::SourceTemplate();
    }

    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        for (int subtype = 0; subtype < 3; ++subtype)
            result.resources.insertLast(resource(subtype, "_base"));
        return result;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        int subtype = button_type_index(input.item.property("ButtonType", "weighted"));
        if (subtype < 0 || subtype > 2 || (input.item.subtype != -1 && input.item.subtype != subtype)) {
            result.diagnostic = "Floor button requires a consistent weighted, cube, or ball subtype.";
            return result;
        }
        if (input.incoming_channels.length() != 0) {
            result.diagnostic = "Floor button has no input signal.";
            return result;
        }
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_STANDARD" &&
                input.outgoing_channels[index] != "CONNECTION_TBEAM_POLARITY") {
                result.diagnostic = "Floor button requires a complete supported outgoing signal snapshot.";
                return result;
            }
        editor::SourceTemplate source = selected_template(input);
        if (source.resource == "") {
            result.diagnostic = "Floor button is missing its selected authored template.";
            return result;
        }
        append_surface(result, input, source);
        if (result.diagnostic != "") return result;
        append_collisions(result, input, source);
        if (input.outgoing_channels.length() != 0 && !input.has_routed_endpoints)
            result.required_evidence.insertLast("Floor button requires verified runtime indicator and antline integration.");
        if (input.item.render_angles != editor::Vector())
            result.required_evidence.insertLast("Floor button authored base geometry requires matching non-cardinal render angles.");
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        // Both face-color slots for a subtype use the same body instance.
        int subtype = button_type_index(input.item.property("ButtonType", "weighted"));
        InstanceDraft@ body = builder.instance(resource(subtype, "_body"), input.target,
                                                input.origin.x, input.origin.y, input.origin.z);
        body.orientation(int(input.item.pose.forward.x), int(input.item.pose.forward.y), int(input.item.pose.forward.z),
                         int(input.item.pose.normal.x), int(input.item.pose.normal.y), int(input.item.pose.normal.z));
        // sphere_body.vmf publishes through its self-fired user events; keep its internal press wiring intact.
        body.output_port("btn", subtype == 2 ? "OnUser2" : "OnPressed");
        body.output_port("btn", subtype == 2 ? "OnUser1" : "OnUnPressed");
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        int subtype = button_type_index(input.item.property("ButtonType", "weighted"));
        builder.bind_output("CONNECTION_STANDARD", true, input.target,
                            subtype == 2 ? "instance:btn;OnUser2" : "instance:btn;OnPressed");
        builder.bind_output("CONNECTION_STANDARD", false, input.target,
                            subtype == 2 ? "instance:btn;OnUser1" : "instance:btn;OnUnPressed");
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        int subtype = button_type_index(input.item.property("ButtonType", "weighted"));
        result.features.insertLast("FloorButton");
        if (subtype == 0) result.features.insertLast("WeightedButton");
        if (subtype == 1) result.features.insertLast("CubeButton");
        if (subtype == 2) result.features.insertLast("BallButton");
        if (subtype != 2) result.features.insertLast("ButtonAcceptsCube");
        if (subtype != 1) result.features.insertLast("ButtonAcceptsBall");
        return result;
    }
}
