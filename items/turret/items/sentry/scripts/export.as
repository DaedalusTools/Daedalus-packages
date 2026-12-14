namespace turret {
    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.needs_map_start_templates = true;
        editor::Vector angles = (input.item.angles + input.item.render_angles) * math::radians_per_degree();
        float cp = cos(float(angles.x)), sp = sin(float(angles.x));
        float cy = cos(float(angles.y)), sy = sin(float(angles.y));
        float cr = cos(float(angles.z)), sr = sin(float(angles.z));
        editor::CollisionSource reservation;
        reservation.origin = input.origin;
        reservation.forward = editor::Vector(cp * cy, cp * sy, -sp);
        reservation.normal = editor::Vector(sp * cr * cy + sr * sy, sp * cr * sy - sr * cy, cr * cp);
        for (int x = 1; x <= 2; ++x)
            for (int y = 1; y <= 2; ++y)
                for (int z = 0; z <= 1; ++z) {
                    editor::CollisionShape shape;
                    editor::Vector center = editor::Vector(x, y, z) * 32 - editor::Vector(48, 48, 48);
                    shape.minimum = center - editor::Vector(16, 16, 16);
                    shape.maximum = center + editor::Vector(16, 16, 16);
                    shape.contents = 65;
                    shape.tag = "generated";
                    reservation.shapes.insertLast(shape);
                }
        result.collision_sources.insertLast(reservation);
        result.known_collision_reservation_contents = 511;
        if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0)
            result.diagnostic = "Turrets have no signal ports.";
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        InstanceDraft@ body = builder.instance("turret:body", input.target,
                                               input.origin.x, input.origin.y, input.origin.z);
        editor::Vector angles = input.item.angles + input.item.render_angles;
        body.angles(angles.x, angles.y, angles.z);
        for (uint index = 0; index < input.options.length(); ++index) {
            editor::Field option = input.options[index];
            if (option.name == "superturret") body.fixup("$super_damage", option.value);
            if (option.name == "shootthroughportals") body.fixup("$shoot_through_portals", option.value);
        }
    }
}
