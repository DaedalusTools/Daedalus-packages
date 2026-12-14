namespace security_camera {
editor::Definition target_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "camera_target";
        result.handle = editor::HANDLE_EIGHT_POSITIONS;
        result.invalid_surfaces = FLOOR_AND_CEILING_SURFACES;
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);
        result.render_color = 0xffeadd92;
        result.occupies_voxel = false;

        editor::Variant target;
        target.id = "aim_target";
        target.name = target.tooltip = "Camera Aim Target";
        target.in_palette = false;
        target.models.insertLast(editor::Asset("editor_contract:prev_target_handle_mdl"));
        result.variants.insertLast(target);
        return result;
    }
}
