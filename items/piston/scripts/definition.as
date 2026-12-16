namespace piston {
    class ValidationInput {
        editor::Item item;
        array<editor::Item> related;
        uint errors = 0;
        array<editor::ValidationVoxelFact> occupied_voxels;
    }

    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (!(input.property == "AutoDrop"))
            result.control = "none";
        return result;
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "pl"; result.handle = editor::HANDLE_FOUR_DIRECTIONS;
        result.export_offset = editor::Vector(64, 64, 64);
        result.subtype_property = "PlatformType";
        result.hidden_properties = {"BottomLevel", "TopLevel", "ConnectionCount"};
        result.input_channels = {"CONNECTION_STANDARD"};
        result.property_effects = {editor::Field("ConnectionCount", "1")};
        array<string> labels = {"Piston Platform", "Non-Portalable Piston Platform", "Portalable Piston Platform"};
        array<string> names = {"glass", "black", "white"};
        for (int index = 0; index < 3; ++index) {
            editor::Variant variant;
            variant.id = names[index]; variant.name = variant.tooltip = labels[index];
            variant.in_palette = index == 0; variant.icon = "piston.platform:icon";
            array<string> models = {"piston.platform:prev_piston_grate_mdl", "piston.platform:prev_piston_section01_mdl",
                "piston.platform:prev_piston_section02_mdl", "piston.platform:prev_piston_section03_mdl",
                index == 0 ? "piston.platform:prev_piston_top_mdl" : "piston:" + names[index] + "_editor_model",
                "piston.platform:prev_dest_target_outline_mdl", "piston.platform:prev_piston_tube_mdl"};
            for (uint model = 0; model < models.length(); ++model)
                variant.models.insertLast(editor::Asset(models[model]));
            variant.sounds = {editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
                editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
                editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
                editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")};
            result.variants.insertLast(variant);
        }
        // Embedded declarations start one voxel behind their authored position.
        for (int level = -1; level >= -2; --level) {
            editor::Voxel voxel;
            voxel.position = editor::Vector(0, 0, level);
            voxel.embedded = true; voxel.anchor = false;
            voxel.collide_type = voxel.collide_against = 0;
            result.voxels.insertLast(voxel);
        }
        array<editor::Vector> positions = {
            editor::Vector(-1, 3, 0), editor::Vector(-1, 4, 0), editor::Vector(8, 3, 0), editor::Vector(8, 4, 0),
            editor::Vector(3, -1, 0), editor::Vector(4, -1, 0), editor::Vector(3, 8, 0), editor::Vector(4, 8, 0)};
        array<editor::Vector> signage = {
            editor::Vector(-2, 2, 0), editor::Vector(-2, 5, 0), editor::Vector(9, 2, 0), editor::Vector(9, 5, 0),
            editor::Vector(2, -2, 0), editor::Vector(5, -2, 0), editor::Vector(2, 9, 0), editor::Vector(5, 9, 0)};
        for (uint index = 0; index < positions.length(); ++index) {
            editor::ConnectionPoint point; point.position = positions[index]; point.signage_offset = signage[index];
            point.direction = index < 2 ? editor::Vector(1, 0, 0) : index < 4 ? editor::Vector(-1, 0, 0) :
                              index < 6 ? editor::Vector(0, 1, 0) : editor::Vector(0, -1, 0);
            result.connection_points.insertLast(point);
        }
        return result;
    }

    editor::Definition extent_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.deletable = result.copyable = result.occupies_voxel = false;
        result.pseudo_handle = true;
        editor::Variant variant;
        variant.id = "extent"; variant.name = variant.tooltip = "Piston extent"; variant.in_palette = false;
        variant.models = {editor::Asset("piston.extent:prev_grip_sphere_handle_mdl"), editor::Asset("piston.extent:prev_dest_arrow_mdl")};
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

    // Add two embedded records, then TopLevel copies starting at the base.
    editor::OccupancyPlan occupancy(const editor::OccupancyInput &in input) {
        editor::OccupancyPlan result; result.visible = !input.item.hidden; result.replace_voxels = true;
        editor::Vector normal = input.item.pose.normal;
        for (int level = -1; level >= -2; --level) {
            editor::OccupiedVoxel embedded;
            embedded.position = input.item.pose.cell + normal * level;
            embedded.embedded = embedded.full = true;
            result.voxels.insertLast(embedded);
        }
        editor::OccupiedVoxel base;
        base.position = input.item.pose.cell; base.collide_type = 0x61; base.collide_against = 1;
        base.anchor = base.full = true; result.voxels.insertLast(base);
        editor::OccupiedVoxel face;
        face.position = base.position; face.collide_type = 4;
        // Positive normals use coordinate zero; negative normals use coordinate three.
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
        int top = int(parseInt(input.item.property("TopLevel"))), bottom = int(parseInt(input.item.property("BottomLevel")));
        for (int level = 1; level <= top; ++level) {
            editor::OccupiedVoxel column;
            column.position = base.position + normal * (level - 1);
            column.full = true; column.collide_type = level <= bottom ? 0x63 : 0x61; column.collide_against = 1;
            result.voxels.insertLast(column);
        }
        return result;
    }

    editor::ValidationPlan validation(const ValidationInput &in input) {
        // All occupied voxels must have goo in front.
        editor::ValidationPlan result;
        result.errors = input.errors | 4;
        for (uint index = 0; index < input.occupied_voxels.length(); ++index)
            if (!input.occupied_voxels[index].normal_occupied) result.errors &= ~uint(4);
        editor::Item first = extent(input.related, 0), second = extent(input.related, 1);
        if (first.identity == 0 || second.identity == 0)
            result.diagnostic = "Piston requires two distinct owned extent slots.";
        return result;
    }

    editor::SurfaceRegistrationPlan surface_registration(const editor::ItemInput &in input) {
        editor::SurfaceRegistrationPlan result; result.supports_mounting = true; result.support_order = 400;
        return result;
    }

    editor::SurfaceProbePlan surface_probe(const editor::SurfaceProbeInput &in input) {
        editor::SurfaceProbePlan result;
        editor::Item lower = extent(input.related, 0);
        // The lower slot is one world-Z unit below the base, regardless of mount direction.
        result.hit = lower.identity != 0 && (input.flags & 1) != 0 &&
                     input.second == lower.pose.cell - editor::Vector(0, 0, 1);
        return result;
    }
}
