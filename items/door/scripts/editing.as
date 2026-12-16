namespace door {
    string pair_relationship() { return "CONNECTION_BARRIER_ANCHOR_TO_EXTENT"; }

    string partner_type(const editor::Item &in item) {
        if (item.child == "entry") return "door.coop_entry";
        if (item.child == "coop_entry") return "door.entry";
        if (item.child == "exit") return "door.coop_exit";
        return "door.exit";
    }

    int variant_count(const editor::Item &in item) {
        if (item.child == "entry") return 7;
        if (item.child == "coop_entry") return 1;
        return 4;
    }

    int variant_count_from_type(const string &in type) {
        if (type == "door.entry") return 7;
        if (type == "door.coop_entry") return 1;
        return 4;
    }

    editor::RelatedPlan related_policy(const editor::ItemInput &in input) {
        editor::RelatedPlan result;
        result.single_partner = true;
        return result;
    }

    editor::RelationshipPlan relationship(const editor::RelationshipInput &in input) {
        editor::RelationshipPlan result;
        result.target_follows_source_settling = true;
        result.maximum_outgoing = result.maximum_incoming = 1;
        result.valid =
            (input.source_type == "door.entry" && input.target_type == "door.coop_entry") ||
            (input.source_type == "door.coop_entry" && input.target_type == "door.entry") ||
            (input.source_type == "door.exit" && input.target_type == "door.coop_exit") ||
            (input.source_type == "door.coop_exit" && input.target_type == "door.exit");
        return result;
    }

    editor::RandomVariantPlan random_variant_count(const editor::RelatedInput &in input) {
        // Paired door classes use different draw bounds.
        editor::RandomVariantPlan result;
        result.counts.insertLast(variant_count(input.item));
        result.counts.insertLast(variant_count_from_type(partner_type(input.item)));
        return result;
    }

    editor::BooleanResult enabled(const editor::ItemInput &in input) {
        editor::BooleanResult result;
        result.value = input.item.enabled();
        return result;
    }

    editor::ValidationPlan validation(const editor::ValidationInput &in input) {
        // Disabled doors have no errors.
        editor::ValidationPlan result;
        result.errors = input.item.enabled() ? input.errors : 0;
        return result;
    }

    editor::EditPlan set_enabled(const editor::EnablementInput &in input) {
        editor::EditPlan result;
        result.state(input.item.identity, "Enabled", input.enabled ? "1" : "0");
        return result;
    }

    editor::HandlePlan handles(const editor::HandleInput &in input) {
        editor::HandlePlan result;
        result.handle = editor::HANDLE_FOUR_DIRECTIONS;
        result.state = input.requested_state;
        return result;
    }

    editor::IndicatorPlan indicator(const editor::IndicatorInput &in input) {
        editor::IndicatorPlan result;
        result.mode = input.timed ? 1 : 0;
        return result;
    }

    array<editor::Vector> surface_basis(const editor::Vector &in normal) {
        if (normal.x == 1) return {editor::Vector(0, 1, 0), editor::Vector(0, 0, 1)};
        if (normal.y == 1) return {editor::Vector(-1, 0, 0), editor::Vector(0, 0, 1)};
        if (normal.z == 1) return {editor::Vector(1, 0, 0), editor::Vector(0, 1, 0)};
        if (normal.x == -1) return {editor::Vector(0, -1, 0), editor::Vector(0, 0, 1)};
        if (normal.y == -1) return {editor::Vector(1, 0, 0), editor::Vector(0, 0, 1)};
        return {editor::Vector(1, 0, 0), editor::Vector(0, -1, 0)};
    }

    void append_sign(editor::SignagePlan &inout plan, const editor::Vector &in center,
                     const editor::Vector &in normal, double half_extent, int texture_index) {
        array<editor::Vector> basis = surface_basis(normal);
        editor::Vector shifted = center + normal * 0.02;
        editor::Vector horizontal = basis[0] * half_extent;
        editor::Vector vertical = basis[1] * half_extent;
        editor::SignageQuad sign;
        sign.texture_index = texture_index;
        sign.vertices = {
            shifted - horizontal + vertical,
            shifted - horizontal - vertical,
            shifted + horizontal - vertical,
            shifted + horizontal + vertical
        };
        plan.signs.insertLast(sign);
    }

    editor::SignagePlan endpoint_signage(const editor::SignageInput &in input) {
        editor::SignagePlan result;
        if (input.item.child == "exit") {
            for (uint index = 0; index < input.incoming_channels.length(); ++index)
                if (input.incoming_channels[index] == "CONNECTION_STANDARD") return result;
            array<editor::GeneratedEndpoint> signs = exit_sign_endpoints(input.endpoints);
            for (uint index = 0; index < signs.length(); ++index) {
                editor::Vector center = (signs[index].first + signs[index].second) * 0.5;
                editor::Vector normal = endpoint_surface_normal(signs[index]);
                if (index == 0) {
                    append_sign(result, center, normal, 0.1125, 0);
                } else {
                    editor::Vector vertical = signs[index].normal * -1;
                    editor::Vector horizontal = vertical.cross(normal) * 0.1125;
                    vertical = vertical * 0.1125;
                    center = center + normal * 0.02;
                    editor::SignageQuad sign;
                    sign.texture_index = 1;
                    sign.vertices = {center - horizontal + vertical, center - horizontal - vertical,
                                     center + horizontal - vertical, center + horizontal + vertical};
                    result.signs.insertLast(sign);
                }
            }
            return result;
        }
        if (input.item.child != "coop_entry") return result;

        editor::Vector center = input.item.pose.cell + editor::Vector(
            input.item.pose.phase_x * 0.25 + 0.5,
            input.item.pose.phase_y * 0.25 + 0.5,
            input.item.pose.phase_z * 0.25 + 0.5);
        editor::Vector normal = input.item.pose.normal;
        editor::Vector secondary = input.item.pose.forward;
        editor::Vector lateral = secondary.cross(normal);
        center = center - normal * 0.5 - lateral * 0.125 + secondary * 0.625;
        append_sign(result, center, normal, 0.11875, 2);
        center = center + lateral * 0.25;
        append_sign(result, center, normal, 0.11875, 3);
        return result;
    }

    editor::Vector endpoint_surface_normal(const editor::GeneratedEndpoint &in endpoint) {
        if (endpoint.face == 0) return editor::Vector(1, 0, 0);
        if (endpoint.face == 1) return editor::Vector(0, 1, 0);
        if (endpoint.face == 2) return editor::Vector(0, 0, 1);
        if (endpoint.face == 3) return editor::Vector(-1, 0, 0);
        if (endpoint.face == 4) return editor::Vector(0, -1, 0);
        return editor::Vector(0, 0, -1);
    }

    array<editor::GeneratedEndpoint> exit_sign_endpoints(const array<editor::GeneratedEndpoint> &in endpoints) {
        // Choose the lowest eligible source, preserving point order for ties.
        int source = 0x7fffffff;
        for (uint index = 0; index < endpoints.length(); ++index) {
            const editor::GeneratedEndpoint@ candidate = endpoints[index];
            if (candidate.tag != 0 || !candidate.is_surface_clear ||
                endpoint_surface_normal(candidate).z != 0 || candidate.source >= source) continue;
            int count = 0;
            for (uint other = 0; other < endpoints.length(); ++other)
                if (endpoints[other].source == candidate.source && endpoints[other].tag == 0 &&
                    endpoints[other].is_surface_clear && endpoint_surface_normal(endpoints[other]).z == 0) ++count;
            if (count >= 2) source = candidate.source;
        }
        array<editor::GeneratedEndpoint> result;
        for (uint index = 0; index < endpoints.length() && result.length() < 2; ++index)
            if (endpoints[index].source == source && endpoints[index].tag == 0 &&
                endpoints[index].is_surface_clear && endpoint_surface_normal(endpoints[index]).z == 0)
                result.insertLast(endpoints[index]);
        return result;
    }

    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden && input.item.enabled();
        result.terrain_clearance_depth = 1;
        return result;
    }

    editor::BooleanResult omit_item(const editor::ItemInput &in input) {
        editor::BooleanResult result;
        result.value = !input.item.enabled() && input.item.saved("DoorInstanceID", "") != "";
        return result;
    }

    editor::BooleanResult omit_relationship(const editor::ExportRelationshipInput &in input) {
        editor::BooleanResult result;
        if (input.relationship != pair_relationship()) return result;
        result.value =
            (input.source_type == "door.entry" && input.target_type == "door.coop_entry") ||
            (input.source_type == "door.coop_entry" && input.target_type == "door.entry") ||
            (input.source_type == "door.exit" && input.target_type == "door.coop_exit") ||
            (input.source_type == "door.coop_exit" && input.target_type == "door.exit");
        return result;
    }

    string partner_child(const editor::Item &in item) {
        if (item.child == "entry") return "coop_entry";
        if (item.child == "coop_entry") return "entry";
        if (item.child == "exit") return "coop_exit";
        return "exit";
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity != 0) return result;
        // Create both door endpoints and retain their separate draws.
        editor::Pose pose = input.item.pose;
        result.create(-1, partner_child(input.item), pose);
        result.connect(input.item.identity, -1, pair_relationship());
        result.state(input.item.identity, "DoorInstanceID",
                     "" + input.variant_draws[0]);
        result.state(input.item.identity, "Enabled", "1");
        result.state(-1, "DoorInstanceID",
                     "" + input.variant_draws[1]);
        result.state(-1, "Enabled", "0");
        return result;
    }

    editor::EditPlan restored(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity != 0) return result;
        result.diagnostic = "Door restoration requires its persisted paired endpoint.";
        return result;
    }

    editor::EditPlan removing(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity != 0) result.remove(input.partner.identity);
        return result;
    }

    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity == 0) return result;
        result.set_pose(input.partner.identity, input.item.pose, input.item.identity);
        return result;
    }

    editor::EditPlan property_changed(const editor::PropertyInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity == 0) return result;
        string value = input.item.property(input.property);
        if (input.property == "StartOpen" && input.partner.has_property("StartLocked"))
            result.property(input.partner.identity, "StartLocked", value == "1" ? "0" : "1", false);
        else if (input.property == "StartLocked" && input.partner.has_property("StartOpen"))
            result.property(input.partner.identity, "StartOpen", value == "1" ? "0" : "1", false);

        if (input.property == "CoopDoor") {
            // Toggle both endpoints and move their standard connections.
            result.state(input.item.identity, "Enabled", input.item.enabled() ? "0" : "1");
            result.state(input.partner.identity, "Enabled", input.partner.enabled() ? "0" : "1");
            result.set_pose(input.partner.identity, input.item.pose, input.item.identity);
            if (input.item.has_property("StartOpen") && input.partner.has_property("StartLocked"))
                result.property(input.partner.identity, "StartLocked",
                                input.item.property("StartOpen") == "1" ? "0" : "1", false);
            else if (input.item.has_property("StartLocked") && input.partner.has_property("StartOpen"))
                result.property(input.partner.identity, "StartOpen",
                                input.item.property("StartLocked") == "1" ? "0" : "1", false);
            for (int index = int(input.connections.length()) - 1; index >= 0; --index) {
                editor::ItemConnection connection = input.connections[index];
                if (connection.relationship != "CONNECTION_STANDARD") continue;
                if (connection.target == input.item.identity)
                    result.retarget_target(connection.identity, input.partner.identity);
            }
            for (int index = int(input.connections.length()) - 1; index >= 0; --index) {
                editor::ItemConnection connection = input.connections[index];
                if (connection.relationship == "CONNECTION_STANDARD" && connection.source == input.item.identity)
                    result.retarget_source(connection.identity, input.partner.identity);
            }
        }
        return result;
    }

    editor::EditPlan connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan result;
        if (input.target != input.item.identity || input.relationship != "CONNECTION_STANDARD" ||
            (input.added && input.restoring))
            return result;
        // The first and last standard inputs set the exit's startup state.
        if (input.item.child == "exit" && ((input.added && !input.restoring && input.standard_inputs == 1) ||
                                            (!input.added && input.standard_inputs == 0)))
            result.property(input.item.identity, "StartOpen", input.added ? "0" : "1");
        if (input.item.child == "coop_exit" && ((input.added && !input.restoring && input.standard_inputs == 1) ||
                                                 (!input.added && input.standard_inputs == 0)))
            result.property(input.item.identity, "StartLocked", input.added ? "1" : "0");
        return result;
    }

    editor::ChamberModeValidation mode_validation(const editor::ChamberModeInput &in input) {
        editor::ChamberModeValidation result;
        if (input.partner.identity == 0) {
            result.diagnostic = "Door Co-op change requires its partner.";
            return result;
        }
        if (input.partner.type != partner_type(input.item)) {
            result.diagnostic = "Door Co-op partner type is invalid.";
            return result;
        }
        if (input.item.enabled() == input.partner.enabled())
            result.diagnostic = "Door pair must have exactly one enabled door.";
        return result;
    }

    editor::EditPlan mode_changed(const editor::ChamberModeInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity == 0 || input.item.identity > input.partner.identity) return result;
        editor::Item active = input.item.enabled() ? input.item : input.partner;
        if ((active.child == "coop_entry" || active.child == "coop_exit") == input.cooperative) return result;
        result.property(active.identity, "CoopDoor", input.cooperative ? "1" : "0");
        return result;
    }
}
