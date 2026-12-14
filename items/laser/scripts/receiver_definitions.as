namespace laser_receiver {
    bool is_catcher(const string &in child) {
        return child == "catcher_center" || child == "catcher_offset";
    }

    bool is_offset(const string &in child) {
        return child == "catcher_offset" || child == "relay_offset";
    }

    editor::Definition definition(bool catcher, bool offset) {
        editor::Definition result;
        result.target_name = catcher ? "lc" : "lr";
        result.handle = editor::HANDLE_FIVE_POSITIONS;
        result.subdivides_mounting_surface = catcher;
        result.export_offset = editor::Vector(64, 64, 64);
        result.input_channels.insertLast("CONNECTION_STANDARD");
        result.output_channels.insertLast("CONNECTION_STANDARD");
        result.hidden_properties.insertLast("ConnectionCount");
        if (catcher && offset)
            result.subtype_property = "CatcherOrientation";
        else if (catcher)
            result.hidden_properties.insertLast("CatcherOrientation");
        const array<string> directions = {"west", "north", "east", "south"};
        const array<string> labels = {"Default", "West", "North", "East", "South"};
        for (int index = 0; index < (catcher ? 5 : 1); ++index) {
            editor::Variant variant;
            variant.id = index == 0 ? "standard" : offset ? directions[index - 1] : "alternate_" + index;
            variant.name = variant.tooltip = catcher ? "Laser Catcher" : "Laser Relay";
            if (catcher && offset)
                variant.name = variant.tooltip = labels[index];
            variant.icon = catcher ? "laser:laser_catcher_icon" : "laser:laser_relay_icon";
            variant.in_palette = !offset && index == 0;
            string model;
            if (catcher)
                model = !offset ? "laser.catcher_center:prev_laserrecc_mdl" : index == 0 ? "laser.catcher_offset:prev_laserrecw_mdl" :
                        "laser:catcher_" + directions[index - 1] + "_model";
            else
                model = offset ? "laser.relay_offset:prev_laserrelay_mdl" : "laser.relay_center:prev_laserrelayc_mdl";
            variant.models.insertLast(editor::Asset(model));
            if (!catcher && !offset) {
                variant.animations = {editor::Field("ANIM_IDLE", "0"),
                                      editor::Field("ANIM_EDITING_ACTIVATE", "1"),
                                      editor::Field("ANIM_EDITING_DEACTIVATE", "2")};
                variant.sounds = {editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
                                  editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
                                  editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
                                  editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")};
            }
            result.variants.insertLast(variant);
        }
        laser::add_mounted_voxels(result, offset);
        laser::add_connection_points(result, offset);
        if (!offset)
            for (int index = 4; index < 6; ++index) {
                editor::ConnectionPoint point = result.connection_points[index];
                result.connection_points[index] = result.connection_points[index + 2];
                result.connection_points[index + 2] = point;
            }
        return result;
    }

    editor::Definition catcher_center_definition(const editor::ItemInput &in input) { return definition(true, false); }
    editor::Definition catcher_offset_definition(const editor::ItemInput &in input) { return definition(true, true); }
    editor::Definition relay_center_definition(const editor::ItemInput &in input) { return definition(false, false); }
    editor::Definition relay_offset_definition(const editor::ItemInput &in input) { return definition(false, true); }
}
