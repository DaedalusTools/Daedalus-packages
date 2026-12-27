namespace barrier {
    class PaneInput {
        editor::Item item;
        array<editor::Item> related;
        editor::Vector chamber_origin, chamber_size;
        array<editor::TerrainCellFact> terrain_facts;
    }

    editor::TerrainCellQueries occupancy_terrain_queries(const PaneInput &in input) {
        editor::TerrainCellQueries result;
        if (input.chamber_size == editor::Vector()) return result;
        Bounds shape = bounds(input.item, input.related, input.chamber_origin, input.chamber_size);
        result.room_clips.insertLast(shape.requested);
        if (!shape.usable) return result;
        for (int x = int(shape.minimum.x); x <= shape.maximum.x; ++x)
            for (int y = int(shape.minimum.y); y <= shape.maximum.y; ++y)
                for (int z = int(shape.minimum.z); z <= shape.maximum.z; ++z) {
                    result.cells.insertLast(pane_terrain_query(editor::Vector(x, y, z), input.item.pose.forward));
                }
        return result;
    }

    editor::OccupiedVoxel pane_voxel(const editor::Vector &in cell, const editor::Vector &in normal,
                                     bool grating, uint quarter_mask) {
        editor::OccupiedVoxel pane;
        pane.position = cell;
        pane.collide_type = grating ? 0x21 : 0x41;
        pane.collide_against = grating ? 64 : 32;
        editor::Vector first = normal.x != 0 ? editor::Vector(0, 1, 0) : editor::Vector(1, 0, 0);
        editor::Vector second = normal.z != 0 ? editor::Vector(0, 1, 0) : editor::Vector(0, 0, 1);
        editor::Vector shift = normal.x + normal.y + normal.z < 0 ? normal * -3 : editor::Vector();
        for (int x = 0; x < 4; ++x)
            for (int y = 0; y < 4; ++y) {
                if ((quarter_mask & (1 << (x * 4 + y))) == 0) continue;
                editor::VoxelSurface surface;
                surface.position = shift + first * x + second * y;
                surface.normal = normal;
                surface.has_normal = true;
                pane.surfaces.insertLast(surface);
            }
        return pane;
    }

    // Each clear pane receives one surface record, followed by the owner's zero-mask anchor.
    editor::OccupancyPlan occupancy(const PaneInput &in input) {
        editor::OccupancyPlan result;
        result.visible = !input.item.hidden;
        result.replace_voxels = true;
        Bounds shape = bounds(input.item, input.related, input.chamber_origin, input.chamber_size);
        bool grating = input.item.property("BarrierType", "glass") == "grating";
        if (!shape.usable)
            result.voxels.insertLast(pane_voxel(input.item.pose.cell, input.item.pose.forward, grating, 65535));
        else {
            uint fact = 0;
            for (int x = int(shape.minimum.x); x <= shape.maximum.x; ++x)
                for (int y = int(shape.minimum.y); y <= shape.maximum.y; ++y)
                    for (int z = int(shape.minimum.z); z <= shape.maximum.z; ++z) {
                        editor::Vector cell(x, y, z);
                        uint mask = pane_quarter_mask(shape, cell, input.item.pose.forward) &
                                    ~input.terrain_facts[fact++].solid_quarters;
                        if (mask != 0)
                            result.voxels.insertLast(pane_voxel(
                                cell, input.item.pose.forward, grating, mask));
                    }
        }
        // Empty samples are interpreted as a full voxel by terrain support queries.
        editor::OccupiedVoxel anchor = pane_voxel(
            input.item.pose.cell, input.item.pose.forward, grating,
            pane_quarter_mask(shape, input.item.pose.cell, input.item.pose.forward));
        anchor.collide_type = anchor.collide_against = 0;
        anchor.anchor = true;
        result.voxels.insertLast(anchor);
        return result;
    }
}
