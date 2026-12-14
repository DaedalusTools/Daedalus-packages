namespace laser {
    int orientation_index(const string &in value) {
        const array<string> orientations = {"default", "west", "north", "east", "south"};
        return orientations.find(value);
    }

    void add_connection_points(editor::Definition &inout result, bool offset) {
        for (int side = 0; side < 4; ++side)
            for (int slot = 0; slot < 2; ++slot) {
                editor::ConnectionPoint point;
                if (side == 0) {
                    point.direction = editor::Vector(1, 0, 0);
                    point.position = editor::Vector(offset ? -1 : 1, 3 + slot, 0);
                    point.signage_offset = editor::Vector(offset ? -2 : 0, slot == 0 ? 2 : 5, 0);
                } else if (side == 1) {
                    point.direction = editor::Vector(-1, 0, 0);
                    point.position = editor::Vector(offset ? 4 : 6, 3 + slot, 0);
                    point.signage_offset = editor::Vector(offset ? 5 : 7, slot == 0 ? 2 : 5, 0);
                } else if ((side == 2 && !offset) || (side == 3 && offset)) {
                    point.direction = editor::Vector(0, 1, 0);
                    point.position = editor::Vector((offset ? 1 : 3) + slot, offset ? 1 : 1, 0);
                    point.signage_offset = editor::Vector((offset ? 0 : 2) + slot * 3, 0, 0);
                } else {
                    point.direction = editor::Vector(0, -1, 0);
                    point.position = editor::Vector((offset ? 1 : 3) + slot, offset ? 6 : 6, 0);
                    point.signage_offset = editor::Vector((offset ? 0 : 2) + slot * 3, 7, 0);
                }
                result.connection_points.insertLast(point);
            }
    }

    void add_mounted_voxels(editor::Definition &inout result, bool offset) {
        editor::Voxel occupied;
        for (int x = offset ? 0 : 1; x <= (offset ? 1 : 2); ++x)
            for (int y = 1; y <= 2; ++y)
                occupied.surfaces.insertLast(editor::VoxelSurface(editor::Vector(x, y, 0)));
        result.voxels.insertLast(occupied);

        editor::Voxel embedded;
        // read_voxel() in item_behavior_catalog.hpp normalizes emitter/editoritems.txt EmbeddedVoxels Pos 0 by (0,0,-1).
        embedded.position = editor::Vector(0, 0, -1);
        embedded.embedded = true;
        embedded.anchor = false;
        result.voxels.insertLast(embedded);

        if (offset) {
            editor::EmbeddedSolid left;
            left.center = editor::Vector(32, 16, 128);
            left.dimensions = editor::Vector(64, 32, 4);
            left.grid = 4;
            result.embedded_solids.insertLast(left);
            editor::EmbeddedSolid right;
            right.center = editor::Vector(32, 112, 128);
            right.dimensions = editor::Vector(64, 32, 4);
            right.grid = 4;
            result.embedded_solids.insertLast(right);
            editor::EmbeddedSolid back;
            back.center = editor::Vector(96, 64, 128);
            back.dimensions = editor::Vector(64, 128, 4);
            back.grid = 2;
            result.embedded_solids.insertLast(back);
            return;
        }

        editor::EmbeddedSolid lower;
        lower.center = editor::Vector(64, 16, 128);
        lower.dimensions = editor::Vector(128, 32, 4);
        lower.grid = 4;
        result.embedded_solids.insertLast(lower);
        editor::EmbeddedSolid upper;
        upper.center = editor::Vector(64, 112, 128);
        upper.dimensions = editor::Vector(128, 32, 4);
        upper.grid = 4;
        result.embedded_solids.insertLast(upper);
        editor::EmbeddedSolid left;
        left.center = editor::Vector(16, 64, 128);
        left.dimensions = editor::Vector(32, 64, 4);
        left.grid = 4;
        result.embedded_solids.insertLast(left);
        editor::EmbeddedSolid right;
        right.center = editor::Vector(112, 64, 128);
        right.dimensions = editor::Vector(32, 64, 4);
        right.grid = 4;
        result.embedded_solids.insertLast(right);
    }

    void add_emitter_variants(editor::Definition &inout result, bool offset) {
        const array<string> names = {"west", "north", "east", "south"};
        const array<string> labels = {"Default", "West", "North", "East", "South"};
        for (int index = 0; index < 5; ++index) {
            editor::Variant variant;
            if (offset)
                variant.id = index == 0 ? "standard" : names[index - 1];
            else
                variant.id = index == 0 ? "standard" : "alternate_" + index;
            variant.name = variant.tooltip = offset ? labels[index] : "Laser Emitter";
            variant.icon = "laser:laser_emitter_icon";
            variant.in_palette = !offset && index == 0;
            if (!offset || index == 0)
                variant.models.insertLast(editor::Asset(offset ? "laser.emitter_offset:prev_laseremit_mdl" : "laser.emitter_center:prev_laseremitc_mdl"));
            else
                variant.models.insertLast(editor::Asset("laser:offset_" + names[index - 1] + "_model"));
            result.variants.insertLast(variant);
        }
    }

    editor::Definition center_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "le";
        result.handle = editor::HANDLE_FIVE_POSITIONS;
        result.subdivides_mounting_surface = true;
        result.export_offset = editor::Vector(64, 64, 64);
        result.input_channels.insertLast("CONNECTION_STANDARD");
        result.hidden_properties.insertLast("ConnectionCount");
        result.hidden_properties.insertLast("EmitterOrientation");
        add_emitter_variants(result, false);
        add_mounted_voxels(result, false);
        add_connection_points(result, false);
        return result;
    }

    editor::Definition offset_definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.subtype_property = "EmitterOrientation";
        result.target_name = "le";
        result.handle = editor::HANDLE_FIVE_POSITIONS;
        result.subdivides_mounting_surface = true;
        result.export_offset = editor::Vector(64, 64, 64);
        result.input_channels.insertLast("CONNECTION_STANDARD");
        result.hidden_properties.insertLast("ConnectionCount");
        add_emitter_variants(result, true);
        add_mounted_voxels(result, true);
        add_connection_points(result, true);
        return result;
    }
}
