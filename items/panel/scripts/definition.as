namespace panel {
    int angle_index(const string &in value) {
        const array<string> angles = {"angle_90", "angle_60", "angle_45", "angle_30"};
        return angles.find(value);
    }

    void add_panel_connection_points(editor::Definition &inout result) {
        array<editor::Vector> positions = {
            editor::Vector(-1, 3, 0), editor::Vector(-1, 4, 0),
            editor::Vector(8, 3, 0), editor::Vector(8, 4, 0),
            editor::Vector(3, -1, 0), editor::Vector(4, -1, 0),
            editor::Vector(3, 8, 0), editor::Vector(4, 8, 0)
        };
        array<editor::Vector> directions = {
            editor::Vector(1, 0, 0), editor::Vector(1, 0, 0),
            editor::Vector(-1, 0, 0), editor::Vector(-1, 0, 0),
            editor::Vector(0, 1, 0), editor::Vector(0, 1, 0),
            editor::Vector(0, -1, 0), editor::Vector(0, -1, 0)
        };
        array<editor::Vector> signs = {
            editor::Vector(-2, 2, 0), editor::Vector(-2, 5, 0),
            editor::Vector(9, 2, 0), editor::Vector(9, 5, 0),
            editor::Vector(2, -2, 0), editor::Vector(5, -2, 0),
            editor::Vector(2, 9, 0), editor::Vector(5, 9, 0)
        };
        for (uint index = 0; index < positions.length(); ++index) {
            editor::ConnectionPoint point;
            point.position = positions[index];
            point.direction = directions[index];
            point.signage_offset = signs[index];
            result.connection_points.insertLast(point);
        }
    }

    void add_panel_mount(editor::Definition &inout result) {
        editor::Voxel voxel;
        voxel.position = editor::Vector();
        voxel.collide_type = 1;
        voxel.collide_against = 7;
        editor::VoxelSurface surface;
        surface.has_position = false;
        surface.has_normal = true;
        surface.normal = editor::Vector(0, 0, 1);
        voxel.surfaces.insertLast(surface);
        result.voxels.insertLast(voxel);

        editor::Voxel embedded;
        // Lower embedded cells one local Z unit from their authored positions.
        embedded.position = editor::Vector(0, 0, -1);
        embedded.embedded = true;
        embedded.anchor = false;
        embedded.collide_type = embedded.collide_against = 0;
        result.voxels.insertLast(embedded);
    }

    void add_flip_panel_occupancy(editor::Definition &inout result) {
        editor::Voxel panel;
        panel.position = editor::Vector();
        panel.collide_type = 0xffffff7d;
        panel.collide_against = 1;
        editor::VoxelSurface normal;
        normal.has_position = false;
        normal.has_normal = true;
        normal.normal = editor::Vector(0, 0, 1);
        panel.surfaces.insertLast(normal);
        for (int x = 0; x < 4; ++x)
            for (int y = 0; y < 4; ++y)
                panel.surfaces.insertLast(editor::VoxelSurface(editor::Vector(x, y, 0)));
        for (int x = 1; x < 3; ++x)
            for (int y = 0; y < 4; ++y)
                panel.surfaces.insertLast(editor::VoxelSurface(editor::Vector(x, y, 1)));
        result.voxels.insertLast(panel);
        editor::Voxel embedded;
        embedded.position = editor::Vector(0, 0, -1);
        embedded.embedded = true;
        embedded.anchor = false;
        embedded.collide_type = embedded.collide_against = 0;
        result.voxels.insertLast(embedded);
    }

    void add_panel_sounds(editor::Variant &inout variant) {
        variant.sounds = {
            editor::Field("SOUND_CREATED", "P2Editor.PlaceOther"),
            editor::Field("SOUND_EDITING_ACTIVATE", "P2Editor.ExpandOther"),
            editor::Field("SOUND_EDITING_DEACTIVATE", "P2Editor.CollapseOther"),
            editor::Field("SOUND_DELETED", "P2Editor.RemoveOther")
        };
    }

    editor::Definition angled_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        bool is_clear = input.item.child == "clear";
        result.target_name = is_clear ? "cp" : "ap";
        result.handle = editor::HANDLE_EIGHT_POSITIONS;
        result.facing = editor::FACING_DOWN;
        result.export_offset = editor::Vector(64, 64, 64);
        result.hidden_properties = {"ConnectionCount", "AngledPanelAnimation"};
        result.input_channels = {"CONNECTION_STANDARD"};
        result.property_effects = {editor::Field("ConnectionCount", "1")};

        editor::Variant variant;
        variant.id = "standard";
        variant.name = is_clear ? "Clear Panel" : "Angled Panel";
        variant.tooltip = is_clear ? "PORTAL2_PuzzleEditor_Palette_clear_panel" :
                                     "PORTAL2_PuzzleEditor_Palette_angled_panel";
        variant.icon = is_clear ? "panel.clear:glass_icon" : "panel.angled:angled_panel_icon";
        if (is_clear) {
            array<string> models = {
                "panel.clear:prev_arm4_gls_90deg_mdl", "panel.clear:prev_arm4_gls_60deg_mdl", "panel.clear:prev_arm4_gls_45deg_mdl", "panel.clear:prev_arm4_gls_30deg_mdl",
                "panel.clear:prev_arm4_gls_90deg_mdl", "panel.clear:prev_arm4_gls_60deg_mdl", "panel.clear:prev_arm4_gls_45deg_mdl", "panel.clear:prev_arm4_gls_30deg_mdl",
                "panel.clear:prev_airlock_ghost_90deg_mdl", "panel.clear:prev_airlock_ghost_60deg_mdl", "panel.clear:prev_airlock_ghost_45deg_mdl",
                "panel.clear:prev_airlock_ghost_30deg_mdl"
            };
            for (uint index = 0; index < models.length(); ++index)
                variant.models.insertLast(editor::Asset(models[index]));
        } else {
            array<string> models = {
                "panel.angled:prev_arm4_white_90deg_mdl", "panel.angled:prev_arm4_white_60deg_mdl", "panel.angled:prev_arm4_white_45deg_mdl", "panel.angled:prev_arm4_white_30deg_mdl",
                "panel.angled:prev_arm4_blk_90deg_mdl", "panel.angled:prev_arm4_blk_60deg_mdl", "panel.angled:prev_arm4_blk_45deg_mdl", "panel.angled:prev_arm4_blk_30deg_mdl",
                "panel.angled:prev_arm4_ghost_90deg_mdl", "panel.angled:prev_arm4_ghost_60deg_mdl", "panel.angled:prev_arm4_ghost_45deg_mdl", "panel.angled:prev_arm4_ghost_30deg_mdl"
            };
            for (uint index = 0; index < models.length(); ++index)
                variant.models.insertLast(editor::Asset(models[index]));
        }
        add_panel_sounds(variant);
        result.variants.insertLast(variant);
        add_panel_mount(result);
        add_panel_connection_points(result);
        return result;
    }

    editor::Definition clear_definition(const editor::ItemInput &in input) {
        return angled_definition(input);
    }

    editor::Definition flip_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "fp";
        result.handle = editor::HANDLE_NONE;
        result.facing = editor::FACING_UP;
        result.export_offset = editor::Vector(64, 64, 64);
        result.hidden_properties = {"ConnectionCount"};
        result.input_channels = {"CONNECTION_STANDARD"};
        result.property_effects = {editor::Field("ConnectionCount", "1")};
        editor::Variant variant;
        variant.id = "standard";
        variant.name = "Flip Panel";
        variant.tooltip = "PORTAL2_PuzzleEditor_Palette_flip_panel";
        variant.icon = "panel.flip:flip_panel_icon";
        variant.models.insertLast(editor::Asset("panel.flip:prev_panel_flip_mdl"));
        add_panel_sounds(variant);
        result.variants.insertLast(variant);
        add_flip_panel_occupancy(result);
        add_panel_connection_points(result);
        return result;
    }

}
