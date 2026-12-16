namespace fizzler {
    editor::RelationshipPlan relationship(const editor::RelationshipInput &in input) {
        editor::RelationshipPlan result;
        result.valid = input.source_type == "fizzler.field" && input.target_type == "fizzler.extent";
        result.owns_target = true;
        result.target_follows_source_settling = true;
        result.maximum_outgoing = 2;
        result.maximum_incoming = 1;
        return result;
    }

    // Both extents use the same transverse axis for every mount direction.
    editor::Vector extent_axis(const editor::Pose &in pose) {
        editor::Vector axis = pose.forward.cross(pose.normal);
        return axis.x + axis.y + axis.z < 1 ? axis * -1 : axis;
    }

    editor::Pose extent_pose(const editor::Pose &in parent, int slot, int distance) {
        editor::Vector axis = extent_axis(parent);
        editor::Pose pose = parent;
        pose.cell = parent.cell + axis * (slot == 0 ? -distance : distance);
        pose.forward = axis * (slot == 0 ? -1 : 1);
        pose.normal = parent.forward;
        return pose;
    }

    editor::Item extent_in_slot(const array<editor::Item> &in related, int slot) {
        for (uint index = 0; index < related.length(); ++index)
            if (related[index].child == "extent" &&
                int(parseInt(related[index].saved("HazardSlot", "-1"))) == slot)
                return related[index];
        return editor::Item();
    }

    string cell_text(const editor::Vector &in cell) {
        return "" + int(cell.x) + " " + int(cell.y) + " " + int(cell.z);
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

    // Create and connect both extents before caching their distances at zero.
    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::EditPlan result;
        if (input.related.length() != 0 || input.partner.identity != 0) {
            result.diagnostic = "Cannot recreate an existing fizzler extent family.";
            return result;
        }
        for (int slot = 0; slot < 2; ++slot) {
            int64 reference = -1 - slot;
            result.create(reference, "extent", extent_pose(input.item.pose, slot, 0));
            result.state(reference, "HazardSlot", "" + slot);
            result.state(reference, "LastHazardPosition", cell_text(input.item.pose.cell));
            result.connect(input.item.identity, reference, "CONNECTION_BARRIER_ANCHOR_TO_EXTENT");
        }
        result.state(input.item.identity, "HazardDistance0", "0");
        result.state(input.item.identity, "HazardDistance1", "0");
        result.state(input.item.identity, "HazardType", input.item.property("HazardType", "fizzler"));
        return result;
    }

    editor::EditPlan restored(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        result.state(input.item.identity, "HazardType", input.item.property("HazardType", "fizzler"));
        for (int slot = 0; slot < 2; ++slot) {
            editor::Item child = extent_in_slot(input.related, slot);
            if (child.identity == 0) continue;
            int distance = int(abs((child.pose.cell - input.item.pose.cell).dot(extent_axis(input.item.pose))));
            result.state(input.item.identity, "HazardDistance" + slot, "" + distance);
        }
        return result;
    }

    editor::EditPlan property_changed(const editor::PropertyInput &in input) {
        editor::EditPlan result;
        if (input.property == "HazardType")
            result.state(input.item.identity, "HazardType", input.item.property("HazardType", "fizzler"));
        return result;
    }

    editor::EditPlan removing(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        for (uint index = 0; index < input.related.length(); ++index)
            if (input.related[index].child == "extent")
                result.remove(input.related[index].identity);
        return result;
    }

    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        editor::EditPlan result;
        editor::Item first = extent_in_slot(input.related, 0), second = extent_in_slot(input.related, 1);
        if (first.identity == 0 || second.identity == 0) return result;
        int first_distance = int(parseInt(input.item.saved("HazardDistance0", "0")));
        int second_distance = int(parseInt(input.item.saved("HazardDistance1", "0")));
        editor::Pose first_pose = extent_pose(input.item.pose, 0, first_distance);
        editor::Pose second_pose = extent_pose(input.item.pose, 1, second_distance);
        first_pose.offset = first.pose.offset;
        second_pose.offset = second.pose.offset;
        result.set_pose(second.identity, second_pose, input.item.identity);
        result.set_pose(first.identity, first_pose, input.item.identity);
        result.state(second.identity, "LastHazardPosition", cell_text(second_pose.cell));
        result.state(first.identity, "LastHazardPosition", cell_text(first_pose.cell));
        return result;
    }

    editor::EditPlan connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan result;
        if (input.target != input.item.identity) return result;
        if ((input.added && !input.restoring && input.total_inputs == 1) ||
            (!input.added && input.total_inputs == 0))
            result.property(input.item.identity, "StartEnabled", input.added ? "0" : "1");
        return result;
    }
}
