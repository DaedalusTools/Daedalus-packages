namespace barrier {
    editor::TerrainCellQueries export_terrain_queries(const editor::ExportInput &in input) {
        editor::TerrainCellQueries result;
        Bounds shape = bounds(input.item, input.related, input.chamber_origin, input.chamber_size);
        for (int x = int(shape.minimum.x) - 1; x <= shape.maximum.x + 1; ++x)
            for (int y = int(shape.minimum.y) - 1; y <= shape.maximum.y + 1; ++y)
                for (int z = int(shape.minimum.z) - 1; z <= shape.maximum.z + 1; ++z) {
                    result.cells.insertLast(pane_terrain_query(editor::Vector(x, y, z), input.item.pose.forward));
                }
        return result;
    }

    editor::SpatialQueries export_spatial_queries(const editor::ExportInput &in input) {
        editor::SpatialQueries result;
        result.logic_origin = true;
        result.item_types = {"barrier.pane"};
        result.item_relationships = true;
        Bounds shape = bounds(input.item, input.related, input.chamber_origin, input.chamber_size);
        result.has_item_bounds = true;
        result.item_minimum = shape.minimum - editor::Vector(1, 1, 1);
        result.item_maximum = shape.maximum + editor::Vector(1, 1, 1);
        return result;
    }

    editor::AuthoredMarkerQueries export_marker_queries(const editor::ExportInput &in input) {
        editor::AuthoredMarkerQueries result;
        result.kinds = {"bee2_template_barrier_voxel_clear", "bee2_template_barriersetter"};
        Bounds shape = bounds(input.item, input.related, input.chamber_origin, input.chamber_size);
        editor::Vector phase(input.item.pose.phase_x, input.item.pose.phase_y, input.item.pose.phase_z);
        result.has_bounds = true;
        result.minimum = shape.exact_minimum * 128 + phase * 32 - editor::Vector(160, 160, 160);
        result.maximum = shape.exact_maximum * 128 + phase * 32 + editor::Vector(160, 160, 160);
        return result;
    }

    array<Bounds> earlier_overlapping_bounds(const editor::ExportInput &in input, const Bounds &in shape,
                                            bool &out self_eligible) {
        array<Bounds> result;
        self_eligible = false;
        for (uint index = 0; index < input.spatial_items.length(); ++index) {
            editor::SpatialItem peer = input.spatial_items[index];
            editor::Pose pose = peer.item.pose;
            if (pose.phase_x != input.item.pose.phase_x || pose.phase_y != input.item.pose.phase_y ||
                pose.phase_z != input.item.pose.phase_z || pose.forward != input.item.pose.forward ||
                (parseInt(peer.item.saved("errors", "0")) & 15) != 0) continue;
            if (peer.item.identity == input.item.identity) {
                self_eligible = shape.usable && peer.item.identity <= 0x7fffffff;
                continue;
            }
            if (peer.item.identity > input.item.identity) continue;
            Bounds other = bounds(peer.item, peer.related, input.chamber_origin, input.chamber_size);
            if (other.usable && other.minimum.x <= shape.maximum.x && other.maximum.x >= shape.minimum.x &&
                other.minimum.y <= shape.maximum.y && other.maximum.y >= shape.minimum.y &&
                other.minimum.z <= shape.maximum.z && other.maximum.z >= shape.minimum.z)
                result.insertLast(other);
        }
        return result;
    }

    bool owns_cell(const array<Bounds> &in earlier, const editor::Vector &in cell) {
        for (uint index = 0; index < earlier.length(); ++index)
            if (contains(earlier[index], cell)) return false;
        return true;
    }

    int floor_div(int value, int divisor) {
        int quotient = value / divisor;
        return value % divisor < 0 ? quotient - 1 : quotient;
    }

    int cell_index(const Bounds &in shape, int x, int y, int z) {
        return ((x - int(shape.minimum.x)) * (int(shape.maximum.y - shape.minimum.y) + 1) +
                y - int(shape.minimum.y)) * (int(shape.maximum.z - shape.minimum.z) + 1) +
               z - int(shape.minimum.z);
    }

    class MarkerQuarter {
        editor::Vector cell;
        uint bit = 0;
    }

    MarkerQuarter project_marker_quarter(const editor::ExportInput &in input,
                                         const editor::AuthoredSpatialMarker &in marker,
                                         const editor::Vector &in cell, const editor::Vector &in normal) {
        MarkerQuarter result;
        if (marker.kind == "bee2_template_barriersetter" && marker.normal != normal) return result;
        int axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        int first = axis == 0 ? 1 : 0;
        int second = axis == 2 ? 1 : 2;
        array<int> item_phase = {input.item.pose.phase_x, input.item.pose.phase_y, input.item.pose.phase_z};
        array<int> marker_phase = {marker.phase_x, marker.phase_y, marker.phase_z};
        double plane = (coordinate(cell, axis) + 0.5 - coordinate(normal, axis) * 0.5) * 128 +
                       item_phase[axis] * 32;
        double marker_plane = coordinate(marker.position, axis) + marker_phase[axis] * 32;
        if (marker.kind == "bee2_template_barrier_voxel_clear")
            marker_plane -= 16 * coordinate(normal, axis);
        if (marker_plane != plane) return result;
        array<int> position = {int(cell.x), int(cell.y), int(cell.z)};
        array<int> quarter(2), tangents = {first, second};
        for (int tangent = 0; tangent < 2; ++tangent) {
            int component = tangents[tangent];
            int world_quarter = floor_div(int(coordinate(marker.position, component)), 32) * 32 +
                                (marker_phase[component] - item_phase[component]) * 32;
            position[component] = floor_div(world_quarter, 128);
            quarter[tangent] = (world_quarter - position[component] * 128) / 32;
        }
        result.cell = editor::Vector(position[0], position[1], position[2]);
        result.bit = 1 << (quarter[0] * 4 + quarter[1]);
        return result;
    }

    array<uint> removed_quarters(const editor::ExportInput &in input, const Bounds &in shape) {
        uint count = uint((shape.maximum.x - shape.minimum.x + 1) *
                          (shape.maximum.y - shape.minimum.y + 1) *
                          (shape.maximum.z - shape.minimum.z + 1));
        array<uint> result(count, 0);
        for (uint index = 0; index < input.authored_markers.length(); ++index) {
            MarkerQuarter quarter = project_marker_quarter(input, input.authored_markers[index], input.item.pose.cell,
                                                           input.item.pose.forward);
            if (quarter.bit != 0 && contains(shape, quarter.cell))
                result[cell_index(shape, int(quarter.cell.x), int(quarter.cell.y), int(quarter.cell.z))] |= quarter.bit;
        }
        return result;
    }

    class Pane {
        editor::Vector cell;
        uint removed = 0;
    }

    array<Pane> export_panes(const editor::ExportInput &in input) {
        array<Pane> result;
        if (!input.authored_markers_ready) return result;
        Bounds shape = bounds(input.item, input.related, input.chamber_origin, input.chamber_size);
        bool self_eligible;
        array<Bounds> earlier = earlier_overlapping_bounds(input, shape, self_eligible);
        if (!self_eligible) return result;
        array<uint> removed = removed_quarters(input, shape);
        for (int x = int(shape.minimum.x); x <= shape.maximum.x; ++x)
            for (int y = int(shape.minimum.y); y <= shape.maximum.y; ++y)
                for (int z = int(shape.minimum.z); z <= shape.maximum.z; ++z) {
                    editor::Vector cell(x, y, z);
                    uint mask = (~pane_quarter_mask(shape, cell, input.item.pose.forward)) & 65535;
                    mask |= removed[cell_index(shape, x, y, z)];
                    mask |= grid_frame_terrain_mask(input, shape, cell);
                    if (!owns_cell(earlier, cell) || mask == 65535) continue;
                    Pane pane;
                    pane.cell = cell;
                    pane.removed = mask;
                    result.insertLast(pane);
                }
        return result;
    }

    class Piece {
        editor::Vector minimum, maximum;
    }

    array<Piece> pieces(const Pane &in pane, const editor::Vector &in normal) {
        array<Piece> result;
        int axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        int first = axis == 0 ? 1 : 0;
        int second = axis == 2 ? 1 : 2;
        editor::Vector center = (pane.cell + editor::Vector(0.5, 0.5, 0.5)) * 128 - normal * 63.25;
        array<double> minimum = {center.x - (axis == 0 ? 0.25 : 64),
                                 center.y - (axis == 1 ? 0.25 : 64),
                                 center.z - (axis == 2 ? 0.25 : 64)};
        array<double> maximum = {center.x + (axis == 0 ? 0.25 : 64),
                                 center.y + (axis == 1 ? 0.25 : 64),
                                 center.z + (axis == 2 ? 0.25 : 64)};
        if (pane.removed == 0) {
            Piece piece;
            piece.minimum = editor::Vector(minimum[0], minimum[1], minimum[2]);
            piece.maximum = editor::Vector(maximum[0], maximum[1], maximum[2]);
            result.insertLast(piece);
            return result;
        }
        uint remaining = (~pane.removed) & 65535;
        for (int a = 0; a < 4; ++a)
            for (int b = 0; b < 4; ++b) {
                if ((remaining & (1 << (a * 4 + b))) == 0) continue;
                int end_b = b + 1;
                while (end_b < 4 && (remaining & (1 << (a * 4 + end_b))) != 0) ++end_b;
                int end_a = a + 1;
                while (end_a < 4) {
                    bool complete = true;
                    for (int column = b; column < end_b; ++column)
                        if ((remaining & (1 << (end_a * 4 + column))) == 0) complete = false;
                    if (!complete) break;
                    ++end_a;
                }
                for (int row = a; row < end_a; ++row)
                    for (int column = b; column < end_b; ++column)
                        remaining &= ~(1 << (row * 4 + column));
                array<double> low = minimum, high = maximum;
                low[first] += a * 32; high[first] = minimum[first] + end_a * 32;
                low[second] += b * 32; high[second] = minimum[second] + end_b * 32;
                Piece piece;
                piece.minimum = editor::Vector(low[0], low[1], low[2]);
                piece.maximum = editor::Vector(high[0], high[1], high[2]);
                result.insertLast(piece);
            }
        return result;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        if (!input.authored_markers_ready) return result;
        result.known_collision_contents = 12;
        editor::CollisionSource source;
        source.forward = editor::Vector(1, 0, 0);
        source.normal = editor::Vector(0, 0, 1);
        uint contents = input.item.property("BarrierType", "glass") == "glass" ? 8 : 4;
        array<Pane> panes = export_panes(input);
        for (uint index = 0; index < panes.length(); ++index) {
            array<Piece> fragments = pieces(panes[index], input.item.pose.forward);
            for (uint fragment = 0; fragment < fragments.length(); ++fragment) {
                editor::CollisionShape shape;
                shape.minimum = fragments[fragment].minimum;
                shape.maximum = fragments[fragment].maximum;
                shape.contents = contents;
                shape.tag = "barrier-pane";
                source.shapes.insertLast(shape);
            }
        }
        result.collision_sources.insertLast(source);
        return result;
    }

    // half-unit pane, two textured faces
    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        array<Pane> panes = export_panes(input);
        editor::Vector normal = input.item.pose.forward;
        bool grating = input.item.property("BarrierType", "glass") == "grating";
        int axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        editor::Vector u = axis == 0 ? editor::Vector(0, 1, 0) : editor::Vector(1, 0, 0);
        editor::Vector v = axis == 2 ? editor::Vector(0, -1, 0) : editor::Vector(0, 0, -1);
        if (!grating) {
            editor::Vector turn = v.cross(u);
            editor::Vector rotated_u = (u + turn.cross(u)) * 0.7071067811865476;
            v = (v + turn.cross(v)) * 0.7071067811865476;
            u = rotated_u;
        }
        double scale = grating ? 0.25 : 0.15;
        TextureAxis uaxis(u.x, u.y, u.z, 0, scale), vaxis(v.x, v.y, v.z, 0, scale);
        string material = resource::material_name(grating ? "barrier.pane:grating" : "barrier.pane:glass");
        editor::Vector phase(input.item.pose.phase_x * 32, input.item.pose.phase_y * 32, input.item.pose.phase_z * 32);
        editor::Vector entity_origin = input.logic_origin - phase;
        string filter_name = "barrier_grating_filter_" + input.item.identity;
        for (uint index = 0; index < panes.length(); ++index) {
                    editor::Vector origin = grating ? entity_origin : editor::Vector();
                    EntityDraft@ entity = builder.create(grating ? "func_brush" : "func_detail", "",
                                                         origin.x, origin.y, origin.z);
                    if (grating) {
                        entity.keyvalue("disablereceiveshadows", "0"); entity.keyvalue("disableshadows", "0");
                        entity.keyvalue("InputFilter", "0"); entity.keyvalue("invert_exclusion", "0");
                        entity.keyvalue("renderamt", "255"); entity.keyvalue("rendercolor", "255 255 255");
                        entity.keyvalue("renderfx", "14"); entity.keyvalue("rendermode", "0");
                        entity.keyvalue("solidbsp", "0"); entity.keyvalue("Solidity", "1");
                        entity.keyvalue("spawnflags", "2"); entity.keyvalue("StartDisabled", "0");
                        entity.keyvalue("vrad_brush_cast_shadows", "0");
                    }
                    array<Piece> fragments = pieces(panes[index], normal);
                    for (uint fragment = 0; fragment < fragments.length(); ++fragment) {
                        editor::Vector low = fragments[fragment].minimum, high = fragments[fragment].maximum;
                        BoxDraft@ brush = entity.box(PlacementFrame(), low.x, low.y, low.z,
                                                     high.x, high.y, high.z, resource::material_name("tool_materials:nodraw"));
                        brush.surface(BoxFace(axis * 2), material, uaxis, vaxis);
                        brush.surface(BoxFace(axis * 2 + 1), material, uaxis, vaxis);
                    }
                    if (grating) {
                        // BEE2 precomp/barriers.py default grating: player and filtered physics clips.
                        EntityDraft@ player_clip = builder.create("func_detail", "", 0, 0, 0);
                        EntityDraft@ physics_clip = builder.create("func_clip_vphysics", "",
                                                                   entity_origin.x, entity_origin.y, entity_origin.z);
                        physics_clip.keyvalue("filtername", filter_name);
                        for (uint fragment = 0; fragment < fragments.length(); ++fragment) {
                            editor::Vector low = fragments[fragment].minimum, high = fragments[fragment].maximum;
                            if (axis == 0) { low.x -= 1.75; high.x += 1.75; }
                            else if (axis == 1) { low.y -= 1.75; high.y += 1.75; }
                            else { low.z -= 1.75; high.z += 1.75; }
                            player_clip.box(PlacementFrame(), low.x, low.y, low.z, high.x, high.y, high.z,
                                            resource::material_name("barrier.pane:player_clip"));
                            physics_clip.box(PlacementFrame(), low.x, low.y, low.z, high.x, high.y, high.z,
                                             resource::material_name("tool_materials:trigger"));
                        }
                    }
        }
        if (grating && panes.length() != 0) {
            EntityDraft@ filter = builder.create("filter_activator_class", filter_name,
                                                 entity_origin.x, entity_origin.y, entity_origin.z);
            filter.keyvalue("filterclass", "prop_paint_bomb");
            filter.keyvalue("Negated", "1");
        }
        if (panes.length() != 0) export_grid_frames(builder, input);
    }
}
