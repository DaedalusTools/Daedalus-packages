namespace placement_helper {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (!(input.property == "StartEnabled"))
            result.control = "none";
        return result;
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.native_role = "placement_helper";
        result.target_name = "ph";
        result.handle = editor::HANDLE_NONE;
        result.occupies_voxel = false;
        result.export_offset = editor::Vector(64, 64, 64);
        result.input_channels = {"CONNECTION_STANDARD"};

        editor::InstanceInput port;
        port.channel = "CONNECTION_STANDARD";
        port.activate.insertLast(editor::Field("instance:helper;Enable", ""));
        port.deactivate.insertLast(editor::Field("instance:helper;Disable", ""));
        result.instance_inputs.insertLast(port);
        return result;
    }
}
