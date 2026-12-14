namespace fizz_out_relay {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "TimerDelay") {
            result.control = "timer";
        } else {
            result.control = "none";
        }
        return result;
    }

    editor::Vector item_origin(const editor::Item &in item) {
        return (item.pose.cell + editor::Vector(0.5, 0.5, 0.5) + item.pose.offset) * 128;
    }

    editor::Vector phase_offset(const editor::Item &in item) {
        return editor::Vector(item.pose.phase_x, item.pose.phase_y, item.pose.phase_z) * 32;
    }

    editor::Vector absolute_item_origin(const editor::Item &in item) {
        return item_origin(item) + phase_offset(item);
    }

    bool relay_matches_sensor(const editor::Item &in relay, const editor::SpatialItem &in sensor) {
        // Match relay origin and normal after restoring each item's grid phase.
        editor::Vector relay_position = absolute_item_origin(relay);
        editor::Vector sensor_position = absolute_item_origin(sensor.item);
        if (relay.pose.normal == sensor.item.pose.normal && relay_position == sensor_position)
            return true;

        for (uint index = 0; index < sensor.field_spans.length(); ++index) {
            editor::FieldSpan span = sensor.field_spans[index];
            editor::Vector phase = phase_offset(sensor.item);
            editor::Vector near_endpoint = (sensor.item.pose.normal.x + sensor.item.pose.normal.y +
                                            sensor.item.pose.normal.z) > 0
                                               ? span.minimum + phase
                                               : span.maximum + phase;
            editor::Vector far_endpoint = (sensor.item.pose.normal.x + sensor.item.pose.normal.y +
                                           sensor.item.pose.normal.z) > 0
                                              ? span.maximum + phase
                                              : span.minimum + phase;
            if ((relay.pose.normal == sensor.item.pose.normal && relay_position == near_endpoint) ||
                (relay.pose.normal == sensor.item.pose.normal * -1 && relay_position == far_endpoint))
                return true;
        }
        return false;
    }

    editor::SpatialItem associated_sensor(const editor::ExportInput &in input, bool &out ambiguous) {
        editor::SpatialItem result;
        ambiguous = false;
        for (uint index = 0; index < input.spatial_items.length(); ++index) {
            editor::SpatialItem candidate = input.spatial_items[index];
            if (candidate.item.type != "lifeform_sensor.sensor" ||
                !relay_matches_sensor(input.item, candidate))
                continue;
            if (result.item.identity != 0) {
                ambiguous = true;
                return editor::SpatialItem();
            }
            result = candidate;
        }
        return result;
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        return editor::EditPlan();
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = true;
        return result;
    }

    editor::OccupancyPlan occupancy(const editor::OccupancyInput &in input) {
        return editor::OccupancyPlan();
    }

    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        if (!input.item.hidden)
            result.models.insertLast(editor::Model());
        return result;
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "fizz_out";
        result.handle = editor::HANDLE_SIX_POSITIONS;
        result.facing = editor::FACING_HORIZONTAL;
        result.export_offset = editor::Vector(64, 64, 64);
        result.output_channels.insertLast("CONNECTION_STANDARD");

        editor::Variant variant;
        variant.id = "relay";
        variant.name = variant.tooltip = "Fizzler Output Relay";
        variant.icon = "logic.fizz_out_relay:fizz_out_relay_icon";
        variant.models.insertLast(editor::Asset("logic:fizz_out_relay_mdl"));
        variant.sounds.insertLast(editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"));
        variant.sounds.insertLast(editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"));
        variant.sounds.insertLast(editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"));
        variant.sounds.insertLast(editor::Field("SOUND_DELETED", "P2Editor.RemoveOther"));
        result.variants.insertLast(variant);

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

    editor::SpatialQueries spatial_queries(const editor::ExportInput &in input) {
        editor::SpatialQueries result;
        result.item_types = {"lifeform_sensor.sensor"};
        result.item_field_spans = true;
        return result;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        // fizzler_out_relay/items/relay/editoritems.txt declares empty Collisions.
        result.known_collision_reservation_contents = 511;
        if (input.incoming_channels.length() != 0)
            result.diagnostic = "Fizzler output relays do not accept inputs.";
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_STANDARD")
                result.diagnostic = "Fizzler output relays support standard signal outputs only.";
        bool ambiguous = false;
        editor::SpatialItem sensor = associated_sensor(input, ambiguous);
        if (ambiguous)
            result.diagnostic = "Fizzler output relay has ambiguous emitter ownership.";
        else if (sensor.item.identity == 0)
            result.diagnostic = "Fizzler output relay is not attached to a Lifeform Sensor emitter.";
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        EntityDraft@ relay = builder.create("logic_relay", input.target,
                                            input.origin.x - 64, input.origin.y - 64, input.origin.z - 64);
        relay.keyvalue("spawnflags", "2");
        relay.keyvalue("StartDisabled", "0");
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        builder.bind_output("CONNECTION_STANDARD", true, input.target, "OnUser2");
        builder.bind_output("CONNECTION_STANDARD", false, input.target, "OnUser1");
    }
}
