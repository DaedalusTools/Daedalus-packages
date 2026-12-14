namespace security_camera {
    editor::PropertyMenuPlan property_menu(const editor::PropertyMenuInput &in input) {
        editor::PropertyMenuPlan result;
        if (!(input.property == "StartEnabled"))
            result.control = "none";
        return result;
    }

    enum DefinitionConstants {
        FLOOR_AND_CEILING_SURFACES = 3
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

    void append_camera_points(editor::Definition &inout definition) {
        append_connection_point(definition, editor::Vector(1, 3, 0), editor::Vector(1, 0, 0),
                                editor::Vector(0, 2, 0));
        append_connection_point(definition, editor::Vector(1, 4, 0), editor::Vector(1, 0, 0),
                                editor::Vector(0, 5, 0));
        append_connection_point(definition, editor::Vector(6, 3, 0), editor::Vector(-1, 0, 0),
                                editor::Vector(7, 2, 0));
        append_connection_point(definition, editor::Vector(6, 4, 0), editor::Vector(-1, 0, 0),
                                editor::Vector(7, 5, 0));
        append_connection_point(definition, editor::Vector(3, 1, 0), editor::Vector(0, 1, 0),
                                editor::Vector(2, 0, 0));
        append_connection_point(definition, editor::Vector(4, 1, 0), editor::Vector(0, 1, 0),
                                editor::Vector(5, 0, 0));
        append_connection_point(definition, editor::Vector(3, 6, 0), editor::Vector(0, -1, 0),
                                editor::Vector(2, 7, 0));
        append_connection_point(definition, editor::Vector(4, 6, 0), editor::Vector(0, -1, 0),
                                editor::Vector(5, 7, 0));
    }

    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "mon_cam";
        result.handle = editor::HANDLE_NONE;
        result.invalid_surfaces = FLOOR_AND_CEILING_SURFACES;
        result.export_offset = editor::Vector(editor::CELL_CENTER, editor::CELL_CENTER, editor::CELL_CENTER);
        result.input_channels.insertLast("CONNECTION_STANDARD");
        result.hidden_properties.insertLast("ConnectionCount");

        editor::Variant camera;
        camera.id = "standard";
        camera.name = camera.tooltip = "Screen Camera";
        camera.icon = "security_camera.camera:camera_icon";
        camera.models.insertLast(editor::Asset("security_camera:camera_editor_model"));
        camera.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
        result.variants.insertLast(camera);

        editor::Voxel occupied;
        occupied.position = editor::Vector(0, 0, 0);
        occupied.surfaces = {
            editor::VoxelSurface(editor::Vector(1, 1, 0)),
            editor::VoxelSurface(editor::Vector(1, 2, 0)),
            editor::VoxelSurface(editor::Vector(2, 1, 0)),
            editor::VoxelSurface(editor::Vector(2, 2, 0))
        };
        result.voxels.insertLast(occupied);
        append_camera_points(result);
        return result;
    }

}
