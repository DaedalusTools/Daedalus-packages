namespace faith_plate {
    editor::ValidationPlan target_validation(const editor::ValidationInput &in input) {
        // Targets clear the submerged error.
        editor::ValidationPlan result;
        result.errors = input.errors & ~uint(4);
        return result;
    }

    editor::ControlPresentation control_presentation(const editor::ItemInput &in input) {
        editor::ControlPresentation result;
        result.adjusting = "Adjusting faith-plate flight path.";
        result.failure = "Cannot adjust faith-plate flight path: ";
        return result;
    }
    editor::RelationshipPlan relationship(const editor::RelationshipInput &in input) {
        editor::RelationshipPlan result;
        result.valid = (input.source_type == "faith_plate.plate" || input.source_type == "faith_plate.large_plate") &&
                       input.target_type == "faith_plate.target";
        result.owns_target = true;
        result.maximum_outgoing = result.maximum_incoming = 1;
        return result;
    }
    editor::TraceRequest placement_trace(const editor::TraceInput &in input) {
        editor::TraceRequest result; result.pose = input.item.pose; return result;
    }
    editor::Pose traced_pose(const editor::Item &in self, const editor::Item &in other,
                             const editor::Vector &in hit) {
        editor::Pose pose = other.pose;
        pose.cell = hit; pose.normal = self.pose.normal * -1;
        return pose;
    }
    editor::Item remount(editor::EditPlan &inout result, const editor::Item &in self,
                         const editor::Item &in other, const editor::Vector &in hit) {
        editor::Item moved = other;
        moved.pose = traced_pose(self, other, hit);
        moved.pose.phase_x = self.pose.phase_x; moved.pose.phase_y = self.pose.phase_y;
        moved.pose.phase_z = self.pose.phase_z;
        result.move(other.identity, moved.pose, self.identity);
        return moved;
    }
    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity != 0) return result;
        // Attach at the raw pose before applying the final rotation.
        bool target = is_target(input.item);
        result.create(-1, target ? "plate" : "target", input.item.pose);
        result.connect(target ? -1 : int64(input.item.identity), target ? int64(input.item.identity) : -1,
                       "CONNECTION_CATAPULT_TARGET");
        result.state(target ? -1 : int64(input.item.identity), "CatapultHeight", "3");
        if (!target && input.item.pose.normal.z == -1)
            result.property(input.item.identity, "VerticalAlignment", "1");
        return result;
    }
    editor::ContinuationPlan continuation(const editor::RelatedInput &in input) {
        editor::ContinuationPlan result;
        if (!is_target(input.item) && input.item.pose.normal.z != -1) {
            result.select_after_placement = input.partner.identity;
            result.target_prompt = "Place the faith-plate target.";
        }
        return result;
    }
    editor::EditPlan removing(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity != 0) result.remove(input.partner.identity);
        return result;
    }
    editor::EditPlan property_changed(const editor::PropertyInput &in input) {
        editor::EditPlan result;
        if (input.property != "VerticalAlignment" || input.partner.identity == 0) return result;
        editor::Item self = input.item, other = input.partner;
        if (aligned(self)) other = remount(result, self, other, input.hit);
        if (aligned(other) != aligned(self))
            result.property(other.identity, "VerticalAlignment", aligned(self) ? "1" : "0", false);
        for (uint index = 0; index < other.properties.length(); ++index)
            if (other.properties[index].name == "VerticalAlignment")
                other.properties[index].value = self.property("VerticalAlignment");
        editor::Item plate = is_target(self) ? other : self, target = is_target(self) ? self : other;
        update_height(result, plate, target, height(plate));
        return result;
    }
    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity == 0) return result;
        editor::Item other = input.partner;
        if (!is_target(input.item) && aligned(input.item) &&
            (input.rotating || input.item.pose.normal.z != 0))
            other = remount(result, input.item, other, input.hit);
        editor::Item plate = is_target(input.item) ? other : input.item;
        update_height(result, plate, is_target(input.item) ? input.item : other, height(plate));
        return result;
    }
    editor::ControlPoint control_point(const editor::RelatedInput &in input) {
        editor::ControlPoint result;
        if (input.partner.identity == 0) return result;
        editor::Item plate = is_target(input.item) ? input.partner : input.item;
        editor::Item target = is_target(input.item) ? input.item : input.partner;
        if (plate.saved("Error3", "0") != "0" || (parseInt(plate.saved("errors", "0")) & 8) != 0) return result;
        result.present = true;
        result.position = control(plate, target, projection_aligned(plate, target));
        return result;
    }
    editor::EditPlan drag_control(const editor::ControlInput &in input) {
        editor::EditPlan result;
        editor::Item plate = is_target(input.item) ? input.partner : input.item;
        editor::Item target = is_target(input.item) ? input.item : input.partner;
        editor::Vector delta = position(target) - position(plate);
        if (!aligned(plate) && delta.x == 0 && delta.y == 0) {
            result.diagnostic = "A vertical flight path must be aligned before its height can be dragged.";
            return result;
        }
        update_height(result, plate, target, dragged_height(plate, target, input.dragged));
        return result;
    }
    editor::EditPlan finish_interaction(const editor::ControlInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity == 0) { result.diagnostic = "Faith plate interaction has no partner."; return result; }
        bool same = input.item.pose.cell == input.partner.pose.cell &&
                    input.item.pose.normal.z == input.partner.pose.normal.z;
        bool alignment = input.item.pose.normal.z != 0 &&
                         ((same && (is_target(input.item) || input.viewport_event != 10)) ||
                          projection_aligned(input.item, input.partner));
        result.property(input.item.identity, "VerticalAlignment", alignment ? "1" : "0");
        return result;
    }
    editor::ProbePlan obstruction_queries(const editor::ProbeInput &in input) { return editor::ProbePlan(); }
    editor::EditPlan refresh(const editor::RefreshInput &in input) {
        editor::EditPlan result;
        if (is_target(input.item) || input.partner.identity == 0) return result;
        editor::Pose pose = input.item.pose;
        editor::Vector delta = input.partner.pose.cell - pose.cell;
        delta = delta - pose.normal * delta.dot(pose.normal);
        if (delta == editor::Vector()) return result;
        bool turned = false;
        // Test the final half-turn against the tangent before rotation.
        for (int pass = 0; pass < 2; ++pass) {
            editor::Vector direction =
                delta * (1.0f / (float(math::vector_length(delta)) + 1.1920928955078125e-7f));
            float cosine = float(pose.forward.cross(pose.normal).dot(direction));
            float angle = float(acos(math::max(-1.0f, math::min(1.0f, cosine)))) *
                          float(math::degrees_per_radian());
            bool half_turn = pose.forward.dot(direction) > 0;
            if (angle > 135) { pose.forward = pose.forward.cross(pose.normal); turned = true; }
            if (angle < 45) { pose.forward = pose.normal.cross(pose.forward); turned = true; }
            if (half_turn) { pose.forward = pose.forward * -1; turned = true; }
            if (angle >= 45 && angle <= 135 && !half_turn) break;
        }
        if (turned) result.orient(input.item.identity, pose);
        editor::Item plate = input.item; plate.pose = pose;
        update_height(result, plate, input.partner, height(plate));
        return result;
    }
    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result; result.fine_grid = result.occupancy_fit = true; return result;
    }
}
