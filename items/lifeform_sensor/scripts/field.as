namespace lifeform_sensor {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "HazardType") {
            result.feedback = "focus";
        } else if (!(input.property == "StartEnabled")) {
            result.control = "none";
        }
        return result;
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.subtype_property = "HazardType";
        result.target_name = "pro_lfs";
        result.handle = editor::HANDLE_SIX_POSITIONS;
        result.facing = editor::FACING_HORIZONTAL;
        result.export_offset = editor::Vector(64, 64, 64);
        result.input_channels.insertLast("CONNECTION_STANDARD");
        result.hidden_properties.insertLast("ConnectionCount");

        editor::Variant sensor;
        sensor.id = "sensor";
        sensor.name = sensor.tooltip = "Lifeform Sensor";
        sensor.icon = "lifeform_sensor.sensor:sensor_icon";
        sensor.models.insertLast(editor::Asset("lifeform_sensor:sensor_mdl"));
        sensor.sounds.insertLast(editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"));
        sensor.sounds.insertLast(editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"));
        sensor.sounds.insertLast(editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"));
        sensor.sounds.insertLast(editor::Field("SOUND_DELETED", "P2Editor.RemoveOther"));
        result.variants.insertLast(sensor);

        for (int side = 0; side < 2; ++side)
            for (int slot = 0; slot < 4; ++slot) {
                editor::ConnectionPoint point;
                point.position = editor::Vector(side == 0 ? 2 : 5, slot * 2, 0);
                point.direction = editor::Vector(side == 0 ? 1 : -1, 0, 0);
                point.signage_offset = editor::Vector(side == 0 ? 1 : 6, slot * 2 + 1, 0);
                result.connection_points.insertLast(point);
            }
        return result;
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        result.features = {"Fizzler"};
        return result;
    }
}
