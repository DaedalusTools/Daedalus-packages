namespace security_camera_monitor {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (!(input.property == "StartReversed"))
            result.control = "none";
        return result;
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "mon";
        result.handle = editor::HANDLE_NONE;
        result.facing = editor::FACING_UP;
        result.invalid_surfaces = 3;
        result.export_offset = editor::Vector(64, 64, 64);
        result.hidden_properties.insertLast("CoopMode");

        for (int offset = 0; offset < 2; ++offset) {
            editor::Voxel occupied;
            occupied.position = editor::Vector(offset, 0, 0);
            occupied.collide_type = 1;
            occupied.collide_against = 7;
            editor::VoxelSurface surface;
            surface.has_position = false;
            surface.has_normal = true;
            surface.normal = editor::Vector(0, 0, 1);
            occupied.surfaces.insertLast(surface);
            result.voxels.insertLast(occupied);
            editor::EmbeddedSolid opening;
            opening.center = editor::Vector(64 + offset * 128, 64, 128);
            opening.dimensions = editor::Vector(128, 128, 4);
            // The editor uses grid value 5 for this opening.
            opening.grid = 5;
            result.embedded_solids.insertLast(opening);
        }
        for (int offset = -1; offset <= 2; ++offset) {
            editor::Voxel embedded;
            // Typed definitions use the catalog's already shifted wall voxels,
            // not the editoritems.txt loader's unshifted EmbeddedVoxels input.
            embedded.position = editor::Vector(offset, 0, -1);
            embedded.embedded = true;
            embedded.anchor = false;
            embedded.collide_type = embedded.collide_against = 0;
            result.voxels.insertLast(embedded);
        }
        editor::Variant monitor;
        monitor.id = "standard";
        monitor.name = monitor.tooltip = "Monitor Screen";
        monitor.icon = "security_camera.monitor:monitor_icon";
        monitor.models.insertLast(editor::Asset("security_camera:monitor_editor_model"));
        monitor.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
        result.variants.insertLast(monitor);
        return result;
    }
}
