namespace cube_cleaner {
    editor::Definition definition(const editor::ItemInput &in input) {
        const uint FLOOR_AND_CEILING_SURFACES = 6;
        const int EMBED_GRID = 4;
        editor::Definition result;
        result.target_name = "cleaner";
        result.facing = editor::FACING_UP;
        result.invalid_surfaces = FLOOR_AND_CEILING_SURFACES;
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);

        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Cube Cleaner";
        variant.icon = "cube_cleaner.cleaner:icon";
        variant.models.insertLast(editor::Asset("cube_cleaner:cleaner_mdl"));
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
        result.variants.insertLast(variant);

        editor::Voxel occupied;
        occupied.position = editor::Vector(0, 0, 0);
        occupied.surfaces.insertLast(editor::VoxelSurface(editor::Vector(1, 1, 0)));
        occupied.surfaces.insertLast(editor::VoxelSurface(editor::Vector(1, 2, 0)));
        occupied.surfaces.insertLast(editor::VoxelSurface(editor::Vector(2, 1, 0)));
        occupied.surfaces.insertLast(editor::VoxelSurface(editor::Vector(2, 2, 0)));
        result.voxels.insertLast(occupied);

        editor::Voxel embedded;
        embedded.position = editor::Vector(0, 0, -1);
        embedded.embedded = true;
        embedded.anchor = false;
        embedded.collide_type = embedded.collide_against = 0;
        result.voxels.insertLast(embedded);

        editor::EmbeddedSolid north;
        north.center = editor::Vector(64, 16, 128);
        north.dimensions = editor::Vector(128, 32, 4);
        north.grid = EMBED_GRID;
        result.embedded_solids.insertLast(north);

        editor::EmbeddedSolid south;
        south.center = editor::Vector(64, 112, 128);
        south.dimensions = editor::Vector(128, 32, 4);
        south.grid = EMBED_GRID;
        result.embedded_solids.insertLast(south);

        editor::EmbeddedSolid west;
        west.center = editor::Vector(16, 64, 128);
        west.dimensions = editor::Vector(32, 64, 4);
        west.grid = EMBED_GRID;
        result.embedded_solids.insertLast(west);

        editor::EmbeddedSolid east;
        east.center = editor::Vector(112, 64, 128);
        east.dimensions = editor::Vector(32, 64, 4);
        east.grid = EMBED_GRID;
        result.embedded_solids.insertLast(east);
        return result;
    }

    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        if (input.item.hidden) return result;
        editor::Model model;
        model.absolute_angles = true;
        result.models.insertLast(model);
        return result;
    }
}
