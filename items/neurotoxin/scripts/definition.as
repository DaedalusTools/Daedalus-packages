namespace neurotoxin {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (input.property == "TimerDelay") {
            result.control = "timer";
        } else if (!(input.property == "StartEnabled")) {
            result.control = "none";
        }
        return result;
    }

    enum DefinitionConstants {
        TIMER_INVALID_FLOOR_AND_CEILING = 3,
        EMBEDDED_LOCAL_Z = -1
    }

    editor::Variant variant(const string &in child) {
        editor::Variant result;
        result.id = "standard";
        result.name = result.tooltip = child == "timer" ? "Neurotoxin Timer" : "Neurotoxin Vent";
        result.in_palette = true;
        result.icon = child == "timer" ? "neurotoxin.timer:timer_icon" : "neurotoxin.vent:vent_icon";
        result.models.insertLast(editor::Asset(
            child == "timer" ? "neurotoxin:timer_model" : "neurotoxin:vent_model"));
        result.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceButton"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandButton"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseButton"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveButton")
        };
        return result;
    }

    int surface_row_count(const string &in child) {
        return child == "timer" ? 2 : 1;
    }

    void add_surface_voxel(editor::Definition &inout definition, int y) {
        editor::Voxel voxel;
        voxel.position = editor::Vector(0, y, 0);
        editor::VoxelSurface surface;
        surface.has_position = false;
        surface.has_normal = true;
        surface.normal = editor::Vector(0, 0, 1);
        voxel.surfaces.insertLast(surface);
        definition.voxels.insertLast(voxel);
    }

    void add_embedded_voxel(editor::Definition &inout definition, int y) {
        editor::Voxel voxel;
        // Lower embedded cells one local Z unit from their authored positions.
        voxel.position = editor::Vector(0, y, EMBEDDED_LOCAL_Z);
        voxel.embedded = true;
        voxel.anchor = false;
        voxel.collide_type = editor::COLLIDE_NOTHING;
        voxel.collide_against = editor::COLLIDE_NOTHING;
        definition.voxels.insertLast(voxel);
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        const bool timer = input.item.child == "timer";
        editor::Definition result;
        result.target_name = timer ? "neuro" : "neurov";
        result.handle = editor::HANDLE_NONE;
        result.facing = editor::FACING_DOWN;
        result.invalid_surfaces = timer ? TIMER_INVALID_FLOOR_AND_CEILING : 0;
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);
        if (timer) {
            result.input_channels = {"CONNECTION_STANDARD"};
            result.hidden_properties = {"ConnectionCount"};
            for (int row = 0; row < surface_row_count(input.item.child); ++row)
                add_surface_voxel(result, row);
            for (int y = -1; y <= 2; ++y)
                add_embedded_voxel(result, y);

            editor::EmbeddedSolid first, second;
            first.center = editor::Vector(64, 64, 128);
            second.center = editor::Vector(64, 192, 128);
            first.dimensions = second.dimensions = editor::Vector(128, 128, 4);
            first.grid = second.grid = 2;
            result.embedded_solids = {first, second};

            array<editor::Vector> positions = {
                editor::Vector(-1, 3, 0), editor::Vector(-1, 4, 0), editor::Vector(8, 3, 0),
                editor::Vector(8, 4, 0), editor::Vector(3, -1, 0), editor::Vector(4, -1, 0),
                editor::Vector(3, 12, 0), editor::Vector(4, 12, 0)
            };
            array<editor::Vector> directions = {
                editor::Vector(1, 0, 0), editor::Vector(1, 0, 0), editor::Vector(-1, 0, 0),
                editor::Vector(-1, 0, 0), editor::Vector(0, 1, 0), editor::Vector(0, 1, 0),
                editor::Vector(0, -1, 0), editor::Vector(0, -1, 0)
            };
            array<editor::Vector> signage = {
                editor::Vector(-2, 2, 0), editor::Vector(-2, 5, 0), editor::Vector(9, 2, 0),
                editor::Vector(9, 5, 0), editor::Vector(2, -2, 0), editor::Vector(5, -2, 0),
                editor::Vector(2, 13, 0), editor::Vector(5, 13, 0)
            };
            for (uint index = 0; index < positions.length(); ++index) {
                editor::ConnectionPoint point;
                point.position = positions[index];
                point.direction = directions[index];
                point.signage_offset = signage[index];
                result.connection_points.insertLast(point);
            }
        } else {
            for (int row = 0; row < surface_row_count(input.item.child); ++row)
                add_surface_voxel(result, row);
            add_embedded_voxel(result, 0);
            editor::EmbeddedSolid inset;
            inset.center = editor::Vector(64, 64, 128);
            inset.dimensions = editor::Vector(128, 128, 4);
            inset.grid = 4;
            result.embedded_solids.insertLast(inset);
        }
        result.variants.insertLast(variant(input.item.child));
        return result;
    }
}
