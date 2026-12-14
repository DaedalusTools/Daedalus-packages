namespace cube_package {
    editor::BooleanResult enabled(const editor::ItemInput &in input) {
        editor::BooleanResult result;
        result.value = input.item.enabled();
        return result;
    }

    editor::EditPlan set_enabled(const editor::EnablementInput &in input) {
        editor::EditPlan plan;
        plan.state(input.item.identity, "Enabled", input.enabled ? "1" : "0");
        return plan;
    }

    editor::TraceRequest placement_trace(const editor::TraceInput &in input) {
        editor::TraceRequest result;
        result.pose = input.item.pose;
        if (input.reverse) {
            result.pose.cell = input.hit;
            result.pose.forward = editor::Vector(input.item.child == "cube" ? -1 : 1, 0, 0);
            result.pose.normal = editor::Vector(0, 0, input.item.child == "cube" ? -1 : 1);
            result.flags = 0xffffffff;
        } else if (input.moving && input.item.child == "dropper") {
            result.flags = 0xffffffff;
            result.stop_at_fields = true;
        }
        return result;
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::EditPlan plan;
        if (input.partner.identity != 0)
            return plan;
        bool from_cube = input.item.child == "cube";
        editor::Pose pose = input.item.pose;
        pose.cell = input.hit;
        pose.forward = editor::Vector(from_cube ? -1 : 1, 0, 0);
        pose.normal = editor::Vector(0, 0, from_cube ? -1 : 1);
        pose.offset = editor::Vector();
        plan.create(-1, from_cube ? "dropper" : "cube", pose);
        if (input.hit == input.item.pose.cell) {
            pose = input.item.pose;
            pose.cell = input.reverse_hit;
            plan.move(input.item.identity, pose, -1);
        }
        if (from_cube)
            plan.property(-1, "CubeType", input.item.property("CubeType", "weighted"));
        plan.connect(from_cube ? int64(input.item.identity) : int64(-1),
                     from_cube ? int64(-1) : int64(input.item.identity),
                     "CONNECTION_BOX_DROPPER");
        if (!from_cube)
            plan.property(-1, "CubeType", input.item.property("CubeType", "weighted"));
        plan.validate(-1);
        plan.property(-1, "AutoDrop", input.item.property("AutoDrop", "1"), false);
        plan.property(-1, "AutoRespawn", input.item.property("AutoRespawn", "1"), false);
        plan.property(-1, "DropperEnabled", input.item.property("DropperEnabled", "1"));
        if (from_cube)
            plan.property(input.item.identity, "DropperEnabled", input.item.property("DropperEnabled", "1"));
        plan.state(input.item.identity, "Enabled", input.item.property("DropperEnabled", "1"));
        plan.state(-1, "Enabled", input.item.property("DropperEnabled", "1"));
        return plan;
    }

    editor::EditPlan restored(const editor::RelatedInput &in input) {
        editor::EditPlan plan;
        if (input.partner.identity != 0) {
            bool enabled = input.item.property("DropperEnabled", "1") != "0";
            if (input.partner.is_owned)
                plan.state(input.partner.identity, "Enabled", enabled ? "1" : "0");
            else
                plan.public_enabled(input.partner.identity, enabled);
        }
        return plan;
    }

    editor::EditPlan removing(const editor::RelatedInput &in input) {
        editor::EditPlan plan;
        if (input.partner.identity != 0) {
            if (input.partner.is_owned)
                plan.state(input.partner.identity, "Enabled", "0");
            else
                plan.public_enabled(input.partner.identity, false);
            plan.remove(input.partner.identity);
        }
        return plan;
    }

    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        editor::EditPlan plan;
        if (input.partner.identity == 0)
            return plan;
        editor::Pose pose = input.partner.pose;
        pose.cell = input.hit;
        pose.normal = input.item.pose.normal * -1;
        plan.move(input.partner.identity, pose, input.item.identity);
        return plan;
    }

    // Forwarding and local side effects retain their order
    editor::EditPlan property_changed(const editor::PropertyInput &in input) {
        editor::EditPlan plan;
        bool from_cube = input.item.child == "cube";
        string key = input.property;
        bool coordinated = key == "CubeType" || key == "DropperEnabled" ||
                           key == "AutoDrop" || key == "AutoRespawn";
        if (coordinated) {
            string value = input.item.property(key);
            if (!from_cube && key == "DropperEnabled") {
                plan.state(input.item.identity, "Enabled", value);
                if (value != "0")
                    plan.state(input.item.identity, "visible", "1");
            }
            if (input.partner.identity != 0 && input.partner.has_property(key) && input.partner.property(key) != value)
                plan.property(input.partner.identity, key, value,
                              from_cube || key == "CubeType" || key == "DropperEnabled");
            if (!from_cube && key == "DropperEnabled" && input.partner.identity != 0 && !input.partner.is_owned)
                plan.public_enabled(input.partner.identity, value != "0");
            if (key != "CubeType") {
                string enabled = from_cube && input.partner.identity != 0
                    ? (key == "DropperEnabled" ? value : input.partner.property("DropperEnabled", "1"))
                    : input.item.property("DropperEnabled", "1");
                plan.state(input.item.identity, "Enabled", enabled);
                if (from_cube && input.item.saved("Enabled", "1") != enabled) {
                    int current = input.item.handle_state;
                    bool vertical = current == 1 || current == 10 || current == 15 || current == 14;
                    int requested = enabled != "0" ? (vertical ? 15 : 13) : (vertical ? 14 : 12);
                    if (requested != current)
                        plan.handle_state(input.item.identity, requested);
                }
            }
        }
        if (!from_cube)
            plan.state(input.item.identity, "Error4",
                       input.standard_inputs == 0 &&
                       (input.item.property("AutoDrop", "1") == "0" || input.item.property("AutoRespawn", "1") == "0")
                           ? "1" : "0");
        return plan;
    }

    editor::EditPlan connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan plan;
        plan.state(input.item.identity, "Error4",
                   input.standard_inputs == 0 &&
                   (input.item.property("AutoDrop", "1") == "0" || input.item.property("AutoRespawn", "1") == "0")
                       ? "1" : "0");
        return plan;
    }

    editor::EditPlan validation_stored(const editor::StoredValidationInput &in input) {
        editor::EditPlan plan;
        plan.state(input.item.identity, "Error4", (input.errors & 16) != 0 ? "1" : "0");
        return plan;
    }

    editor::ContinuationPlan continuation(const editor::RelatedInput &in input) {
        editor::ContinuationPlan plan;
        plan.continues = true;
        plan.partner = input.partner.identity;
        return plan;
    }

    // Probes remain world-aligned; records are checked in occupancy insertion order.
    editor::ProbePlan obstruction_queries(const editor::ProbeInput &in input) {
        editor::ProbePlan plan;
        if (input.partner.identity == 0 || input.partner.pose.cell == input.item.pose.cell)
            return plan;
        editor::Vector delta = input.item.pose.cell - input.partner.pose.cell;
        double distance = 0;
        if (delta.x != 0) distance = abs(delta.x);
        if (delta.y != 0) {
            if (distance != 0 && distance != abs(delta.y)) {
                plan.valid = false; plan.diagnostic = "Cube guide endpoints do not share a sign-vector ray."; return plan;
            }
            distance = abs(delta.y);
        }
        if (delta.z != 0) {
            if (distance != 0 && distance != abs(delta.z)) {
                plan.valid = false; plan.diagnostic = "Cube guide endpoints do not share a sign-vector ray."; return plan;
            }
            distance = abs(delta.z);
        }
        if (distance + 1 > input.maximum_cells) {
            plan.valid = false; plan.diagnostic = "Cube guide scan exceeds the chamber traversal limit."; return plan;
        }
        editor::Vector direction(delta.x == 0 ? 0 : (delta.x < 0 ? -1 : 1),
                                 delta.y == 0 ? 0 : (delta.y < 0 ? -1 : 1),
                                 delta.z == 0 ? 0 : (delta.z < 0 ? -1 : 1));
        editor::Vector cursor = input.partner.pose.cell;
        for (uint step = 0; step < input.maximum_cells; ++step) {
            for (int quarter = 3; quarter >= 0; --quarter) {
                editor::Probe probe;
                probe.cell = cursor;
                probe.minimum = editor::Vector(1, 1, quarter);
                probe.maximum = editor::Vector(3, 3, quarter + 1);
                plan.probes.insertLast(probe);
            }
            if (cursor == input.item.pose.cell)
                break;
            cursor = cursor + direction;
        }
        return plan;
    }

    editor::EditPlan refresh(const editor::RefreshInput &in input) {
        editor::EditPlan plan;
        editor::Vector delta = input.item.pose.cell - input.partner.pose.cell;
        editor::Vector direction(delta.x == 0 ? 0 : (delta.x < 0 ? -1 : 1),
                                 delta.y == 0 ? 0 : (delta.y < 0 ? -1 : 1),
                                 delta.z == 0 ? 0 : (delta.z < 0 ? -1 : 1));
        editor::Vector cursor = input.partner.pose.cell;
        bool obstructed = false;
        int quarter = 0;
        for (uint cell = 0; cell < input.results.length() && !obstructed; cell += 4) {
            uint first = 0xffffffff;
            for (uint probe = 0; probe < 4; ++probe) {
                const editor::ProbeResult@ hit = input.results[cell + probe];
                if (hit.collided && hit.first_shape_index < first) {
                    obstructed = true;
                    first = hit.first_shape_index;
                    quarter = 3 - int(probe);
                }
            }
            if (!obstructed)
                cursor = cursor + direction;
        }
        plan.state(input.item.identity, "CubeObstructed", obstructed ? "1" : "0");
        plan.state(input.item.identity, "CubeObstructionFraction", obstructed ? "" + quarter * 0.25 : "0");
        if (obstructed)
            plan.state(input.item.identity, "CubeObstructionCell",
                       "" + int(cursor.x) + " " + int(cursor.y) + " " + int(cursor.z));
        return plan;
    }
}
