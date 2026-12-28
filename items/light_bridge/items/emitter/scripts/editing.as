namespace light_bridge {
    editor::EditPlan placed(const editor::PlacementInput &in input) {
        return editor::EditPlan();
    }

    editor::TraceRequest placement_trace(const editor::TraceInput &in input) {
        editor::TraceRequest result;
        result.pose = input.item.pose;
        return result;
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = true;
        return result;
    }

    editor::ValidationPlan validation(const editor::ValidationInput &in input) {
        // Only an occupied emitter anchor keeps error bit 2.
        editor::ValidationPlan result;
        result.errors = input.anchor_occupied ? input.errors : input.errors & ~uint(4);
        return result;
    }

    editor::ProjectionRay field_ray(const editor::Item &in item) {
        editor::ProjectionRay result;
        result.start = item.pose.cell;
        result.direction = item.pose.normal;
        result.flags = 0x20;
        return result;
    }

    editor::SurfaceRegistrationPlan surface_registration(const editor::ItemInput &in input) {
        // The emitter both supports mounted items and blocks projection.
        editor::SurfaceRegistrationPlan result;
        result.room_local = true;
        result.supports_mounting = result.stops_projection = true;
        result.exposes_placement_faces = true;
        result.support_within_owner_strip = true;
        result.support_order = result.projection_order = 100;
        return result;
    }

    editor::ProjectionQueries surface_probe_queries(const editor::SurfaceProbeInput &in input) {
        editor::ProjectionQueries result;
        if ((input.flags & 0x10) != 0 && input.item.pose.forward.z != 0)
            result.rays.insertLast(field_ray(input.item));
        return result;
    }

    editor::SurfaceProbePlan surface_probe(const editor::SurfaceProbeInput &in input) {
        // Check the two endpoints and the vertical crossing separately.
        editor::SurfaceProbePlan result;
        if ((input.flags & 0x10) == 0 || input.item.pose.forward.z == 0 || input.projection_hits.length() == 0)
            return result;
        editor::Vector normal = input.item.pose.normal;
        editor::Vector lateral = input.item.pose.forward.cross(normal);
        editor::Vector first = input.first - input.item.pose.cell;
        editor::Vector second = input.second - input.item.pose.cell;
        if (first.dot(normal) < -0.5 || (input.second - input.projection_hits[0]).dot(normal) > 0.5 ||
            abs(first.dot(lateral)) > 0.25 || abs(second.dot(lateral)) > 0.25)
            return result;
        double other_z = input.item.pose.cell.z + (input.item.pose.offset.z > 0 ? 1 : -1);
        result.hit = (input.second.z == input.item.pose.cell.z && input.first.z == other_z) ||
                     (input.first.z == input.item.pose.cell.z && input.second.z == other_z);
        result.offset = 0.5;
        if (input.item.pose.offset.z != 0) {
            result.offset -= abs(input.item.pose.offset.z);
            if (input.item.pose.forward.z < 0)
                result.offset = -result.offset;
        }
        return result;
    }
}
