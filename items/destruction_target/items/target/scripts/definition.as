namespace destruction_target {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "TimerDelay") {
            result.control = "timer";
        } else {
            result.control = "none";
        }
        return result;
    }

    enum TargetConstants {
        CUTOUT_GRID = 4
    }

    void append_connection_point(editor::Definition &inout definition,
                                 const editor::Vector &in position,
                                 const editor::Vector &in direction,
                                 const editor::Vector &in signage_offset) {
        editor::ConnectionPoint point;
        point.position = position;
        point.direction = direction;
        point.signage_offset = signage_offset;
        definition.connection_points.insertLast(point);
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "desttarg";
        result.handle = editor::HANDLE_NONE;
        result.facing = editor::FACING_UP;
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);

        editor::Variant variant;
        variant.id = "standard";
        variant.name = variant.tooltip = "Destruction Target";
        variant.icon = "destruction_target.target:icon";
        variant.models.insertLast(editor::Asset("destruction_target.target:editor_mdl"));
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
        result.variants.insertLast(variant);

        editor::Voxel occupied;
        occupied.position = editor::Vector(0, 0, 0);
        occupied.collide_type = editor::COLLIDE_SOLID;
        occupied.collide_against = editor::COLLIDE_SOLID | editor::COLLIDE_PHYSICS | editor::COLLIDE_ANTLINES;
        editor::VoxelSurface surface;
        surface.has_position = false;
        surface.has_normal = true;
        surface.normal = editor::Vector(0, 0, 1);
        occupied.surfaces.insertLast(surface);
        result.voxels.insertLast(occupied);

        editor::Voxel embedded;
        embedded.position = editor::Vector(0, 0, -1);
        embedded.embedded = true;
        embedded.anchor = false;
        embedded.collide_type = embedded.collide_against = 0;
        result.voxels.insertLast(embedded);

        editor::EmbeddedSolid cutout;
        cutout.center = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_SIZE);
        cutout.dimensions = editor::Vector(editor::CELL_SIZE, editor::CELL_SIZE, 4);
        cutout.grid = CUTOUT_GRID;
        result.embedded_solids.insertLast(cutout);

        append_connection_point(result, editor::Vector(-1, 3, 0), editor::Vector(1, 0, 0), editor::Vector(-2, 2, 0));
        append_connection_point(result, editor::Vector(-1, 4, 0), editor::Vector(1, 0, 0), editor::Vector(-2, 5, 0));
        append_connection_point(result, editor::Vector(8, 3, 0), editor::Vector(-1, 0, 0), editor::Vector(9, 2, 0));
        append_connection_point(result, editor::Vector(8, 4, 0), editor::Vector(-1, 0, 0), editor::Vector(9, 5, 0));
        append_connection_point(result, editor::Vector(3, -1, 0), editor::Vector(0, 1, 0), editor::Vector(2, -2, 0));
        append_connection_point(result, editor::Vector(4, -1, 0), editor::Vector(0, 1, 0), editor::Vector(5, -2, 0));
        append_connection_point(result, editor::Vector(3, 8, 0), editor::Vector(0, -1, 0), editor::Vector(2, 9, 0));
        append_connection_point(result, editor::Vector(4, 8, 0), editor::Vector(0, -1, 0), editor::Vector(5, 9, 0));
        result.output_channels.insertLast("CONNECTION_STANDARD");
        return result;
    }

    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ScenePlan result;
        if (!input.item.hidden)
            result.models.insertLast(editor::Model());
        return result;
    }
}
