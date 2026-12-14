namespace light_strip {
    int color_index(const string &in value) {
        const array<string> colors = {"cool", "warm", "cold", "hidden_cool"};
        return colors.find(value);
    }
    string backing_evidence() { return "Clean light strip backing surfaces are unresolved."; }
    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result; result.embedded = false;
        int color = color_index(input.item.property("LightColor", "cool"));
        if (color != input.item.subtype)
            result.diagnostic = "Light strip color must match its subtype.";
        if (input.incoming_channels.length() != 0 || input.outgoing_channels.length() != 0)
            result.diagnostic = "Light strips have no signal ports.";
        result.required_evidence = {backing_evidence()};
        result.known_collision_reservation_contents = 511;
        editor::CollisionSource source;
        source.origin = input.origin; source.forward = input.item.pose.forward; source.normal = input.item.pose.normal;
        editor::CollisionShape shape;
        // Authored light_strip.vmf: the single clip face of the five-skip-sided brush is flattened.
        shape.minimum = editor::Vector(-16, -64, -64); shape.maximum = editor::Vector(16, 64, -64);
        shape.contents = 131; shape.tag = "flush";
        source.shapes.insertLast(shape); result.collision_sources.insertLast(source);
        return result;
    }
    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        InstanceDraft@ body = builder.instance("light_strip.strip:body", input.target,
                                               input.origin.x, input.origin.y, input.origin.z);
        body.angles(input.item.angles.x, input.item.angles.y, input.item.angles.z);
        array<string> colors = {"cool", "warm", "cold", "cool"};
        InstanceDraft@ light = builder.instance("light_strip.strip:" + colors[input.item.subtype], input.target,
                                                input.origin.x, input.origin.y, input.origin.z);
        light.angles(input.item.angles.x, input.item.angles.y, input.item.angles.z);
    }
    editor::FinalTileQueries tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        editor::Vector normal = input.item.pose.normal;
        editor::Vector lateral = normal.cross(input.item.pose.forward);
        for (int offset = -48; offset <= 48; offset += 32) {
            editor::FinalTileProbe probe;
            probe.position = input.origin + lateral * offset - normal * 64;
            probe.normal = normal;
            bool aligned = true;
            array<double> positions = {probe.position.x, probe.position.y, probe.position.z};
            array<double> normals = {normal.x, normal.y, normal.z};
            for (int axis = 0; axis < 3; ++axis)
                if (normals[axis] == 0) {
                    double index = (positions[axis] - 16) / 32;
                    if (abs(index - floor(index + 0.5)) >= 0.000001) aligned = false;
                }
            if (aligned) result.probes.insertLast(probe);
        }
        return result;
    }
    editor::FinalTileEdits finish_tiles(const editor::FinalTileInput &in input) {
        editor::FinalTileEdits result;
        for (uint index = 0; index < input.tiles.length(); ++index)
            if (!input.tiles[index].presence_is_resolved) return result;
        for (uint index = 0; index < input.tiles.length(); ++index) {
            editor::FinalTileFact tile = input.tiles[index];
            if (!tile.has_source_tile_entry || tile.kind == "void") continue;
            editor::Vector extent(16 * (1 - abs(tile.normal.x)), 16 * (1 - abs(tile.normal.y)),
                                  16 * (1 - abs(tile.normal.z)));
            editor::SurfacePatch patch;
            patch.minimum = tile.position - extent; patch.maximum = tile.position + extent;
            patch.normal = tile.normal; result.nodraw_patches.insertLast(patch);
        }
        result.resolved_evidence = {backing_evidence()};
        return result;
    }
}
