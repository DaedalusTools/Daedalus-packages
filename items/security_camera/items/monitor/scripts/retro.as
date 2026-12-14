namespace security_camera_monitor {
    string retro_cover_resource() { return "security_camera:monitor_cover_retro"; }

    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        result.resources = {retro_cover_resource()};
        return result;
    }

    editor::FinalTileQueries tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        bool sliding = selected_style(input.content.style).has_sliding_covers;
        if (!sliding && !selected_style(input.content.style).uses_retro_cover) return result;
        result.purpose = sliding ? "monitor_sliding_covers" : "monitor_retro_cover";
        editor::Vector origin = input.origin;
        for (int panel = 0; panel < 2; ++panel)
            for (int x = -48; x <= 48; x += 32)
                for (int y = -48; y <= 48; y += 32) {
                    editor::FinalTileProbe probe;
                    probe.position = frame_world(input.item.pose, origin, editor::Vector(x + panel * 128, y, -64));
                    probe.normal = input.item.pose.normal;
                    result.probes.insertLast(probe);
                }
        if (sliding) {
            editor::Vector world_u = abs(input.item.pose.normal.x) > 0.5
                ? editor::Vector(0, 1, 0) : editor::Vector(1, 0, 0);
            bool is_positive_u = input.item.pose.normal.cross(input.item.pose.forward).dot(world_u) > 0;
            for (uint panel = 0; panel < 2; ++panel) {
                editor::FinalTilePatternQuery pattern;
                pattern.is_wall = true;
                for (uint u = 0; u < 4; ++u)
                    for (uint v = 0; v < 4; ++v)
                        pattern.probe_indices.insertLast(panel * 16 + v * 4 + (is_positive_u ? u : 3 - u));
                result.patterns.insertLast(pattern);
            }
        }
        return result;
    }

    array<int> face_ids(const string &in text) {
        array<int> result;
        int first = 0;
        while (first < int(text.length())) {
            int last = text.findFirst(" ", first);
            if (last < 0) last = int(text.length());
            if (last > first) result.insertLast(int(parseInt(text.substr(first, last - first))));
            first = last + 1;
        }
        return result;
    }

    string tile_color(const string &in kind) {
        if (kind == "white" || kind == "white_4x4" || kind == "goo_side_white") return "white";
        if (kind == "black" || kind == "black_4x4" || kind == "goo_side_black") return "black";
        return "";
    }

    bool uniform_panel(const array<editor::FinalTileFact> &in tiles, uint first) {
        if (!tiles[first].has_source_tile_entry) return false;
        for (uint index = first + 1; index < first + 16; ++index)
            if (!tiles[index].has_source_tile_entry || tiles[index].kind != tiles[first].kind) return false;
        return true;
    }

    int quarter_index(const editor::Vector &in point) {
        int panel = point.x < 64 ? 0 : 1;
        int x = int(round((point.x - panel * 128 + 48) / 32));
        int y = int(round((point.y + 48) / 32));
        return panel * 16 + x * 4 + y;
    }

    editor::FinalTileEdits finish_retro_cover(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (input.purpose != "monitor_retro_cover") return result;
        if (!input.is_surface_ownership_validated) {
            result.diagnostic = "CRT monitor cover requires validated ownership of its source tiles.";
            return result;
        }
        if (input.tiles.length() != 32 || input.templates.length() != 1 ||
            input.templates[0].resource != retro_cover_resource()) {
            result.diagnostic = "CRT monitor cover requires its authored template and 32 source tile probes.";
            return result;
        }
        for (uint index = 0; index < input.tiles.length(); ++index)
            if (!input.tiles[index].presence_is_resolved) {
                result.diagnostic = "CRT monitor cover cannot resolve its source tiles.";
                return result;
            }
        const editor::SourceTemplate source = input.templates[0];
        string lower = uniform_panel(input.tiles, 0) ? "lower_single" : "lower_multi";
        string upper = uniform_panel(input.tiles, 16) ? "upper_single" : "upper_multi";
        editor::TemplateBrush brush;
        brush.resource = source.resource;
        brush.origin = input.origin;
        brush.forward = input.item.pose.forward;
        brush.normal = input.item.pose.normal;
        for (uint solid = 0; solid < source.solids.length(); ++solid)
            if (source.solids[solid].group == "" || source.solids[solid].group == lower ||
                source.solids[solid].group == upper)
                brush.solids.insertLast(source.solids[solid].identity);

        // monitor_retro.cfg and cover_retro.vmf: choose single/multi independently,
        // force white picker faces to wood, and remove the original quarter tiles.
        array<int> painted_faces;
        for (uint index = 0; index < source.markers.length(); ++index) {
            const editor::SourceMarker marker = source.markers[index];
            if (marker.group != "" && marker.group != lower && marker.group != upper) continue;
            if (marker.class_name == "bee2_template_conf") {
                brush.realign_faces = face_ids(marker.field("realign_faces"));
                continue;
            }
            if (marker.class_name != "bee2_template_colorpicker" &&
                marker.class_name != "bee2_template_tilesetter") continue;
            int quarter = quarter_index(marker.position);
            if (quarter < 0 || quarter >= 32) {
                result.diagnostic = "CRT monitor template marker lies outside its two source tiles.";
                return result;
            }
            const editor::FinalTileFact tile = input.tiles[quarter];
            string color = tile_color(tile.kind);
            if (tile.has_source_tile_entry && color != "" && marker.class_name == "bee2_template_colorpicker") {
                array<int> faces = face_ids(marker.field("faces"));
                for (uint face = 0; face < faces.length(); ++face) {
                    if (painted_faces.find(faces[face]) >= 0) continue;
                    painted_faces.insertLast(faces[face]);
                    if (color == "white") {
                        editor::AuthoredFaceMaterial material;
                        material.face = faces[face];
                        material.material = marker.field("tex_white");
                        brush.face_materials.insertLast(material);
                    }
                }
            }
        }
        // Skin 5 is VOID in template_brush.py::SKIN_TO_TILETYPE, not Grid_Default.
        for (uint index = 0; index < input.tiles.length(); ++index) {
            if (!input.tiles[index].has_source_tile_entry) continue;
            int panel = int(index / 16), x = int(index % 16 / 4), y = int(index % 4);
            result.removal_patches.insertLast(cover_patch(input.item.pose, input.origin,
                -64 + panel * 128 + x * 32, -32 + panel * 128 + x * 32,
                -64 + y * 32, -32 + y * 32));
        }
        for (uint solid = 0; solid < source.solids.length(); ++solid) {
            const editor::SourceSolid geometry = source.solids[solid];
            if (brush.solids.find(geometry.identity) < 0) continue;
            for (uint side = 0; side < geometry.faces.length(); ++side) {
                const editor::SourceFace face = geometry.faces[side];
                bool overridden = false;
                for (uint material = 0; material < brush.face_materials.length(); ++material)
                    if (brush.face_materials[material].face == face.identity) overridden = true;
                if (overridden || face.material != "METAL/BLACK_WALL_METAL_002B") continue;
                editor::TextureRequest texture;
                texture.face = face.identity;
                texture.position = frame_world(input.item.pose, input.origin, face.center);
                texture.normal = frame_world(input.item.pose, editor::Vector(), face.normal);
                texture.palette = "black";
                texture.tile_size = "4x4";
                brush.textures.insertLast(texture);
            }
        }
        // Pickers can name faces in both alternative groups; retain only selected faces.
        for (int index = int(brush.face_materials.length()) - 1; index >= 0; --index) {
            bool selected = false;
            for (uint solid = 0; solid < source.solids.length(); ++solid)
                if (brush.solids.find(source.solids[solid].identity) >= 0)
                    for (uint face = 0; face < source.solids[solid].faces.length(); ++face)
                        if (source.solids[solid].faces[face].identity == brush.face_materials[index].face)
                            selected = true;
            if (!selected) brush.face_materials.removeAt(index);
        }
        result.authored_brushes.insertLast(brush);
        return result;
    }
}
