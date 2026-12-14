namespace stairs {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (!(input.property == "StartDeployed"))
            result.control = "none";
        return result;
    }

    enum Geometry {
        QUARTERS = 4,
        EMBED_DEPTH = 4,
        GRID_4X4 = 3
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "st";
        result.handle = editor::HANDLE_FOUR_DIRECTIONS;
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);
        result.input_channels = {"CONNECTION_STANDARD"};
        result.hidden_properties = {"ConnectionCount", "StartReversed", "AutoRespawn"};
        result.property_effects = {editor::Field("ConnectionCount", "1")};

        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Stairs";
        variant.icon = "stairs.stairs:icon";
        variant.models = {editor::Asset("stairs.stairs:prev_stairs_mdl"), editor::Asset("stairs.stairs:prev_arm4_ghost_stairs_up_mdl")};
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
        result.variants.insertLast(variant);

        editor::Voxel first;
        first.collide_type = editor::COLLIDE_SOLID;
        first.collide_against = editor::COLLIDE_SOLID | editor::COLLIDE_PHYSICS;
        for (int x = 0; x < QUARTERS; ++x)
            for (int y = 0; y < QUARTERS; ++y)
                first.surfaces.insertLast(editor::VoxelSurface(editor::Vector(x, y, 0)));
        for (int x = QUARTERS / 2; x < QUARTERS; ++x)
            for (int y = 0; y < QUARTERS; ++y)
                first.surfaces.insertLast(editor::VoxelSurface(editor::Vector(x, y, 1)));
        result.voxels.insertLast(first);
        editor::Voxel second;
        second.position = editor::Vector(1, 0, 0);
        second.collide_type = editor::COLLIDE_SOLID;
        second.collide_against = editor::COLLIDE_SOLID | editor::COLLIDE_PHYSICS;
        result.voxels.insertLast(second);
        for (int cell = 0; cell < 2; ++cell) {
            editor::Voxel face;
            face.position = editor::Vector(cell, 0, 0);
            face.collide_type = 0;
            face.collide_against = editor::COLLIDE_ANTLINES;
            editor::VoxelSurface surface;
            surface.has_position = false;
            surface.has_normal = true;
            surface.normal = editor::Vector(0, 0, 1);
            face.surfaces.insertLast(surface);
            result.voxels.insertLast(face);
        }
        for (int cell = 0; cell < 2; ++cell) {
            editor::Voxel embedded;
            embedded.position = editor::Vector(cell, 0, -1);
            embedded.embedded = true;
            embedded.anchor = false;
            embedded.collide_type = embedded.collide_against = 0;
            result.voxels.insertLast(embedded);

            editor::EmbeddedSolid tile;
            tile.center = editor::Vector(editor::CELL_CENTER + cell * editor::CELL_SIZE, editor::CELL_CENTER, editor::CELL_SIZE);
            tile.dimensions = editor::Vector(editor::CELL_SIZE, editor::CELL_SIZE, EMBED_DEPTH);
            tile.grid = GRID_4X4;
            result.embedded_solids.insertLast(tile);
        }
        for (int side = 0; side < 2; ++side)
            for (int slot = 0; slot < 4; ++slot) {
                editor::ConnectionPoint point;
                point.direction = editor::Vector(side == 0 ? 1 : -1, 0, 0);
                point.position = editor::Vector(side == 0 ? -1 : 14, slot * 2, 0);
                point.signage_offset = editor::Vector(side == 0 ? -2 : 15, slot * 2 + 1, 0);
                result.connection_points.insertLast(point);
            }
        for (int side = 0; side < 2; ++side)
            for (int slot = 0; slot < 8; ++slot) {
                editor::ConnectionPoint point;
                point.direction = editor::Vector(0, side == 0 ? 1 : -1, 0);
                point.position = editor::Vector(slot * 2, side == 0 ? -1 : 8, 0);
                point.signage_offset = editor::Vector(slot * 2 + 1, side == 0 ? -2 : 9, 0);
                point.priority = slot < 3 ? slot + 1 : 4;
                point.group = side == 0 ? 2 : 3;
                result.connection_points.insertLast(point);
            }
        return result;
    }

    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        return result;
    }

    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        editor::GridPlan result;
        result.fine_grid = result.occupancy_fit = true;
        return result;
    }

    editor::EditPlan connection_changed(const editor::ConnectionInput &in input) {
        editor::EditPlan result;
        if (input.target != input.item.identity || input.relationship != "CONNECTION_STANDARD" || input.restoring)
            return result;
        if (input.added && input.standard_inputs == 1)
            result.property(input.item.identity, "StartDeployed", "0");
        else if (!input.added && input.standard_inputs == 0)
            result.property(input.item.identity, "StartDeployed", "1");
        return result;
    }

    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        if (!input.item.hidden) {
            editor::Model model;
            model.index = input.item.property("StartDeployed", "1") == "1" ? 0 : 1;
            result.models.insertLast(model);
        }
        return result;
    }
}
