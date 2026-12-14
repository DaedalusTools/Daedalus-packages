namespace rail {
    editor::Item extent(const array<editor::Item> &in related, int slot) {
        for (uint index = 0; index < related.length(); ++index)
            if (related[index].type == "rail.extent" &&
                parseInt(related[index].saved("ExtentSlot", "-1")) == slot) return related[index];
        return editor::Item();
    }

    editor::Item owner(const array<editor::Item> &in related) {
        for (uint index = 0; index < related.length(); ++index)
            if (related[index].type == "rail.platform") return related[index];
        return editor::Item();
    }

    editor::Vector axis(const editor::Pose &in pose, int slot) {
        editor::Vector side = pose.forward.cross(pose.normal);
        return slot == 0 ? pose.forward : slot == 1 ? side : slot == 2 ? pose.forward * -1 : side * -1;
    }

    editor::RelationshipPlan relationship(const editor::RelationshipInput &in input) {
        editor::RelationshipPlan result;
        result.valid = input.source_type == "rail.platform" && input.target_type == "rail.extent";
        result.owns_target = true; result.target_follows_source_settling = true;
        result.maximum_outgoing = 4; result.maximum_incoming = 1;
        return result;
    }

    editor::RelatedPlan related_policy(const editor::ItemInput &in input) {
        editor::RelatedPlan result; result.single_partner = false; return result;
    }

    editor::RelatedPlan extent_related_policy(const editor::ItemInput &in input) {
        editor::RelatedPlan result; result.owner = true; return result;
    }

    // Scan through the target for empty cells with solid backing; skip coincident targets.
    editor::SurfaceWalk scan(const editor::Item &in parent, const editor::Vector &in direction, int distance) {
        editor::SurfaceWalk result;
        result.start = parent.pose.cell; result.direction = direction;
        result.requires_surface = false; result.include_start = true;
        result.steps = distance == 0 ? 0 : distance + 1;
        result.required_solid = {parent.pose.normal * -1};
        return result;
    }

    editor::Vector scan_end(const array<editor::SurfaceWalkResult> &in walks, uint index,
                            const editor::Vector &in fallback) {
        if (index >= walks.length() || walks[index].positions.length() == 0) return fallback;
        return walks[index].positions[walks[index].positions.length() - 1];
    }

    editor::Vector extent_axis(const editor::Item &in parent, const editor::Item &in child, int slot) {
        return child.identity != 0 && child.pose.normal == parent.pose.normal ?
               child.pose.forward : axis(parent.pose, slot);
    }

    void update(editor::EditPlan &inout result, const editor::Item &in parent,
                const array<editor::Vector> &in positions, const array<editor::Vector> &in directions) {
        array<int> offsets;
        for (int slot = 0; slot < 4; ++slot) {
            int distance = int((positions[slot] - parent.pose.cell).dot(directions[slot]));
            offsets.insertLast(distance);
            result.state(parent.identity, "ExtentOffset" + slot, "" + distance);
        }
        for (int slot = 0; slot < 4; ++slot) {
            if (offsets[slot] == 0) continue;
            editor::Vector a = positions[slot], b = positions[(slot + 2) % 4];
            editor::Vector lower(a.x < b.x ? a.x : b.x, a.y < b.y ? a.y : b.y, a.z < b.z ? a.z : b.z);
            editor::Vector upper(a.x > b.x ? a.x : b.x, a.y > b.y ? a.y : b.y, a.z > b.z ? a.z : b.z);
            editor::Vector delta = upper - lower;
            int intervals = int(abs(delta.x) + abs(delta.y) + abs(delta.z));
            if (intervals == 0) return;
            editor::Vector travel = delta * (1.0 / intervals);
            double fraction = (parent.pose.cell - lower).dot(travel) / intervals;
            bool reverse = fraction >= 0.5;
            if (reverse) travel = travel * -1;
            double facing = travel.dot(parent.pose.forward);
            string angles = facing == 1 ? "0 0 0" : facing == -1 ? "0 180 0" :
                            travel.dot(parent.pose.forward.cross(parent.pose.normal)) == 1 ? "0 270 0" : "0 90 0";
            result.property(parent.identity, "StartingPosition", "" + (reverse ? 1 - fraction : fraction), false);
            result.property(parent.identity, "TravelDistance", "" + (intervals * 128), false);
            result.property(parent.identity, "TravelDirection", angles, false);
            return;
        }
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::EditPlan result;
        if (input.related.length() != 0) {
            result.diagnostic = "Cannot recreate an existing rail extent family."; return result;
        }
        for (int slot = 0; slot < 4; ++slot) {
            int64 reference = -1 - slot;
            editor::Pose pose = input.item.pose; pose.forward = axis(pose, slot);
            result.create(reference, "extent", pose);
            result.state(reference, "ExtentSlot", "" + slot);
            result.state(reference, "EndHandle", "0");
            result.connect(input.item.identity, reference, "CONNECTION_BARRIER_ANCHOR_TO_EXTENT");
            result.state(input.item.identity, "ExtentOffset" + slot, "0");
        }
        return result;
    }

    editor::EditPlan removing(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        for (uint index = 0; index < input.related.length(); ++index) result.remove(input.related[index].identity);
        return result;
    }

    editor::EditPlan extent_connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan result;
        if (input.added && input.relationship == "CONNECTION_BARRIER_ANCHOR_TO_EXTENT")
            result.state(input.item.identity, "Owner", "" + input.source);
        return result;
    }

    editor::EditPlan extent_restored(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        editor::Item parent = owner(input.related);
        if (parent.identity != 0) result.state(input.item.identity, "Owner", "" + parent.identity);
        result.state(input.item.identity, "EndHandle", "0");
        return result;
    }

    editor::SurfaceWalkQueries movement_queries(const editor::MovementInput &in input) {
        editor::SurfaceWalkQueries result;
        if (input.item.child == "platform") {
            for (int slot = 0; slot < 4; ++slot) {
                editor::Item child = extent(input.related, slot);
                editor::Vector direction = extent_axis(input.item, child, slot);
                int distance = int(parseInt(input.item.saved("ExtentOffset" + slot, "0")));
                if (distance < 0) distance = 0;
                result.walks.insertLast(scan(input.item, direction, distance));
            }
        } else {
            editor::Item parent = owner(input.related);
            if (parent.identity != 0) {
                int slot = int(parseInt(input.item.saved("ExtentSlot", "-1")));
                if (slot < 0 || slot >= 4) return result;
                editor::Vector direction = extent_axis(parent, input.item, slot);
                int distance = int((input.requested - parent.pose.cell).dot(direction));
                result.walks.insertLast(scan(parent, direction, distance < 0 ? 0 : distance));
            }
        }
        return result;
    }

    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        editor::EditPlan result;
        array<editor::Vector> positions, directions;
        for (int slot = 0; slot < 4; ++slot) {
            editor::Item child = extent(input.related, slot);
            if (child.identity == 0) {
                result.diagnostic = "Rail movement requires four owned extents."; return result;
            }
            editor::Pose pose = input.item.pose;
            pose.forward = extent_axis(input.item, child, slot);
            pose.cell = input.rotating ? child.pose.cell : scan_end(input.walks, uint(slot), pose.cell);
            positions.insertLast(pose.cell); directions.insertLast(pose.forward);
            if (!input.rotating) result.set_pose(child.identity, pose, input.item.identity);
        }
        update(result, input.item, positions, directions);
        return result;
    }

    editor::EditPlan move_extent(const editor::Item &in item, const editor::Item &in parent,
                                 const editor::Vector &in requested,
                                 const array<editor::SurfaceWalkResult> &in walks) {
        editor::EditPlan result;
        if (parent.identity == 0) {
            result.diagnostic = "Rail extent movement requires its owner."; return result;
        }
        int slot = int(parseInt(item.saved("ExtentSlot", "-1")));
        if (slot < 0 || slot >= 4) {
            result.diagnostic = "Rail extent movement requires a valid owned slot."; return result;
        }
        editor::Vector delta = requested - parent.pose.cell, direction = extent_axis(parent, item, slot);
        if (delta.dot(parent.pose.normal) != 0 || delta.dot(direction.cross(parent.pose.normal)) != 0 ||
            delta.dot(direction) < 0) return result;
        if (parseInt(parent.saved("ExtentOffset" + ((slot + 1) % 4), "0")) != 0 ||
            parseInt(parent.saved("ExtentOffset" + ((slot + 3) % 4), "0")) != 0) return result;
        editor::Pose pose = item.pose;
        pose.normal = parent.pose.normal;
        pose.forward = direction;
        pose.cell = scan_end(walks, 0, parent.pose.cell);
        result.set_pose(item.identity, pose, parent.identity);
        array<editor::Vector> positions, directions;
        for (int sibling_slot = 0; sibling_slot < 4; ++sibling_slot) {
            editor::Vector sibling_direction = axis(pose, (sibling_slot - slot + 4) % 4);
            int distance = int(parseInt(parent.saved("ExtentOffset" + sibling_slot, "0")));
            positions.insertLast(slot == sibling_slot ? pose.cell :
                                 parent.pose.cell + sibling_direction * distance);
            directions.insertLast(sibling_direction);
        }
        update(result, parent, positions, directions);
        return result;
    }

    editor::EditPlan movement(const editor::MovementInput &in input) {
        return move_extent(input.item, owner(input.related), input.requested, input.walks);
    }

    editor::EditPlan extent_changed_pose(const editor::PoseChangeInput &in input) {
        return move_extent(input.item, owner(input.related), input.item.pose.cell, input.walks);
    }
}
