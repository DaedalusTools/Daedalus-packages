namespace fizzler {
    editor::Item extent_owner(const array<editor::Item> &in related) {
        return related.length() == 0 ? editor::Item() : related[0];
    }

    editor::EditPlan extent_connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan result;
        if (input.added && input.relationship == "CONNECTION_BARRIER_ANCHOR_TO_EXTENT" &&
            input.target == input.item.identity) {
            result.state(input.item.identity, "Owner", "" + input.source);
            result.state(input.item.identity, "LastHazardPosition", cell_text(input.item.pose.cell));
        }
        return result;
    }

    editor::Vector saved_position(const editor::Item &in item) {
        string text = item.saved("LastHazardPosition");
        int first = text.findFirst(" "), second = first < 0 ? -1 : text.findFirst(" ", first + 1);
        if (first < 0 || second < 0) return item.pose.cell;
        return editor::Vector(parseInt(text.substr(0, first)),
                              parseInt(text.substr(first + 1, second - first - 1)),
                              parseInt(text.substr(second + 1)));
    }

    // Follow the owner's supporting surface and constrain movement to its tangent.
    editor::SurfaceWalkQueries movement_queries(const editor::MovementInput &in input) {
        editor::SurfaceWalkQueries result;
        editor::Item owner = extent_owner(input.related);
        if (owner.identity == 0) return result;
        editor::Vector tangent = input.item.pose.forward;
        editor::Vector delta = input.requested - owner.pose.cell;
        editor::SurfaceWalk walk;
        walk.start = owner.pose.cell;
        walk.direction = tangent * (delta.dot(tangent) < 1 ? -1 : 1);
        walk.lateral = tangent.cross(input.item.pose.normal);
        walk.steps = int(abs(delta.dot(tangent)));
        result.walks.insertLast(walk);
        return result;
    }

    editor::EditPlan constrained_move(const editor::Item &in item, const editor::Item &in owner,
                                      const editor::Vector &in old_position,
                                      const array<editor::SurfaceWalkResult> &in walks,
                                      int selection_state, int viewport_event) {
        editor::EditPlan result;
        if (owner.identity == 0 || walks.length() == 0) {
            result.diagnostic = "Fizzler extent movement requires its owner.";
            return result;
        }
        editor::Vector cursor = owner.pose.cell;
        if (walks[0].positions.length() != 0)
            cursor = walks[0].positions[walks[0].positions.length() - 1];
        editor::Vector tangent = item.pose.forward;
        editor::Vector delta = cursor - owner.pose.cell;
        if (selection_state == 2 && (viewport_event == 9 || viewport_event == 10) &&
            (owner.pose.cell.dot(owner.pose.forward) != cursor.dot(owner.pose.forward) || delta.dot(tangent) < 0)) {
            if (item.pose.cell != old_position) {
                editor::Pose previous = item.pose;
                previous.cell = old_position;
                result.set_pose(item.identity, previous, owner.identity);
                result.state(item.identity, "LastHazardPosition", cell_text(old_position));
            }
            return result;
        }
        editor::Pose pose = item.pose;
        pose.cell = old_position + tangent * ((cursor - old_position).dot(tangent));
        result.set_pose(item.identity, pose, owner.identity);
        result.state(item.identity, "LastHazardPosition", cell_text(pose.cell));
        int slot = int(parseInt(item.saved("HazardSlot", "0")));
        int distance = int(abs((pose.cell - owner.pose.cell).dot(extent_axis(owner.pose))));
        result.state(owner.identity, slot == 0 ? "HazardDistance0" : "HazardDistance1", "" + distance);
        return result;
    }

    editor::EditPlan movement(const editor::MovementInput &in input) {
        return constrained_move(input.item, extent_owner(input.related), input.item.pose.cell, input.walks,
                                input.selection_state, input.viewport_event);
    }

    editor::EditPlan extent_changed_pose(const editor::PoseChangeInput &in input) {
        return constrained_move(input.item, extent_owner(input.related), saved_position(input.item), input.walks,
                                input.selection_state, input.viewport_event);
    }

    editor::ColumnRayQueries movement_plane_queries(const editor::MovementPlanesInput &in input) {
        editor::ColumnRayQueries result;
        editor::Item owner = extent_owner(input.related);
        if (owner.identity == 0) return result;
        editor::ColumnRay ray;
        ray.start = owner.pose.cell;
        ray.direction = owner.pose.normal;
        ray.columns = field_columns(owner, input.grid_units);
        result.rays.insertLast(ray);
        return result;
    }

    void add_movement_plane(editor::MovementPlanes &inout result, const editor::Vector &in pick,
                            const editor::Vector &in a, const editor::Vector &in b,
                            const editor::Vector &in c, const editor::Vector &in d) {
        editor::MovementPlane plane;
        plane.cell = editor::Vector(int(pick.x), int(pick.y), int(pick.z));
        plane.vertices = {a, b, c, d};
        result.planes.insertLast(plane);
    }

    // Keep half-cell midpoints, but truncate the names used for picking.
    editor::MovementPlanes movement_planes(const editor::MovementPlanesInput &in input) {
        editor::MovementPlanes result;
        editor::Item owner = extent_owner(input.related);
        if (owner.identity == 0 || input.rays.length() == 0) return result;
        editor::Vector tangent = input.item.pose.forward, normal = input.item.pose.normal;
        editor::Vector center = (owner.pose.cell + input.rays[0].end) * 0.5;
        center = center + tangent * (input.item.pose.cell - owner.pose.cell).dot(tangent);
        center = center + owner.pose.normal * (input.rays[0].clear * 0.5);
        editor::Vector origin = center + editor::Vector(0.5, 0.5, 0.5) + owner.pose.offset + tangent * 0.25;
        editor::Vector lateral = tangent.cross(normal) * 100;
        editor::Vector width = tangent * 0.6;
        add_movement_plane(result, center, origin + width + lateral, origin - width + lateral,
                           origin - width - lateral, origin + width - lateral);
        for (int sign = 1; sign >= -1; sign -= 2) {
            editor::Vector direction = tangent * sign;
            editor::Vector perpendicular = direction.cross(normal) * 100;
            editor::Vector pick = center + direction;
            editor::Vector base = pick + editor::Vector(0.5, 0.5, 0.5) + owner.pose.offset + tangent * 0.25;
            editor::Vector front = base + direction * 100, back = base - direction * 0.4;
            add_movement_plane(result, pick, front + perpendicular, back + perpendicular,
                               back - perpendicular, front - perpendicular);
        }
        return result;
    }
}
