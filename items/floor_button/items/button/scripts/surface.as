namespace floor_button {
    array<editor::Vector> surface_markers(const editor::SourceTemplate &in source) {
        array<editor::Vector> result;
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "bee2_template_tilesetter" && marker.class_name != "bee2_template_colorpicker")
                continue;
            bool found = false;
            uint insertion = result.length();
            for (uint existing = 0; existing < result.length(); ++existing) {
                if (result[existing] == marker.position) found = true;
                if (insertion == result.length() && (marker.position.x < result[existing].x ||
                    (marker.position.x == result[existing].x && marker.position.y < result[existing].y)))
                    insertion = existing;
            }
            if (!found) result.insertAt(insertion, marker.position);
        }
        return result;
    }

    editor::SurfaceProbes surface_probes(const editor::ExportInput &in input) {
        editor::SurfaceProbes result;
        array<editor::Vector> markers = surface_markers(selected_template(input));
        for (uint index = 0; index < markers.length(); ++index) {
            editor::SurfaceProbe probe;
            probe.position = input.origin + math::rotate_local(markers[index], input.item.pose);
            probe.normal = input.item.pose.normal;
            probe.require_plain_terrain = probe.include_owners = true;
            result.probes.insertLast(probe);
        }
        return result;
    }

    bool selected_group(const string &in group, bool single) {
        return group == "" || group == "common" || group == (single ? "single" : "multi");
    }

    bool valid_group(const string &in group) {
        return group == "" || group == "common" || group == "single" || group == "multi";
    }

    string tile_size(string material) {
        for (uint index = 0; index < material.length(); ++index)
            if (material[index] >= 65 && material[index] <= 90) material[index] += 32;
        const array<string> materials = {
            "metal/black_wall_metal_002a", "metal/black_wall_metal_002b", "metal/black_wall_metal_002c",
            "metal/black_wall_metal_002e", "tile/white_wall_tile001a", "tile/white_wall_tile003a",
            "tile/white_wall_tile003b", "tile/white_wall_tile003c", "tile/white_wall_tile003f",
            "tile/white_wall_tile003h", "tile/white_wall_state"};
        const array<string> sizes = {"2x2", "4x4", "1x1", "2x1", "1x1", "1x1", "1x1", "2x2", "4x4", "1x1", "2x2"};
        int index = materials.find(material);
        return index < 0 ? "" : sizes[index];
    }

    editor::SourceFace source_face(const editor::SourceTemplate &in source, int identity) {
        for (uint solid = 0; solid < source.solids.length(); ++solid)
            for (uint face = 0; face < source.solids[solid].faces.length(); ++face)
                if (source.solids[solid].faces[face].identity == identity) return source.solids[solid].faces[face];
        return editor::SourceFace();
    }

    class SurfaceTile {
        editor::Vector center;
        editor::Region cutout;
        editor::SurfaceClaim region;
    }

    SurfaceTile surface_tile(const editor::Vector &in local, const editor::ExportInput &in input) {
        SurfaceTile result;
        result.center = input.origin + math::rotate_local(local, input.item.pose);
        editor::Vector normal = input.item.pose.normal;
        result.cutout.minimum = result.center - editor::Vector(
            normal.x == 0 ? 16 : normal.x > 0 ? 4 : 0,
            normal.y == 0 ? 16 : normal.y > 0 ? 4 : 0,
            normal.z == 0 ? 16 : normal.z > 0 ? 4 : 0);
        result.cutout.maximum = result.center + editor::Vector(
            normal.x == 0 ? 16 : normal.x < 0 ? 4 : 0,
            normal.y == 0 ? 16 : normal.y < 0 ? 4 : 0,
            normal.z == 0 ? 16 : normal.z < 0 ? 4 : 0);
        result.region.minimum = result.cutout.minimum;
        result.region.maximum = result.cutout.maximum;
        result.region.axis = normal.x != 0 ? 0 : normal.y != 0 ? 1 : 2;
        if (normal.x != 0) result.region.minimum.x = result.region.maximum.x = result.center.x;
        if (normal.y != 0) result.region.minimum.y = result.region.maximum.y = result.center.y;
        if (normal.z != 0) result.region.minimum.z = result.region.maximum.z = result.center.z;
        return result;
    }

    bool is_grid_aligned(const editor::Vector &in position, const editor::Vector &in normal) {
        editor::Vector grid = (position - editor::Vector(normal.x == 0 ? 16 : 0,
                                                       normal.y == 0 ? 16 : 0, normal.z == 0 ? 16 : 0)) * (1.0 / 32);
        return grid.x == int(grid.x) && grid.y == int(grid.y) && grid.z == int(grid.z);
    }

    array<int> picker_faces(const editor::SourceMarker &in picker) {
        array<int> result;
        string text = picker.field("faces");
        uint index = 0;
        while (index < text.length()) {
            if (text[index] == 32 || (text[index] >= 9 && text[index] <= 13)) { ++index; continue; }
            uint end = index;
            while (end < text.length() && text[end] != 32 && (text[end] < 9 || text[end] > 13)) ++end;
            string word = text.substr(index, end - index);
            uint consumed = 0;
            int64 face = parseInt(word, 10, consumed);
            if (consumed != word.length()) return array<int>();
            result.insertLast(int(face));
            index = end;
        }
        return result;
    }

    void append_surface(editor::ExportPlan &inout result, const editor::ExportInput &in input,
                        const editor::SourceTemplate &in source) {
        array<editor::Vector> markers = surface_markers(source);
        if (markers.length() != 16 || input.surfaces.length() != 16) {
            result.diagnostic = "Floor button template must declare sixteen surface markers.";
            return;
        }
        bool has_white = false, has_black = false, missing = false, aligned = true;
        array<SurfaceTile> tiles;
        for (uint index = 0; index < markers.length(); ++index) {
            if (markers[index].x != markers[0].x + int(index / 4) * 32 ||
                markers[index].y != markers[0].y + int(index % 4) * 32) {
                result.diagnostic = "Floor button surface markers must form a four-by-four 32-unit grid.";
                return;
            }
            tiles.insertLast(surface_tile(markers[index], input));
            aligned = aligned && is_grid_aligned(tiles[index].center, input.item.pose.normal);
            missing = missing || !input.surfaces[index].exists;
            has_white = has_white || (input.surfaces[index].exists && input.surfaces[index].white);
            has_black = has_black || (input.surfaces[index].exists && !input.surfaces[index].white);
        }
        bool single = !missing && (!has_white || !has_black);
        editor::TemplateBrush brush;
        brush.resource = source.resource;
        brush.origin = input.origin;
        brush.forward = input.item.pose.forward;
        brush.normal = input.item.pose.normal;
        brush.detail = true;
        for (int pass = 0; pass < 2; ++pass)
          for (uint marker = 0; marker < source.markers.length(); ++marker)
            if (source.markers[marker].class_name == "func_detail") {
                if (!valid_group(source.markers[marker].group)) {
                    result.diagnostic = "Unsupported Floor button template visgroup.";
                    return;
                }
                bool common = source.markers[marker].group == "" || source.markers[marker].group == "common";
                if (common == (pass == 0) && selected_group(source.markers[marker].group, single))
                    for (uint solid = 0; solid < source.markers[marker].solids.length(); ++solid)
                        brush.solids.insertLast(source.markers[marker].solids[solid]);
            }
        array<bool> suppressed(16, false), consumed(16, false);
        array<editor::SourceMarker> pickers;
        for (uint index = 0; index < source.markers.length(); ++index) {
            editor::SourceMarker marker = source.markers[index];
            if (marker.class_name != "bee2_template_tilesetter" && marker.class_name != "bee2_template_colorpicker")
                continue;
            if (!valid_group(marker.group)) {
                result.diagnostic = "Unsupported Floor button template visgroup.";
                return;
            }
            if (!selected_group(marker.group, single)) continue;
            int tile = markers.find(marker.position);
            if (marker.class_name == "bee2_template_tilesetter") {
                if (marker.field("skin") != "4") {
                    result.diagnostic = "Unsupported Floor button tilesetter skin.";
                    return;
                }
                suppressed[tile] = true;
                continue;
            }
            if (marker.field("tex_white") != "" || marker.field("tex_black") != "" ||
                (marker.field("use_pattern") != "0" && marker.field("use_pattern") != "1") ||
                (marker.field("remove_brush") != "0" && marker.field("remove_brush") != "2")) {
                result.diagnostic = "Unsupported Floor button color-picker source behavior.";
                return;
            }
            uint insertion = pickers.length();
            for (uint previous = 0; previous < pickers.length(); ++previous)
                if (parseInt(marker.field("priority", "0")) > parseInt(pickers[previous].field("priority", "0"))) {
                    insertion = previous; break;
                }
            pickers.insertAt(insertion, marker);
        }
        array<int> patterned, colored;
        array<editor::TextureRequest> colors;
        for (uint index = 0; index < pickers.length(); ++index) {
            editor::SourceMarker picker = pickers[index];
            int tile = markers.find(picker.position);
            bool removes = picker.field("remove_brush") == "2";
            if (removes && input.surfaces[tile].exists) suppressed[tile] = true;
            if (!input.surfaces[tile].exists || consumed[tile]) continue;
            array<int> faces = picker_faces(picker);
            if (faces.length() == 0) {
                result.diagnostic = "Invalid Floor button color-picker face list.";
                return;
            }
            if (picker.field("use_pattern") == "1") {
                editor::PatternRequest pattern;
                pattern.position = picker.position;
                pattern.normal = editor::Vector(0, 0, 1);
                for (uint face = 0; face < faces.length(); ++face)
                    if (patterned.find(faces[face]) < 0) {
                        patterned.insertLast(faces[face]); pattern.faces.insertLast(faces[face]);
                    }
                if (pattern.faces.length() != 0) brush.patterns.insertLast(pattern);
            } else {
                for (uint face = 0; face < faces.length(); ++face) {
                    if (colored.find(faces[face]) >= 0) continue;
                    colored.insertLast(faces[face]);
                    editor::SourceFace source_side = source_face(source, faces[face]);
                    if (source_side.identity != faces[face]) {
                        result.diagnostic = "Floor button picker references an unknown source face.";
                        return;
                    }
                    editor::TextureRequest texture;
                    texture.face = faces[face];
                    texture.tile_size = tile_size(source_side.material);
                    if (texture.tile_size == "") {
                        result.diagnostic = "Floor button picker source material has no selected package recipe: " + source_side.material;
                        return;
                    }
                    editor::Vector source_normal = math::rotate_local(source_side.normal, input.item.pose);
                    texture.normal = editor::Vector(source_normal.x, source_normal.y, -source_normal.z);
                    if (texture.normal.dot(texture.normal) != 1 ||
                        (texture.normal.x != 0 && texture.normal.x != 1 && texture.normal.x != -1) ||
                        (texture.normal.y != 0 && texture.normal.y != 1 && texture.normal.y != -1) ||
                        (texture.normal.z != 0 && texture.normal.z != 1 && texture.normal.z != -1)) {
                        result.diagnostic = "Floor button picker source face has a non-cardinal transformed normal.";
                        return;
                    }
                    texture.position = input.origin + math::rotate_local(source_side.center, input.item.pose) - source_normal +
                        editor::Vector(input.item.pose.phase_x * 32, input.item.pose.phase_y * 32, input.item.pose.phase_z * 32);
                    texture.palette = (input.surfaces[tile].white ? "white." : "black.") +
                        (texture.normal.z > 0 ? "floor" : texture.normal.z < 0 ? "ceiling" : "wall");
                    texture.upright = false;
                    colors.insertLast(texture);
                }
            }
            if (removes) consumed[tile] = true;
        }
        // template_brush.py::retexture_template: first success per kind; a pattern wins over force-color.
        for (uint index = 0; index < colors.length(); ++index)
            if (patterned.find(colors[index].face) < 0) brush.textures.insertLast(colors[index]);
        for (uint index = 0; index < tiles.length(); ++index) {
            if (aligned && input.surfaces[index].exists) result.complete_regions.insertLast(tiles[index].region);
            if (input.surfaces[index].owners.length() != 0) {
                editor::SurfaceCompetitors competitors;
                competitors.region = tiles[index].region;
                competitors.owners = input.surfaces[index].owners;
                brush.competitors.insertLast(competitors);
            }
            if (!aligned || !suppressed[index] || !input.surfaces[index].exists) continue;
            result.cutouts.insertLast(tiles[index].cutout);
            result.claims.insertLast(tiles[index].region);
            // Skin 4/remove_brush=2 remove only the surface layer, never the solid backing.
            editor::SurfaceSlab slab;
            slab.center = tiles[index].center;
            slab.forward = input.item.pose.forward;
            slab.normal = input.item.pose.normal;
            slab.half_width = slab.half_height = 16;
            slab.depth = 4;
            slab.material = resource::material_name("tool_materials:nodraw");
            result.slabs.insertLast(slab);
        }
        if (!aligned)
            result.required_evidence.insertLast("Floor button surface markers require a 32-unit-aligned mounting pose.");
        if (missing)
            result.required_evidence.insertLast("Floor button requires plain solid backing and exposed non-goo tiles across its full surface.");
        result.brushes.insertLast(brush);
    }

    editor::SurfaceFinish finish_surface(const editor::SurfaceFinishInput &in input) {
        editor::SurfaceFinish result;
        for (uint index = 0; index < input.coverage.length(); ++index)
            if (!input.coverage[index].absent) {
                result.required_evidence.insertLast("Floor button requires shared final-surface ordering for competing item contributors.");
                break;
            }
        for (uint index = 0; index < input.samples.length(); ++index) {
            if (!input.samples[index].selected) {
                result.diagnostic = "Floor button selected Normal recipe cannot resolve its source tile or topology.";
                return result;
            }
            result.materials.insertLast(input.samples[index]);
        }
        return result;
    }
}
