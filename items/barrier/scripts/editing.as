namespace barrier {
    editor::RelationshipPlan relationship(const editor::RelationshipInput &in input) {
        editor::RelationshipPlan result;
        result.valid = input.source_type == "barrier.pane" && input.target_type == "barrier.extent";
        result.owns_target = true;
        result.target_follows_source_settling = true;
        result.maximum_outgoing = 3;
        result.maximum_incoming = 1;
        return result;
    }

    editor::RelatedPlan related_policy(const editor::ItemInput &in input) {
        editor::RelatedPlan result;
        result.single_partner = false;
        return result;
    }

    editor::RelatedPlan extent_related_policy(const editor::ItemInput &in input) {
        editor::RelatedPlan result;
        result.owner = true;
        return result;
    }

    editor::Item extent(const array<editor::Item> &in related, int slot) {
        for (uint index = 0; index < related.length(); ++index)
            if (related[index].type == "barrier.extent" &&
                parseInt(related[index].saved("ExtentSlot", "-1")) == slot) return related[index];
        return editor::Item();
    }

    editor::Item owner(const array<editor::Item> &in related) {
        for (uint index = 0; index < related.length(); ++index)
            if (related[index].type == "barrier.pane") return related[index];
        return editor::Item();
    }

    editor::Vector extent_axis(const editor::Pose &in pose, int slot) {
        editor::Vector side = pose.forward.cross(pose.normal);
        return slot == 0 ? side : slot == 1 ? pose.normal : side * -1;
    }

    editor::Vector pose_position(const editor::Pose &in pose) {
        return pose.cell + editor::Vector(pose.phase_x, pose.phase_y, pose.phase_z) * 0.25;
    }

    editor::Pose extent_pose(const editor::Pose &in parent, int slot, double distance) {
        editor::Pose result = parent;
        editor::Vector position = pose_position(parent) + extent_axis(parent, slot) * distance;
        result.normal = parent.forward;
        result.forward = extent_axis(parent, slot);
        result.cell = editor::Vector(floor(position.x), floor(position.y), floor(position.z));
        editor::Vector fraction = (position - result.cell) * 4;
        result.phase_x = int(fraction.x + 0.000001);
        result.phase_y = int(fraction.y + 0.000001);
        result.phase_z = int(fraction.z + 0.000001);
        return result;
    }

    editor::Pose offset_pose(const editor::Pose &in pose, const editor::Vector &in axis, double distance) {
        editor::Pose result = pose;
        editor::Vector position = pose_position(pose) + axis * distance;
        result.cell = editor::Vector(floor(position.x), floor(position.y), floor(position.z));
        editor::Vector fraction = (position - result.cell) * 4;
        result.phase_x = int(fraction.x + 0.000001);
        result.phase_y = int(fraction.y + 0.000001);
        result.phase_z = int(fraction.z + 0.000001);
        return result;
    }

    double distance(const editor::Item &in parent, const editor::Item &in child) {
        return (pose_position(child.pose) - pose_position(parent.pose)).dot(child.pose.forward);
    }

    void sample(editor::EditPlan &inout result, const editor::Item &in parent,
                const array<editor::Item> &in related) {
        for (int slot = 0; slot < 3; ++slot) {
            editor::Item child = extent(related, slot);
            if (child.identity != 0)
                result.state(parent.identity, "ExtentOffset" + slot, "" + distance(parent, child));
        }
    }

    editor::EditPlan restored(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        sample(result, input.item, input.related);
        return result;
    }

    // three owned children at the
    // anchor, oriented along the two lateral directions and the mount normal.
    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::EditPlan result;
        if (input.related.length() != 0) {
            result.diagnostic = "Cannot recreate an existing barrier extent family.";
            return result;
        }
        for (int slot = 0; slot < 3; ++slot) {
            int64 reference = -1 - slot;
            result.create(reference, "extent", extent_pose(input.item.pose, slot, 0));
            result.state(reference, "ExtentSlot", "" + slot);
            result.connect(input.item.identity, reference, "CONNECTION_BARRIER_ANCHOR_TO_EXTENT");
            result.state(input.item.identity, "ExtentOffset" + slot, "0");
        }
        return result;
    }

    editor::EditPlan removing(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        for (uint index = 0; index < input.related.length(); ++index)
            if (input.related[index].type == "barrier.extent") result.remove(input.related[index].identity);
        return result;
    }

    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        editor::EditPlan result;
        for (int slot = 0; slot < 3; ++slot) {
            editor::Item child = extent(input.related, slot);
            if (child.identity == 0) return result;
        }
        for (int slot = 0; slot < 3; ++slot) {
            editor::Item child = extent(input.related, slot);
            double offset = parseFloat(input.item.saved("ExtentOffset" + slot));
            result.state(input.item.identity, "ExtentOffset" + slot, "" + offset);
            result.set_pose(child.identity, extent_pose(input.item.pose, slot, offset));
        }
        return result;
    }

    editor::EditPlan extent_connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan result;
        if (input.added && input.relationship == "CONNECTION_BARRIER_ANCHOR_TO_EXTENT" &&
            input.target == input.item.identity)
            result.state(input.item.identity, "Owner", "" + input.source);
        return result;
    }

    editor::EditPlan extent_restored(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        editor::Item parent = owner(input.related);
        result.state(input.item.identity, "Owner", "" + parent.identity);
        return result;
    }

    editor::EditPlan move_extent(const editor::Item &in item, const editor::Item &in parent,
                                 const editor::Pose &in requested) {
        editor::EditPlan result;
        if (parent.identity == 0) {
            result.diagnostic = "Barrier extent movement requires its owner.";
            return result;
        }
        editor::Vector delta = pose_position(requested) - pose_position(parent.pose);
        double amount = delta.dot(item.pose.forward);
        int slot = int(parseInt(item.saved("ExtentSlot", "0")));
        double minimum_span = slot == 1
            ? amount + 1
            : amount + parseFloat(parent.saved("ExtentOffset" + (slot == 0 ? 2 : 0), "0")) + 1;
        if (amount < -0.5 || minimum_span < 0.5 ||
            delta != item.pose.forward * amount) return result;
        editor::Pose pose = item.pose;
        pose.cell = requested.cell;
        pose.phase_x = requested.phase_x;
        pose.phase_y = requested.phase_y;
        pose.phase_z = requested.phase_z;
        result.set_pose(item.identity, pose);
        result.state(parent.identity, "ExtentOffset" + slot, "" + amount);
        return result;
    }

    editor::SurfaceWalkQueries movement_queries(const editor::MovementInput &in input) {
        return editor::SurfaceWalkQueries();
    }

    editor::EditPlan movement(const editor::MovementInput &in input) {
        editor::Pose requested = input.requested_pose;
        if (requested.cell != input.requested) {
            requested.cell = input.requested;
            requested.phase_x = input.item.pose.phase_x;
            requested.phase_y = input.item.pose.phase_y;
            requested.phase_z = input.item.pose.phase_z;
        }
        return move_extent(input.item, owner(input.related), requested);
    }

    editor::EditPlan extent_changed_pose(const editor::PoseChangeInput &in input) {
        return move_extent(input.item, owner(input.related), input.item.pose);
    }

    editor::MovementPlane movement_plane(const editor::Vector &in center, const editor::Vector &in axis,
                                         const editor::Vector &in side, double first, double last,
                                         const editor::Pose &in target) {
        editor::MovementPlane result;
        result.cell = target.cell;
        result.phase_x = target.phase_x;
        result.phase_y = target.phase_y;
        result.phase_z = target.phase_z;
        result.snap_axis = axis;
        result.vertices = {center + axis * first + side, center + axis * last + side,
                           center + axis * last - side, center + axis * first - side};
        return result;
    }

    // each arrow names its adjacent cell
    editor::ColumnRayQueries movement_plane_queries(const editor::MovementPlanesInput &in input) {
        return editor::ColumnRayQueries();
    }

    editor::MovementPlanes movement_planes(const editor::MovementPlanesInput &in input) {
        editor::MovementPlanes result;
        editor::Vector axis = input.item.pose.forward;
        editor::Vector center = input.item.pose.cell + input.item.pose.offset +
                                editor::Vector(0.5, 0.5, 0.5) - axis * 0.25;
        editor::Vector side = input.camera_forward.cross(axis) * 100;
        double step = input.grid_units / 128.0;
        double half_hit = max(0.25, step * 0.5);
        result.planes.insertLast(movement_plane(center, axis, side, half_hit, -half_hit, input.item.pose));
        result.planes.insertLast(movement_plane(center, axis, side, 101, half_hit,
                                                offset_pose(input.item.pose, axis, step)));
        result.planes.insertLast(movement_plane(center, axis, side, -101, -half_hit,
                                                offset_pose(input.item.pose, axis, -step)));
        return result;
    }
}
