namespace math {
    import int min(int first, int second) from "math";
    import double min(double first, double second) from "math";
    import double max(double first, double second) from "math";
}

namespace piston {
    editor::Item extent(const array<editor::Item> &in related, int slot) {
        for (uint index = 0; index < related.length(); ++index)
            if (related[index].type == "piston.extent" &&
                parseInt(related[index].saved("ExtentSlot", "-1")) == slot) return related[index];
        return editor::Item();
    }

    editor::Item owner(const array<editor::Item> &in related) {
        for (uint index = 0; index < related.length(); ++index)
            if (related[index].type == "piston.platform") return related[index];
        return editor::Item();
    }

    editor::RelationshipPlan relationship(const editor::RelationshipInput &in input) {
        editor::RelationshipPlan result;
        result.valid = input.source_type == "piston.platform" && input.target_type == "piston.extent";
        result.owns_target = true; result.target_follows_source_settling = true;
        result.maximum_outgoing = 2; result.maximum_incoming = 1;
        return result;
    }

    editor::RelatedPlan related_policy(const editor::ItemInput &in input) {
        editor::RelatedPlan result; result.single_partner = false; return result;
    }

    editor::RelatedPlan extent_related_policy(const editor::ItemInput &in input) {
        editor::RelatedPlan result; result.owner = true; return result;
    }

    editor::Pose at_distance(const editor::Item &in parent, double distance) {
        editor::Pose result = parent.pose;
        result.cell = result.cell + result.normal * distance;
        return result;
    }

    // Scan from owner to target for upper clearance; coincident targets need no scan.
    editor::SurfaceWalk scan(const editor::Item &in parent, int slot, double requested) {
        editor::SurfaceWalk result;
        double distance = math::min(requested, slot == 0 ? 4.0 : 3.0);
        result.start = parent.pose.cell;
        result.direction = parent.pose.normal * (distance < 0 ? -1 : 1);
        result.requires_surface = false; result.include_start = true;
        result.steps = distance == 0 ? 0 : int(abs(distance)) + 1;
        if (slot == 1) result.clearance = {parent.pose.normal};
        return result;
    }

    editor::Vector scan_end(const array<editor::SurfaceWalkResult> &in walks, uint index,
                            const editor::Vector &in fallback) {
        if (index >= walks.length() || walks[index].positions.length() == 0) return fallback;
        return walks[index].positions[walks[index].positions.length() - 1];
    }

    void update(editor::EditPlan &inout result, const editor::Item &in parent,
                const editor::Vector &in first, const editor::Vector &in second) {
        double lower = (first - parent.pose.cell).dot(parent.pose.normal);
        double upper = (second - parent.pose.cell).dot(parent.pose.normal);
        bool start_up = upper < lower;
        result.state(parent.identity, "ExtentOffset0", "" + int(lower));
        result.state(parent.identity, "ExtentOffset1", "" + int(upper));
        if (!start_up) upper += 1;
        result.property(parent.identity, "BottomLevel", "" + int(math::min(lower, upper)), false);
        result.property(parent.identity, "TopLevel", "" + int(math::max(lower, upper)), false);
        result.property(parent.identity, "StartUp", start_up ? "1" : "0", false);
        // The selected definition has no AutoTrigger binding.
    }

    editor::SurfaceWalkQueries placement_walks(const editor::PlacementInput &in input) {
        editor::SurfaceWalkQueries result;
        result.walks = {scan(input.item, 0, 1), scan(input.item, 1, 2)};
        return result;
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::EditPlan result;
        if (input.related.length() != 0) {
            result.diagnostic = "Cannot recreate an existing piston extent family."; return result;
        }
        array<editor::Vector> positions;
        // Create both children, then set their default offsets to 1 and 2.
        for (int slot = 0; slot < 2; ++slot) {
            int64 reference = -1 - slot;
            editor::Pose pose = input.item.pose;
            pose.cell = scan_end(input.walks, uint(slot), pose.cell);
            positions.insertLast(pose.cell);
            result.create(reference, "extent", pose);
            result.state(reference, "ExtentSlot", "" + slot);
            result.state(reference, "EndHandle", "" + slot);
            result.connect(input.item.identity, reference, "CONNECTION_BARRIER_ANCHOR_TO_EXTENT");
        }
        update(result, input.item, positions[0], positions[1]);
        return result;
    }

    editor::EditPlan removing(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        for (uint index = 0; index < input.related.length(); ++index)
            result.remove(input.related[index].identity);
        return result;
    }

    editor::EditPlan restored(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        for (int slot = 0; slot < 2; ++slot) {
            editor::Item child = extent(input.related, slot);
            if (child.identity != 0) {
                double distance = (child.pose.cell - input.item.pose.cell).dot(input.item.pose.normal);
                result.state(input.item.identity, "ExtentOffset" + slot, "" + int(distance));
            }
        }
        return result;
    }

    editor::EditPlan connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan result;
        if (input.restoring || input.relationship != "CONNECTION_BARRIER_ANCHOR_TO_EXTENT") return result;
        editor::Item first = extent(input.related, 0), second = extent(input.related, 1);
        if (first.identity != 0 && second.identity != 0)
            update(result, input.item, first.pose.cell, second.pose.cell);
        return result;
    }

    editor::EditPlan extent_connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan result;
        if (input.added && input.relationship == "CONNECTION_BARRIER_ANCHOR_TO_EXTENT") {
            result.state(input.item.identity, "Owner", "" + input.source);
            result.state(input.item.identity, "EndHandle", input.item.saved("ExtentSlot", "0"));
        }
        return result;
    }

    editor::EditPlan extent_restored(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        result.state(input.item.identity, "EndHandle", input.item.saved("ExtentSlot", "0"));
        editor::Item parent = owner(input.related);
        if (parent.identity != 0) result.state(input.item.identity, "Owner", "" + parent.identity);
        return result;
    }

    editor::SurfaceWalkQueries movement_queries(const editor::MovementInput &in input) {
        editor::SurfaceWalkQueries result;
        if (input.item.child == "platform") {
            for (int slot = 0; slot < 2; ++slot)
                result.walks.insertLast(scan(input.item, slot, parseInt(input.item.saved("ExtentOffset" + slot))));
        } else {
            editor::Item parent = owner(input.related);
            if (parent.identity != 0)
                result.walks.insertLast(scan(parent, int(parseInt(input.item.saved("ExtentSlot"))),
                    (input.requested - parent.pose.cell).dot(parent.pose.normal)));
        }
        return result;
    }

    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        editor::EditPlan result;
        editor::Item first = extent(input.related, 0), second = extent(input.related, 1);
        if (first.identity == 0 || second.identity == 0) {
            result.diagnostic = "Piston movement requires both owned extents."; return result;
        }
        array<editor::Item> children = {first, second};
        array<editor::Vector> positions;
        for (uint slot = 0; slot < children.length(); ++slot) {
            editor::Pose pose = input.item.pose;
            pose.cell = scan_end(input.walks, slot, pose.cell);
            positions.insertLast(pose.cell);
            result.set_pose(children[slot].identity, pose, input.item.identity);
        }
        update(result, input.item, positions[0], positions[1]);
        return result;
    }

    editor::EditPlan property_changed(const editor::PropertyInput &in input) {
        editor::EditPlan result;
        if (input.property != "StartUp") return result;
        editor::Item first = extent(input.related, 0), second = extent(input.related, 1);
        if (first.identity == 0 || second.identity == 0) return result;
        bool start_up = input.item.property("StartUp") == "1";
        double bottom = parseInt(input.item.property("BottomLevel")), top = parseInt(input.item.property("TopLevel"));
        editor::Pose lower = at_distance(input.item, start_up ? top : bottom);
        editor::Pose upper = at_distance(input.item, start_up ? bottom : top - 1);
        result.set_pose(first.identity, lower, input.item.identity);
        result.set_pose(second.identity, upper, input.item.identity);
        update(result, input.item, lower.cell, upper.cell);
        return result;
    }

    editor::EditPlan move_extent(const editor::Item &in item, const editor::Item &in parent,
                                 const editor::Vector &in requested,
                                 const array<editor::SurfaceWalkResult> &in walks) {
        editor::EditPlan result;
        if (parent.identity == 0) {
            result.diagnostic = "Piston extent movement requires its owner."; return result;
        }
        editor::Vector delta = requested - parent.pose.cell;
        if (delta.dot(parent.pose.forward) != 0 || delta.dot(parent.pose.forward.cross(parent.pose.normal)) != 0)
            return result;
        editor::Pose pose = parent.pose;
        pose.cell = scan_end(walks, 0, parent.pose.cell);
        result.set_pose(item.identity, pose, parent.identity);
        int slot = int(parseInt(item.saved("ExtentSlot")));
        double other_distance = parseInt(parent.saved("ExtentOffset" + (1 - slot)));
        editor::Vector other = parent.pose.cell + parent.pose.normal * other_distance;
        update(result, parent, slot == 0 ? pose.cell : other, slot == 1 ? pose.cell : other);
        return result;
    }

    editor::EditPlan movement(const editor::MovementInput &in input) {
        return move_extent(input.item, owner(input.related), input.requested, input.walks);
    }

    editor::EditPlan extent_changed_pose(const editor::PoseChangeInput &in input) {
        return move_extent(input.item, owner(input.related), input.item.pose.cell, input.walks);
    }

    editor::ColumnRayQueries movement_plane_queries(const editor::MovementPlanesInput &in input) {
        return editor::ColumnRayQueries();
    }

    // Keep the three camera-facing pick planes fixed as StartUp shifts the rendering.
    editor::MovementPlanes movement_planes(const editor::MovementPlanesInput &in input) {
        editor::MovementPlanes result;
        editor::Item parent = owner(input.related);
        if (parent.identity == 0) return result;
        editor::Vector axis = input.item.pose.normal;
        bool upper = input.item.saved("ExtentSlot") == "1";
        editor::Vector center = input.item.pose.cell + input.item.pose.offset + editor::Vector(0.5, 0.5, 0.5);
        if (!upper || parent.property("StartUp") == "1") center = center - axis * 0.5;
        center = center + axis * 0.25;
        editor::Vector width = input.camera_forward.cross(axis) * 100;
        for (int index = 0; index < 3; ++index) {
            double sign = index == 2 ? -1 : 1;
            double front = index == 0 ? 0.75 : sign * 101;
            double back = index == 0 ? -0.75 : sign * 0.75;
            editor::MovementPlane plane;
            plane.cell = input.item.pose.cell + (index == 0 ? editor::Vector() : axis * sign);
            plane.vertices = {center + axis * front + width, center + axis * back + width,
                              center + axis * back - width, center + axis * front - width};
            result.planes.insertLast(plane);
        }
        return result;
    }
}
