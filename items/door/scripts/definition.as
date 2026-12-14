namespace door {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (!(input.property == "StartOpen" || input.property == "StartLocked"))
            result.control = "none";
        return result;
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = true;
        return result;
    }

    bool is_entry(const editor::Item &in item) {
        return item.child == "entry" || item.child == "coop_entry";
    }

    bool is_exit(const editor::Item &in item) {
        return item.child == "exit" || item.child == "coop_exit";
    }

    bool is_cooperative(const editor::Item &in item) {
        return item.child == "coop_entry" || item.child == "coop_exit";
    }

    void add_embedded_volume(editor::Definition &inout definition, int last_x) {
        for (int x = -1; x <= last_x; ++x)
            for (int y = -1; y <= 1; ++y)
                for (int z = -3; z <= 0; ++z) {
                    editor::Voxel voxel;
                    voxel.position = editor::Vector(x, y, z - 1);
                    voxel.embedded = true;
                    voxel.anchor = false;
                    voxel.collide_type = voxel.collide_against = 0;
                    definition.voxels.insertLast(voxel);
                }
    }

    void add_floor_surface(editor::Voxel &inout voxel) {
        editor::VoxelSurface surface;
        surface.has_position = false;
        surface.has_normal = true;
        surface.normal = editor::Vector(0, 0, 1);
        voxel.surfaces.insertLast(surface);
    }

    void add_exit_connection_points(editor::Definition &inout definition) {
        array<editor::Vector> positions = {
            editor::Vector(8, 6, 0), editor::Vector(8, 4, 0), editor::Vector(8, 2, 0), editor::Vector(8, 0, 0),
            editor::Vector(6, -1, 0), editor::Vector(4, -1, 0), editor::Vector(2, -1, 0), editor::Vector(0, -1, 0),
            editor::Vector(6, 8, 0), editor::Vector(4, 8, 0), editor::Vector(2, 8, 0), editor::Vector(0, 8, 0),
            editor::Vector(-1, 6, 0), editor::Vector(-1, 4, 0), editor::Vector(-1, 2, 0), editor::Vector(-1, 0, 0)};
        array<editor::Vector> directions = {
            editor::Vector(-1, 0, 0), editor::Vector(-1, 0, 0), editor::Vector(-1, 0, 0), editor::Vector(-1, 0, 0),
            editor::Vector(0, 1, 0), editor::Vector(0, 1, 0), editor::Vector(0, 1, 0), editor::Vector(0, 1, 0),
            editor::Vector(0, -1, 0), editor::Vector(0, -1, 0), editor::Vector(0, -1, 0), editor::Vector(0, -1, 0),
            editor::Vector(1, 0, 0), editor::Vector(1, 0, 0), editor::Vector(1, 0, 0), editor::Vector(1, 0, 0)};
        array<editor::Vector> signage_offsets = {
            editor::Vector(9, 7, 0), editor::Vector(9, 5, 0), editor::Vector(9, 3, 0), editor::Vector(9, 1, 0),
            editor::Vector(7, -2, 0), editor::Vector(5, -2, 0), editor::Vector(3, -2, 0), editor::Vector(1, -2, 0),
            editor::Vector(7, 9, 0), editor::Vector(5, 9, 0), editor::Vector(3, 9, 0), editor::Vector(1, 9, 0),
            editor::Vector(-2, 7, 0), editor::Vector(-2, 5, 0), editor::Vector(-2, 3, 0), editor::Vector(-2, 1, 0)};
        for (uint index = 0; index < positions.length(); ++index) {
            editor::ConnectionPoint point;
            point.position = positions[index];
            point.direction = directions[index];
            point.signage_offset = signage_offsets[index];
            point.group = int(index / 4);
            point.priority = index < 4 ? 1 : index < 12 ? int((index - 4) % 4) : 2;
            definition.connection_points.insertLast(point);
        }
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        bool cooperative = is_cooperative(input.item);
        bool entry = is_entry(input.item);
        result.target_name = entry ? "doorentry" : "doorexit";
        result.deletable = false;
        result.copyable = false;
        result.invalid_surfaces = 3;
        result.initial_facing = editor::FACING_UP;
        result.export_offset = editor::Vector(64, 64, 0);
        // exporting/corridors.py::_resolve_corridor_content enables selected vertical mounts.
        for (int attachment = 1; attachment <= 2; ++attachment) {
            editor::CorridorMount mount;
            mount.mode = cooperative ? 1 : 0;
            mount.direction = entry ? 0 : 1;
            mount.attachment = attachment;
            result.corridor_mounts.insertLast(mount);
        }

        editor::Variant variant;
        variant.id = input.item.child;
        variant.in_palette = true;
        variant.is_palette_hidden = true;
        if (input.item.child == "entry") {
            variant.name = "Entry Door";
            variant.tooltip = "ENTRY DOOR";
            variant.icon = "door.entry:entry_icon";
            variant.models.insertLast(editor::Asset("door.entry:prev_doorentry_mdl"));
        } else if (input.item.child == "coop_entry") {
            variant.name = "Cooperative Spawn Room";
            variant.tooltip = "SPAWN ROOM";
            variant.icon = "door.coop_entry:coop_entry_icon";
            variant.models.insertLast(editor::Asset("door:coop_entry_mdl"));
        } else if (input.item.child == "exit") {
            variant.name = "Exit Door";
            variant.tooltip = "EXIT DOOR";
            variant.icon = "door.exit:exit_icon";
            variant.models.insertLast(editor::Asset("door:prev_door_mdl"));
            variant.models.insertLast(editor::Asset("door:prev_door_open_mdl"));
        } else {
            variant.name = "Co-op Exit Door";
            variant.tooltip = "COOP EXIT DOOR";
            variant.icon = "door.coop_exit:coop_exit_icon";
            variant.models.insertLast(editor::Asset("door:prev_door_mdl"));
            variant.models.insertLast(editor::Asset("door:prev_door_open_mdl"));
        }
        result.variants.insertLast(variant);

        for (int x = 0; x < (cooperative ? 2 : 1); ++x) {
            editor::Voxel voxel;
            voxel.position = editor::Vector(x, 0, 0);
            if (input.item.child == "coop_exit" && x == 1) {
                editor::VoxelSurface first(editor::Vector(0, 1, 0));
                first.has_normal = true;
                first.normal = editor::Vector(0, 0, 1);
                voxel.surfaces.insertLast(first);
                editor::VoxelSurface second(editor::Vector(0, 2, 0));
                second.has_normal = true;
                second.normal = editor::Vector(0, 0, 1);
                voxel.surfaces.insertLast(second);
            } else add_floor_surface(voxel);
            result.voxels.insertLast(voxel);

            editor::EmbeddedSolid embedded;
            embedded.center = editor::Vector(64 + x * 128, 64, 128);
            embedded.dimensions = editor::Vector(128, 128, 4);
            embedded.grid = input.item.child == "coop_exit" ? 5 : 3;
            result.embedded_solids.insertLast(embedded);
        }
        add_embedded_volume(result, input.item.child == "coop_entry" ? 3 : 1);

        if (is_exit(input.item)) {
            result.input_channels.insertLast("CONNECTION_STANDARD");
            result.hidden_properties.insertLast("ConnectionCount");
            result.property_effects.insertLast(editor::Field("ConnectionCount", "1"));
            add_exit_connection_points(result);
        }
        return result;
    }

    editor::ScenePlan scene(const editor::ItemInput &in input) {
        editor::ScenePlan result;
        if (!input.item.enabled()) return result;
        editor::Model model;
        if (is_exit(input.item))
            model.index = input.item.property("StartOpen", "0") == "1" ||
                          input.item.property("StartLocked", "1") == "0" ? 1 : 0;
        result.models.insertLast(model);
        return result;
    }
}
