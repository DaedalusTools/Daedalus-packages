namespace paint {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "DropperEnabled") {
            if (input.accepted != "" && input.previous != input.accepted)
                result.feedback = input.accepted == "1" ? "enable" : "disable";
        } else if (input.property == "PaintFlowType" || input.property == "AllowStreak" || input.property == "StartEnabled") {
            result.enabled = input.item.property("DropperEnabled", "1") != "0";
            if (input.property == "PaintFlowType") result.feedback = "focus";
        } else if (input.property == "PaintType") {
            result.feedback = "focus";
        } else {
            result.control = "none";
        }
        return result;
    }

    bool is_dropper(const editor::Item &in item) { return item.child == "dropper"; }
    editor::Vector parse_vector(const string &in text) {
        array<int> values;
        uint cursor = 0;
        while (cursor < text.length() && values.length() < 3) {
            if (text[cursor] <= 32) { ++cursor; continue; }
            uint consumed = 0;
            values.insertLast(int(parseInt(text.substr(cursor), 10, consumed)));
            if (consumed == 0) break;
            cursor += consumed;
        }
        return values.length() == 3 ? editor::Vector(values[0], values[1], values[2]) : editor::Vector();
    }
    string vector_text(const editor::Vector &in value) {
        return "" + int(value.x) + " " + int(value.y) + " " + int(value.z);
    }
    editor::Vector phase(const editor::Pose &in pose) {
        return editor::Vector(pose.phase_x, pose.phase_y, pose.phase_z) * .25;
    }
    editor::Vector surface(const editor::Pose &in pose) {
        return pose.cell + editor::Vector(.5, .5, .5) - pose.normal * .5 + phase(pose);
    }
    editor::Pose cached(const editor::Item &in self, const editor::Item &in partner) {
        editor::Pose pose = partner.pose;
        if (self.saved("PartnerPosition") != "" && self.saved("PartnerNormal") != "") {
            pose.cell = parse_vector(self.saved("PartnerPosition"));
            pose.normal = parse_vector(self.saved("PartnerNormal"));
            editor::Vector lattice = parse_vector(self.saved("PartnerPhase", "0 0 0"));
            pose.phase_x = int(lattice.x); pose.phase_y = int(lattice.y); pose.phase_z = int(lattice.z);
        }
        if (pose.cell == self.pose.cell && pose.normal == self.pose.normal) {
            pose.phase_x = self.pose.phase_x; pose.phase_y = self.pose.phase_y; pose.phase_z = self.pose.phase_z;
        } else if (pose.cell == partner.pose.cell && pose.normal == partner.pose.normal) {
            pose.phase_x = partner.pose.phase_x; pose.phase_y = partner.pose.phase_y; pose.phase_z = partner.pose.phase_z;
        }
        return pose;
    }
    void cache(editor::EditPlan &inout plan, int64 target, const editor::Pose &in pose) {
        plan.state(target, "PartnerPosition", vector_text(pose.cell));
        plan.state(target, "PartnerNormal", vector_text(pose.normal));
        plan.state(target, "PartnerPhase", "" + pose.phase_x + " " + pose.phase_y + " " + pose.phase_z);
    }
    bool feasible(const editor::Pose &in dropper, const editor::Pose &in splat) {
        editor::Vector delta = surface(splat) - surface(dropper);
        return dropper.normal.z == 0 && delta.z < 0 && delta.dot(dropper.normal) > 1 &&
               delta.dot(dropper.normal.cross(editor::Vector(0, 0, 1))) == 0;
    }

    editor::Pose resolved(const editor::Item &in self, const editor::Item &in partner,
                          const array<editor::Vector> &in hits, bool keep_cached = true) {
        editor::Pose current = partner.pose, previous = cached(self, partner);
        int event = int(parseInt(self.saved("viewportEvent", "0")));
        if (!is_dropper(self)) {
            if (event != 9 && event != 10) return current;
            if (partner.enabled() && feasible(previous, self.pose)) return previous;
            if (self.pose.normal.z == 0) return current;
        } else {
            if (event != 9) return current;
            if (keep_cached && previous.normal.z != -1) return previous;
        }
        editor::Pose pose = current;
        bool from_cached = is_dropper(self) && keep_cached && previous.normal.z == -1;
        pose.cell = hits.length() > (from_cached ? 1 : 0) ? hits[from_cached ? 1 : 0] : current.cell;
        pose.normal = (from_cached ? previous.normal : self.pose.normal) * -1;
        pose.phase_x = self.pose.phase_x; pose.phase_y = self.pose.phase_y; pose.phase_z = self.pose.phase_z;
        if (pose.cell == current.cell && pose.normal == current.normal &&
            !(pose.cell == self.pose.cell && pose.normal == self.pose.normal)) {
            pose.phase_x = current.phase_x; pose.phase_y = current.phase_y; pose.phase_z = current.phase_z;
        } else if (pose.cell == previous.cell && pose.normal == previous.normal &&
                   !(pose.cell == self.pose.cell && pose.normal == self.pose.normal)) {
            pose.phase_x = previous.phase_x; pose.phase_y = previous.phase_y; pose.phase_z = previous.phase_z;
        }
        return pose;
    }
    editor::TerrainQueries terrain_queries(const editor::RelatedInput &in input) {
        editor::TerrainQueries result;
        editor::TraceRequest ray;
        ray.pose = input.item.pose;
        result.rays.insertLast(ray);
        if (input.partner.identity != 0) {
            ray.pose = cached(input.item, input.partner);
            ray.pose.phase_x = input.item.pose.phase_x; ray.pose.phase_y = input.item.pose.phase_y;
            ray.pose.phase_z = input.item.pose.phase_z;
            ray.pose.forward = ray.pose.normal.z != 0 ? editor::Vector(1, 0, 0) : editor::Vector(0, 0, 1);
            result.rays.insertLast(ray);
        }
        result.embedded_cells.insertLast(input.item.pose.cell - input.item.pose.normal);
        return result;
    }
    editor::TraceRequest placement_trace(const editor::TraceInput &in input) {
        editor::TraceRequest result; result.pose = input.item.pose; result.flags = 0x20;
        if (input.reverse) {
            result.pose.cell = input.hit;
            result.pose.normal = input.item.pose.normal * -1;
        }
        return result;
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity != 0) return result;
        bool dropper = is_dropper(input.item);
        editor::Pose pose = input.item.pose;
        pose.cell = input.hit; pose.normal = pose.normal * -1; pose.offset = editor::Vector();
        result.create(-1, dropper ? "splat" : "dropper", pose);
        result.connect(dropper ? -1 : int64(input.item.identity), dropper ? int64(input.item.identity) : -1,
                       "CONNECTION_PAINT_DROPPER");
        if (!dropper && input.hit == input.item.pose.cell) {
            editor::Pose moved = input.item.pose; moved.cell = input.reverse_hit;
            result.move(input.item.identity, moved, -1);
        }
        if (!dropper) {
            result.validate(-1);
            if (input.item.pose.normal.z == 0)
                result.property(input.item.identity, "DropperEnabled", "0");
            for (uint index = 0; index < input.item.properties.length(); ++index) {
                editor::Field field = input.item.properties[index];
                result.property(-1, field.name,
                                field.name == "DropperEnabled" && input.item.pose.normal.z == 0 ? "0" : field.value);
            }
        }
        string enabled = !dropper && input.item.pose.normal.z == 0 ? "0" :
                         input.item.property("DropperEnabled", "1");
        result.state(input.item.identity, "Enabled", enabled);
        result.state(-1, "Enabled", dropper ? "1" : enabled);
        return result;
    }
    editor::EditPlan restored(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        result.state(input.item.identity, "ProjectionDirty", "1");
        if (!is_dropper(input.item) && input.partner.identity != 0)
            result.state(input.partner.identity, "Enabled", input.item.property("DropperEnabled", "1"));
        return result;
    }
    editor::EditPlan removing(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity != 0) result.remove(input.partner.identity);
        return result;
    }
    editor::EditPlan property_changed(const editor::PropertyInput &in input) {
        editor::EditPlan result;
        string key = input.property, value = input.item.property(key);
        bool dropper = is_dropper(input.item);
        bool coordinated = key == "PaintType" || key == "DropperEnabled" || key == "AllowStreak" ||
                           key == "PaintFlowType" || key == "StartEnabled";
        if (input.partner.identity != 0 && input.partner.has_property(key) &&
            (!dropper || coordinated) && input.partner.property(key) != value)
            result.property(input.partner.identity, key, value, !dropper || key == "PaintType" || key == "DropperEnabled");
        if (key == "DropperEnabled") {
            result.state(input.item.identity, "Enabled", value);
            if (input.partner.identity != 0) result.state(input.partner.identity, "Enabled", value);
        }
        return result;
    }
    editor::EditPlan connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan result;
        if (input.relationship == "CONNECTION_PAINT_DROPPER" && input.added && input.partner.identity != 0) {
            cache(result, input.item.identity, input.partner.pose);
            cache(result, input.partner.identity, input.item.pose);
        }
        if (is_dropper(input.item) && input.relationship == "CONNECTION_STANDARD" &&
            ((input.added && !input.restoring && input.standard_inputs == 1) ||
             (!input.added && input.standard_inputs == 0)))
            result.property(input.item.identity, "StartEnabled", input.added ? "0" : "1");
        return result;
    }
    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity == 0) return result;
        editor::Pose pose = resolved(input.item, input.partner, input.trace_hits);
        result.remount(input.partner.identity, pose);
        result.snapshot_pose(input.item.identity, input.partner.identity, "Partner");
        result.snapshot_pose(input.partner.identity, input.item.identity, "Partner");
        result.state(is_dropper(input.item) ? input.item.identity : input.partner.identity, "ProjectionDirty", "1");
        return result;
    }
    editor::ValidationPlan validate(const editor::ValidationInput &in input) {
        editor::ValidationPlan result;
        if (!is_dropper(input.item)) {
            result.errors = input.errors & ~15;
            bool invalid = input.collision;
            for (uint index = 0; index < input.solids.length(); ++index)
                invalid = invalid || input.solids[index].solid != input.solids[index].expected;
            if (invalid) result.errors |= 1;
            if (input.partner.identity != 0 && input.partner.enabled() && input.item.pose.normal.z == 0 &&
                !feasible(cached(input.item, input.partner), input.item.pose)) result.errors |= 8;
            return result;
        }
        if (!input.item.enabled()) return result;
        if (input.item.pose.normal.z != 0 && input.partner.identity == 0) {
            result.diagnostic = "Enabled vertical paint dropper requires its splat.";
            return result;
        }
        result.errors = input.errors;
        editor::Pose endpoint = resolved(input.item, input.partner, input.trace_hits);
        bool blocked = input.embedded_occupied.length() != 0 && input.embedded_occupied[0];
        bool invalid = input.item.pose.normal.z == 0
            ? input.partner.identity == 0 || !feasible(input.item.pose, endpoint) || blocked
            : input.partner.identity == 0 || input.partner.pose.normal.z == 0;
        if (invalid) result.errors |= 8; else result.errors &= ~8;
        if (input.item.pose.normal.z == 1) result.errors |= 1;
        return result;
    }
    editor::ProbePlan obstruction_queries(const editor::ProbeInput &in input) { return editor::ProbePlan(); }
    editor::EditPlan refresh(const editor::RefreshInput &in input) {
        editor::EditPlan result;
        if (!is_dropper(input.item)) return result;
        result.state(input.item.identity, "ProjectionDirty", "0");
        if (input.partner.identity == 0 || !input.item.enabled() || !input.partner.enabled()) {
            result.state(input.item.identity, "PaintDuration", "1");
            result.state(input.item.identity, "PaintTrajectoryValid", "1");
            return result;
        }
        editor::Pose endpoint = resolved(input.item, input.partner, input.trace_hits,
                                         input.item.pose.normal.z == 0);
        editor::Vector launch = surface(input.item.pose) + input.item.pose.normal * .375;
        editor::Vector delta = surface(endpoint) - launch;
        if (delta.z >= 0) {
            result.state(input.item.identity, "PaintTrajectoryValid", "0");
            result.state(input.item.identity, "PaintTrajectoryError", "No finite positive paint flight time.");
            return result;
        }
        double duration = sqrt(-delta.z * 256 / 600);
        double speed = math::horizontal_length(delta) * 128 / duration;
        result.state(input.item.identity, "PaintSpeed", "" + speed);
        result.state(input.item.identity, "PaintDuration", "" + duration);
        result.state(input.item.identity, "PaintTrajectoryValid", "1");
        return result;
    }
}
