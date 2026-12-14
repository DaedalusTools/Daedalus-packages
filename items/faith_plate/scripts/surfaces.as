namespace faith_plate {
    editor::Vector target_up(const editor::Item &in item) {
        return item.pose.normal.z != 0 ? editor::Vector(1, 0, 0) : editor::Vector(0, 0, 1);
    }
    editor::Vector tile_center(const editor::Item &in item, int index) {
        editor::Vector forward = is_target(item) ? target_up(item).cross(item.pose.normal) : item.pose.forward;
        return surface(item) * editor::CELL_SIZE +
               math::rotate_local(editor::Vector((index / 4) * 32 - 48, (index % 4) * 32 - 48, 0),
                                  forward, item.pose.normal);
    }
    editor::SurfaceClaim mounting_face(const editor::Item &in item) {
        editor::SurfaceClaim result;
        editor::Vector normal = item.pose.normal;
        result.axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        result.minimum = item.pose.cell * editor::CELL_SIZE;
        result.maximum = result.minimum + editor::Vector(128, 128, 128);
        editor::Vector center = surface(item) * editor::CELL_SIZE;
        if (result.axis == 0) result.minimum.x = result.maximum.x = center.x;
        if (result.axis == 1) result.minimum.y = result.maximum.y = center.y;
        if (result.axis == 2) result.minimum.z = result.maximum.z = center.z;
        return result;
    }
    bool accepts_portal(const array<bool> &in white, const editor::Vector &in normal) {
        if (!(white[5] && white[6] && white[9] && white[10])) return false;
        bool columns = true, rows = normal.z != 0;
        for (int index = 0; index < 4; ++index) {
            columns = columns && white[4 + index] && white[8 + index];
            rows = rows && white[index * 4 + 1] && white[index * 4 + 2];
        }
        return columns || rows;
    }
    bool visible_target(const editor::ExportInput &in input) {
        if (input.partner.identity == 0) return false;
        return !(aligned(input.partner) && input.partner.pose.normal.z == -1 &&
                 control(input.partner, input.item, true).z < position(input.item).z);
    }
    bool emits_helper(const editor::ExportInput &in input) {
        array<bool> white(16);
        for (uint index = 0; index < input.surfaces.length(); ++index)
            white[index] = input.surfaces[index].exists && input.surfaces[index].white;
        return visible_target(input) && accepts_portal(white, input.item.pose.normal);
    }
    editor::SurfaceProbes surface_queries(const editor::ExportInput &in input) {
        editor::SurfaceProbes result;
        for (int index = 0; index < 16; ++index) {
            editor::SurfaceProbe probe; probe.position = tile_center(input.item, index);
            probe.normal = input.item.pose.normal; result.probes.insertLast(probe);
        }
        return result;
    }
    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        if (is_target(input.item)) result.resources = {"faith_plate:target_helper"};
        else result.resources = {"faith_plate:small_surface", "faith_plate:large_trigger"};
        return result;
    }
    editor::FinalTileQueries tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        result.overlays_enabled = !is_target(input.item) || visible_target(input);
        array<bool> remove(16, large(input.item));
        if (!is_target(input.item) && !large(input.item)) {
            bool declared = false;
            for (uint source = 0; source < input.templates.length(); ++source) {
                if (input.templates[source].resource != "faith_plate:small_surface") continue;
                if (input.templates[source].solids.length() != 0) return result;
                for (uint index = 0; index < input.templates[source].markers.length(); ++index) {
                    editor::SourceMarker marker = input.templates[source].markers[index];
                    if (marker.class_name == "bee2_template_conf") {
                        if (declared || marker.field("template_id") != "BEE2_CLEAN_FAITH_PLATE_SMALL")
                            return editor::FinalTileQueries();
                        declared = true; continue;
                    }
                    if (marker.class_name != "bee2_template_tilesetter" || marker.field("color") != "tile" ||
                        marker.field("skin") != "5" || marker.field("force") != "0" ||
                        marker.field("angles") != "0 0 0" || marker.position.z != -64 ||
                        marker.position.x < -48 || marker.position.x > 48 || marker.position.y < -48 ||
                        marker.position.y > 48 || (int(marker.position.x) + 48) % 32 != 0 ||
                        (int(marker.position.y) + 48) % 32 != 0) return editor::FinalTileQueries();
                    int slot = (int(marker.position.x) + 48) / 32 * 4 + (int(marker.position.y) + 48) / 32;
                    if (remove[slot]) return editor::FinalTileQueries();
                    remove[slot] = true;
                }
            }
            if (!declared) return editor::FinalTileQueries();
        }
        for (int index = 0; index < 16; ++index) {
            if (!is_target(input.item) && !remove[index]) continue;
            editor::FinalTileProbe probe; probe.position = tile_center(input.item, index);
            probe.normal = input.item.pose.normal; result.probes.insertLast(probe);
        }
        return result;
    }
    editor::FinalTileEdits finish_tiles(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        bool target = is_target(input.item), source_tile = false;
        if (!input.is_surface_ownership_validated || input.tiles.length() == 0) {
            result.diagnostic = "Faith plate requires validated final surfaces and a valid authored surface template.";
            return result;
        }
        array<bool> white(16), present(16);
        for (uint index = 0; index < input.tiles.length(); ++index) {
            editor::FinalTileFact tile = input.tiles[index];
            if (!tile.presence_is_resolved || tile.kind == "goo_side_white" || tile.kind == "goo_side_black") {
                result.diagnostic = "Faith plate requires resolved static terrain binding."; return result;
            }
            for (uint face = 0; face < tile.faces.length(); ++face)
                if (!tile.faces[face].is_terrain) {
                    result.diagnostic = "Faith plate does not support moving-surface binding."; return result;
                }
            source_tile = source_tile || tile.has_source_tile_entry;
            if (target) {
                white[index] = tile.kind == "white" || tile.kind == "white_4x4";
                present[index] = white[index] || tile.kind == "black" || tile.kind == "black_4x4" ||
                                 tile.kind == "unclassified";
            } else if (tile.has_source_tile_entry) {
                editor::Vector extent(16, 16, 16);
                extent = extent - editor::Vector(abs(tile.normal.x), abs(tile.normal.y), abs(tile.normal.z)) * 16;
                editor::SurfacePatch patch; patch.minimum = tile.position - extent;
                patch.maximum = tile.position + extent; patch.normal = tile.normal;
                result.removal_patches.insertLast(patch);
                editor::SurfaceClaim claim; claim.axis = mounting_face(input.item).axis;
                claim.minimum = patch.minimum; claim.maximum = patch.maximum; result.claims.insertLast(claim);
            }
        }
        if (target) {
            if (!source_tile) { result.diagnostic = "Faith target requires source TileDef binding."; return result; }
            bool visible = input.overlays_enabled;
            if (visible && accepts_portal(white, input.item.pose.normal) != (input.entity_count != 0)) {
                result.diagnostic = "Faith target requires final-surface placement-helper recomposition (portal fit: " +
                                    accepts_portal(white, input.item.pose.normal) + ", emitted entities: " +
                                    input.entity_count + ")."; return result;
            }
            if (visible && (present[5] || present[6] || present[9] || present[10])) {
                editor::Overlay overlay; overlay.material = resource::material_name("faith_plate.target:bullseye");
                overlay.center = surface(input.item) * editor::CELL_SIZE; overlay.normal = input.item.pose.normal;
                editor::Vector u = overlay.normal.z != 0 ? editor::Vector(0, 1, 0) :
                                   editor::Vector(-overlay.normal.y, overlay.normal.x, 0);
                overlay.forward = overlay.normal.cross(u); overlay.dimensions = editor::Vector(64, 64, 0);
                result.overlays.insertLast(overlay);
            }
        }
        result.resolved_evidence = {"Faith plate final surface binding."};
        return result;
    }
}
