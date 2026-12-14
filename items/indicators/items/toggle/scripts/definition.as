namespace indicators {
editor::Definition toggle_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.native_role = "indicator_toggle";
        result.target_name = "it";
        result.handle = editor::HANDLE_NONE;
        result.occupies_voxel = false;
        result.export_offset = editor::Vector(64, 64, 64);
        result.input_channels = {"CONNECTION_STANDARD"};
        result.instance_inputs.insertLast(input_port("instance:tog;FireUser2", "instance:tog;FireUser1"));
        return result;
    }
}
