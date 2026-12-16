namespace rail {
    class ValidationInput {
        editor::Item item;
        array<editor::Item> related;
        uint errors = 0;
        int standard_inputs = 0;
        array<editor::ValidationVoxelFact> occupied_voxels;
    }

    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "StartActive") {
            result.enabled = input.item.property("Oscillate", "1") == "0";
        } else if (!(input.property == "Oscillate" || input.property == "AutoDrop")) {
            result.control = "none";
        }
        return result;
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "raillift"; result.handle = editor::HANDLE_FOUR_DIRECTIONS; result.facing = editor::FACING_DOWN;
        result.export_offset = editor::Vector(64, 64, 64);
        result.subtype_property = "SurfaceType";
        result.hidden_properties = {"ConnectionCount", "TravelDistance", "TravelDirection", "StartingPosition", "Speed"};
        result.input_channels = {"CONNECTION_STANDARD"};
        result.property_effects = {editor::Field("ConnectionCount", "1")};
        array<string> names = {"glass", "black", "white"};
        array<string> labels = {"Track Platform", "Non-Portalable Track Platform", "Portalable Track Platform"};
        for (int index = 0; index < 3; ++index) {
            editor::Variant variant;
            variant.id = names[index]; variant.name = variant.tooltip = labels[index];
            variant.in_palette = index == 0; variant.icon = "rail.platform:icon";
            variant.models = {
                editor::Asset(index == 0 ? "rail.platform:prev_arm_motion_plat_mdl" :
                              "rail:" + names[index] + "_editor_model"),
                editor::Asset("rail.platform:prev_arm_motion_plat_rail_mdl"), editor::Asset("rail.platform:prev_arm_motion_plat_rail_inwater_mdl")};
            variant.sounds = {editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
                editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
                editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
                editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")};
            result.variants.insertLast(variant);
        }
        return result;
    }

    editor::Definition extent_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.deletable = result.copyable = result.occupies_voxel = false;
        result.pseudo_handle = true;
        editor::Variant variant;
        variant.id = "extent"; variant.name = variant.tooltip = "Track extent"; variant.in_palette = false;
        variant.models = {editor::Asset("editor_contract:prev_grip_trianglesmall_handle_mdl")};
        result.variants.insertLast(variant);
        return result;
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = true;
        result.owned_footprint = input.item.child == "extent";
        return result;
    }

    editor::OccupancyPlan extent_occupancy(const editor::ItemInput &in input) {
        return editor::OccupancyPlan();
    }

    void append_occupancy(editor::OccupancyPlan &inout result, const editor::Vector &in cell,
                          const editor::Vector &in normal, bool anchor) {
        editor::OccupiedVoxel volume;
        volume.position = cell; volume.collide_type = volume.collide_against = 0xfffffffb;
        volume.anchor = anchor; volume.full = true; result.voxels.insertLast(volume);
        editor::OccupiedVoxel embedded;
        embedded.position = cell - normal; embedded.collide_type = embedded.collide_against = 0xffffffff;
        embedded.embedded = embedded.full = true; result.voxels.insertLast(embedded);
        editor::OccupiedVoxel face;
        face.position = cell; face.collide_type = 4;
        editor::Vector first = normal.x != 0 ? editor::Vector(0, 1, 0) : editor::Vector(1, 0, 0);
        editor::Vector second = normal.z != 0 ? editor::Vector(0, 1, 0) : editor::Vector(0, 0, 1);
        editor::Vector shift = normal.x + normal.y + normal.z < 0 ? normal * -3 : editor::Vector();
        for (int x = 0; x < 4; ++x)
            for (int y = 0; y < 4; ++y) {
                editor::VoxelSurface sample;
                sample.position = shift + first * x + second * y;
                sample.normal = normal; sample.has_normal = true; face.surfaces.insertLast(sample);
            }
        result.voxels.insertLast(face);
    }

    // Add the platform first, then each usable extent's cells from its end inward.
    editor::OccupancyPlan occupancy(const editor::OccupancyInput &in input) {
        editor::OccupancyPlan result; result.visible = !input.item.hidden; result.replace_voxels = true;
        editor::Vector base = input.item.pose.cell, normal = input.item.pose.normal;
        append_occupancy(result, base, normal, true);
        for (int slot = 0; slot < 4; ++slot) {
            editor::Item child = extent(input.related, slot);
            if (child.identity == 0 || child.saved("byte10", "0") != "0") return result;
        }
        for (int slot = 0; slot < 4; ++slot) {
            editor::Item child = extent(input.related, slot);
            editor::Vector direction = child.pose.forward, delta = child.pose.cell - base;
            int distance = int(delta.dot(direction));
            if (distance < 0 || delta != direction * distance) continue;
            for (int step = distance; step > 0; --step)
                append_occupancy(result, base + direction * step, normal, false);
        }
        return result;
    }

    editor::ValidationPlan validation(const ValidationInput &in input) {
        // All occupied voxels must have goo above.
        editor::ValidationPlan result; result.errors = input.errors;
        for (int slot = 0; slot < 4; ++slot)
            if (extent(input.related, slot).identity == 0) {
                result.diagnostic = "Rail requires four distinct owned extent slots."; return result;
            }
        result.errors |= 4;
        for (uint index = 0; index < input.occupied_voxels.length(); ++index)
            if (!input.occupied_voxels[index].above_occupied) result.errors &= ~uint(4);
        if (input.standard_inputs == 0 &&
            (input.item.property("Oscillate") != "1" || input.item.property("StartActive") != "1"))
            result.errors |= 16;
        return result;
    }

    editor::SurfaceRegistrationPlan surface_registration(const editor::ItemInput &in input) {
        editor::SurfaceRegistrationPlan result; result.supports_mounting = true; result.support_order = 500;
        return result;
    }

    editor::SurfaceProbePlan surface_probe(const editor::SurfaceProbeInput &in input) {
        editor::SurfaceProbePlan result;
        result.hit = input.item.pose.normal == editor::Vector(0, 0, -1) &&
                     input.second == input.item.pose.cell && (input.flags & 1) != 0;
        return result;
    }
}
