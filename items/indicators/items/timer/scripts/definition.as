namespace indicators {
editor::Definition timer_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.native_role = "indicator_timer";
        result.target_name = "ip";
        result.handle = editor::HANDLE_NONE;
        result.occupies_voxel = false;
        result.export_offset = editor::Vector(64, 64, 64);
        result.input_channels = {"CONNECTION_STANDARD"};
        result.instance_inputs.insertLast(input_port("instance:pan;Start", "instance:pan;Reset"));
        return result;
    }
}
