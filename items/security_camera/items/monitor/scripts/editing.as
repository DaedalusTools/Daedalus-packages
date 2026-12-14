namespace security_camera_monitor {
    editor::EditPlan chamber_mode(const editor::ChamberModeInput &in input) {
        editor::EditPlan result;
        result.property(input.item.identity, "CoopMode", input.cooperative ? "1" : "0");
        return result;
    }
}
