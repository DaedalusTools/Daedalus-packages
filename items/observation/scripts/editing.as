namespace observation {
    editor::RelationshipPlan relationship(const editor::RelationshipInput &in input) {
        editor::RelationshipPlan result;
        result.valid = input.source_type == "observation.window" &&
                       input.target_type == "observation.extent";
        result.owns_target = true;
        result.target_follows_source_settling = true;
        result.maximum_outgoing = 2;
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
            if (related[index].type == "observation.extent" &&
                parseInt(related[index].saved("ExtentSlot", "-1")) == slot) return related[index];
        return editor::Item();
    }

    editor::Item owner(const array<editor::Item> &in related) {
        for (uint index = 0; index < related.length(); ++index)
            if (related[index].type == "observation.window")
                return related[index];
        return editor::Item();
    }

    editor::Vector horizontal_axis(const editor::Pose &in pose, int slot) {
        editor::Vector side = editor::Vector(0, 0, 1).cross(pose.normal);
        return slot == 0 ? side : side * -1;
    }

    editor::Vector pose_position(const editor::Pose &in pose) {
        return pose.cell + editor::Vector(pose.phase_x, pose.phase_y, pose.phase_z) * 0.25;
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

    editor::Pose extent_pose(const editor::Pose &in parent, int slot, double distance) {
        editor::Vector axis = horizontal_axis(parent, slot);
        editor::Pose result = offset_pose(parent, axis, distance);
        result.normal = parent.normal;
        result.forward = axis;
        return result;
    }

    void create_extent(editor::EditPlan &inout result, const editor::Item &in item, int slot) {
        int64 reference = -1 - slot;
        double offset = parseFloat(item.saved("ExtentOffset" + slot, "0"));
        editor::Pose pose = extent_pose(item.pose, slot, offset);
        result.create(reference, "extent", pose);
        result.set_pose(reference, pose);
        result.state(reference, "ExtentSlot", "" + slot);
        result.connect(item.identity, reference, "CONNECTION_OBSERVATION_TO_EXTENT");
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::EditPlan result;
        if (input.related.length() != 0) {
            result.diagnostic = "Cannot recreate existing observation room extents.";
            return result;
        }
        for (int slot = 0; slot < 2; ++slot) create_extent(result, input.item, slot);
        return result;
    }

    editor::EditPlan restored(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        for (int slot = 0; slot < 2; ++slot) {
            if (extent(input.related, slot).identity != 0) continue;
            create_extent(result, input.item, slot);
        }
        return result;
    }

    editor::EditPlan removing(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        for (uint index = 0; index < input.related.length(); ++index)
            if (input.related[index].type == "observation.extent") result.remove(input.related[index].identity);
        return result;
    }

    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        editor::EditPlan result;
        for (int slot = 0; slot < 2; ++slot) {
            editor::Item child = extent(input.related, slot);
            if (child.identity == 0) return editor::EditPlan();
            double offset = parseFloat(input.item.saved("ExtentOffset" + slot, "0"));
            result.set_pose(child.identity, extent_pose(input.item.pose, slot, offset));
        }
        return result;
    }

    editor::EditPlan extent_connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan result;
        if (input.added && input.relationship == "CONNECTION_OBSERVATION_TO_EXTENT" &&
            input.target == input.item.identity)
            result.state(input.item.identity, "Owner", "" + input.source);
        return result;
    }

    editor::EditPlan move_extent(const editor::Item &in item, const editor::Item &in parent,
                                 const editor::Pose &in requested) {
        editor::EditPlan result;
        if (parent.identity == 0) {
            result.diagnostic = "Observation room extent movement requires its owner.";
            return result;
        }
        editor::Vector delta = pose_position(requested) - pose_position(parent.pose);
        double amount = delta.dot(item.pose.forward);
        int slot = int(parseInt(item.saved("ExtentSlot", "0")));
        double other = parseFloat(parent.saved("ExtentOffset" + (slot == 0 ? 1 : 0), "0"));
        if (amount + other + 1 < 0.5 || delta != item.pose.forward * amount) return result;
        editor::Pose pose = item.pose;
        pose.cell = requested.cell;
        pose.phase_x = requested.phase_x;
        pose.phase_y = requested.phase_y;
        pose.phase_z = requested.phase_z;
        result.set_pose(item.identity, pose);
        result.state(parent.identity, "ExtentOffset" + slot, "" + amount);
        return result;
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

    editor::SurfaceWalkQueries movement_queries(const editor::MovementInput &in input) {
        return editor::SurfaceWalkQueries();
    }

    editor::ColumnRayQueries movement_plane_queries(const editor::MovementPlanesInput &in input) {
        return editor::ColumnRayQueries();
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

    editor::MovementPlanes movement_planes(const editor::MovementPlanesInput &in input) {
        editor::MovementPlanes result;
        editor::Vector axis = input.item.pose.forward;
        editor::Vector center = input.item.pose.cell + input.item.pose.offset +
                                editor::Vector(0.5, 0.5, 0.5) - axis * 0.25;
        editor::Vector side = input.camera_forward.cross(axis) * 100;
        double step = input.grid_units >= 128 ? 1 : 0.5;
        double half_hit = step * 0.5;
        result.planes.insertLast(movement_plane(center, axis, side, half_hit, -half_hit, input.item.pose));
        result.planes.insertLast(movement_plane(center, axis, side, 101, half_hit,
                                                offset_pose(input.item.pose, axis, step)));
        result.planes.insertLast(movement_plane(center, axis, side, -101, -half_hit,
                                                offset_pose(input.item.pose, axis, -step)));
        return result;
    }
    editor::GridPlan window_grid(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = true;
        result.occupancy_fit = true;
        result.preserve_drag_grab = true;
        result.permits_invalid_movement = true;
        return result;
    }
}
