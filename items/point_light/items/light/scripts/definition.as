namespace point_light {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.native_role = "point_light";
        result.map_service_role = "automatic_light";
        result.target_name = "plight";
        result.handle = editor::HANDLE_NONE;
        result.occupies_voxel = false;
        result.export_offset = editor::Vector(64, 64, 64);
        return result;
    }
}
