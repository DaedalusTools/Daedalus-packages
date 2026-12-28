namespace barrier {
    class ValidationInput {
        editor::Item item;
        uint errors = 0;
        array<editor::ValidationVoxelFact> occupied_voxels;
    }

    editor::ValidationPlan validation(const ValidationInput &in input) {
        // Downward panes permit surface goo, not interior goo.
        editor::ValidationPlan result;
        result.errors = input.errors;
        if ((result.errors & 4) != 0 && input.item.pose.forward.z == -1) {
            result.errors &= ~uint(4);
            for (uint index = 0; index < input.occupied_voxels.length(); ++index)
                if (input.occupied_voxels[index].field_one) result.errors |= 4;
        }
        return result;
    }

    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "BarrierType") {
            result.feedback = "focus";
        } else {
            result.control = "none";
        }
        return result;
    }

    int barrier_type_index(const string &in value) { return value == "glass" ? 0 : value == "grating" ? 1 : -1; }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "g";
        result.handle = editor::HANDLE_FOUR_DIRECTIONS;
        result.occupies_voxel = false;
        result.subtype_property = "BarrierType";
        result.export_offset = editor::Vector(64, 64, 64);
        for (int type = 0; type < 2; ++type) {
            editor::Variant variant;
            variant.id = type == 0 ? "glass" : "grating";
            variant.name = variant.tooltip = type == 0 ? "Glass" : "Grating";
            variant.icon = type == 0 ? "barrier.pane:glass_icon" : "barrier.pane:grating_icon";
            variant.models.insertLast(editor::Asset("barrier.pane:prev_glass_handle_mdl"));
            result.variants.insertLast(variant);
        }
        return result;
    }

    editor::Definition extent_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.deletable = result.copyable = result.occupies_voxel = false;
        result.pseudo_handle = true;
        editor::Variant variant;
        variant.id = "extent";
        variant.name = variant.tooltip = "Barrier extent";
        variant.in_palette = false;
        variant.models.insertLast(editor::Asset("editor_contract:prev_grip_trianglesmall_handle_mdl", "editor_contract:prev_mats_grip_png_handle"));
        result.variants.insertLast(variant);
        return result;
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = true;
        result.preserve_drag_grab = true;
        return result;
    }

    editor::GridPlan extent_grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = result.owned_footprint = true;
        result.shared_owner_footprint = true;
        return result;
    }

    editor::SurfaceFootprintPlan footprint(const PaneInput &in input) {
        editor::SurfaceFootprintPlan result;
        Bounds shape = bounds(input.item, input.related, input.chamber_origin, input.chamber_size);
        editor::Vector phase(input.item.pose.phase_x, input.item.pose.phase_y, input.item.pose.phase_z);
        editor::Vector minimum(floor(shape.exact_minimum.x * 4 + phase.x + 0.000001),
                               floor(shape.exact_minimum.y * 4 + phase.y + 0.000001),
                               floor(shape.exact_minimum.z * 4 + phase.z + 0.000001));
        editor::Vector maximum(floor(shape.exact_maximum.x * 4 + phase.x - 0.000001),
                               floor(shape.exact_maximum.y * 4 + phase.y - 0.000001),
                               floor(shape.exact_maximum.z * 4 + phase.z - 0.000001));
        int sheet_axis = input.item.pose.forward.x != 0 ? 0 : input.item.pose.forward.y != 0 ? 1 : 2;
        double anchor = coordinate(input.item.pose.cell, sheet_axis) * 4 + coordinate(phase, sheet_axis);
        if (coordinate(input.item.pose.forward, sheet_axis) < 0) anchor += 3;
        set_coordinate(minimum, sheet_axis, anchor);
        set_coordinate(maximum, sheet_axis, anchor);
        int axis = input.item.pose.normal.x != 0 ? 0 : input.item.pose.normal.y != 0 ? 1 : 2;
        int first = (axis + 1) % 3, second = (axis + 2) % 3;
        result.first_minimum = int(coordinate(minimum, first));
        result.first_maximum = int(coordinate(maximum, first));
        result.second_minimum = int(coordinate(minimum, second));
        result.second_maximum = int(coordinate(maximum, second));
        return result;
    }

    editor::OccupancyPlan extent_occupancy(const editor::ItemInput &in input) {
        return editor::OccupancyPlan();
    }

    editor::ExportPlan extent_export(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_contents = 12;
        return result;
    }

    editor::PointEntities extent_points(const editor::ExportInput &in input) {
        return editor::PointEntities();
    }

    editor::SurfaceRegistrationPlan surface_registration(const editor::ItemInput &in input) {
        editor::SurfaceRegistrationPlan result;
        result.room_local = true;
        result.supports_mounting = result.stops_projection = true;
        result.support_order = result.projection_order = 0;
        return result;
    }

    editor::SurfaceProbePlan surface_probe(const editor::SurfaceProbeInput &in input) {
        editor::SurfaceProbePlan result;
        Bounds shape = bounds(input.item, input.related, input.chamber_origin, input.chamber_size);
        uint mask = input.item.property("BarrierType", "glass") == "glass" ? 0x20 : 0x40;
        if (!shape.usable || (input.flags & mask) == 0) return result;
        editor::Vector normal = input.item.pose.forward;
        double plane = input.item.pose.cell.dot(normal);
        editor::Vector on_plane, other;
        if (input.first.dot(normal) == plane) {
            on_plane = input.first;
            other = input.second;
        } else if (input.second.dot(normal) == plane) {
            on_plane = input.second;
            other = input.first;
        } else return result;
        if (other - on_plane != normal * -1 || !contains(shape, on_plane)) return result;
        result.hit = true;
        result.offset = normal.z > 0 ? 0.05 : -0.05;
        return result;
    }
}
