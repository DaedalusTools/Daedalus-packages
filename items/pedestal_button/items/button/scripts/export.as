namespace pedestal_button {
    PlacementFrame placement(const editor::ExportInput &in input) {
        return PlacementFrame(input.origin.x, input.origin.y, input.origin.z,
                              int(input.item.pose.forward.x), int(input.item.pose.forward.y), int(input.item.pose.forward.z),
                              int(input.item.pose.normal.x), int(input.item.pose.normal.y), int(input.item.pose.normal.z));
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        // buttons/items/ped/editoritems.txt; editoritems.py::generate_collisions.
        editor::CollisionSource reservation;
        reservation.origin = input.origin;
        reservation.forward = input.item.pose.forward;
        reservation.normal = input.item.pose.normal;
        for (int y = 1; y <= 2; ++y) {
            double low = y * 32 - 64;
            editor::CollisionShape floor;
            floor.minimum = editor::Vector(-64, low, -64);
            floor.maximum = editor::Vector(-32, low + 32, -64);
            floor.contents = 253;
            floor.tag = "generated";
            reservation.shapes.insertLast(floor);
            for (int z = 0; z <= 1; ++z) {
                editor::CollisionShape side;
                side.minimum = editor::Vector(-64, low, z * 32 - 64);
                side.maximum = editor::Vector(-64, low + 32, z * 32 - 32);
                side.contents = 253;
                side.tag = "generated";
                reservation.shapes.insertLast(side);
            }
        }
        result.collision_sources.insertLast(reservation);
        result.known_collision_reservation_contents = 511;
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_STANDARD" &&
                input.outgoing_channels[index] != "CONNECTION_TBEAM_POLARITY") {
                result.diagnostic = "Pedestal button requires a supported outgoing signal.";
                return result;
            }
        result.locking.enabled = true;
        int delay = int(parseInt(input.item.property("TimerDelay")));
        result.locking.has_timer = delay > 0 && delay <= 30;
        editor::SignalAction lock;
        lock.target = input.target + "-lock_man";
        lock.input = "SetStateATrue";
        result.locking.lock.insertLast(lock);
        lock.input = "SetStateAFalse";
        result.locking.unlock.insertLast(lock);
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        bool timer_sound = false;
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            timer_sound = timer_sound || input.outgoing_channels[index] == "CONNECTION_CATAPULT_TARGET";
        build_body(builder, input.target, placement(input), int(parseInt(input.item.property("TimerDelay"))),
                   timer_sound, false);
    }

    void export_locking_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        build_body(builder, input.target, placement(input), int(parseInt(input.item.property("TimerDelay"))), false, true);
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        signal_ports(builder, input.target, false);
    }

    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::FeaturePlan result;
        result.features.insertLast("PedestalButton");
        return result;
    }
}
