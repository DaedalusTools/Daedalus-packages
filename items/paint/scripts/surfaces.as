namespace paint {
    editor::FinalTileQueries tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        editor::Vector front = center(input.item), forward = input.item.pose.forward;
        editor::Vector lateral = input.item.pose.normal.cross(forward);
        for (int u = -48; u <= 48; u += 32)
            for (int v = -48; v <= 48; v += 32) {
                editor::FinalTileProbe probe;
                probe.position = front + forward * u + lateral * v;
                probe.normal = input.item.pose.normal;
                result.probes.insertLast(probe);
            }
        return result;
    }
    editor::FinalTileEdits finish_tiles(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        if (!input.is_surface_ownership_validated) {
            result.diagnostic = "Paint nozzle requires validated final surface ownership.";
            return result;
        }
        string kind;
        for (uint index = 0; index < input.tiles.length(); ++index) {
            editor::FinalTileFact tile = input.tiles[index];
            if (!tile.presence_is_resolved || !tile.has_source_tile_entry || tile.faces.length() == 0 ||
                (tile.kind != "white" && tile.kind != "white_4x4" && tile.kind != "black" && tile.kind != "black_4x4")) {
                result.diagnostic = "Paint nozzle requires complete static tile backing.";
                return result;
            }
            for (uint face = 0; face < tile.faces.length(); ++face)
                if (!tile.faces[face].is_terrain) result.diagnostic = "Paint nozzle requires static terrain backing.";
            if (index != 0 && tile.kind != kind) result.diagnostic = "Paint nozzle mixed backing requires placement-helper eligibility.";
            kind = tile.kind;
        }
        if (result.diagnostic == "") result.resolved_evidence.insertLast(backing_evidence());
        return result;
    }
}
