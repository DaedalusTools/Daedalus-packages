namespace panel {
    editor::Vector panel_phase(const editor::Item &in item) {
        return editor::Vector(item.pose.phase_x * 32, item.pose.phase_y * 32, item.pose.phase_z * 32);
    }

    editor::Vector panel_tile_center(const editor::ExportInput &in input) {
        return input.origin - input.item.pose.normal * 64 + panel_phase(input.item);
    }

    editor::Vector panel_local_position(const editor::ExportInput &in input, const editor::Vector &in local) {
        editor::Vector lateral = input.item.pose.normal.cross(input.item.pose.forward);
        return input.origin + input.item.pose.forward * local.x + lateral * local.y +
               input.item.pose.normal * local.z + panel_phase(input.item);
    }

    editor::Vector panel_tile_position(const editor::ExportInput &in input, int u, int v) {
        editor::Vector position = panel_tile_center(input);
        int normal_axis = input.item.pose.normal.x != 0 ? 0 : input.item.pose.normal.y != 0 ? 1 : 2;
        int u_axis = normal_axis == 0 ? 1 : 0;
        int v_axis = normal_axis == 2 ? 1 : 2;
        if (u_axis == 0) position.x += u * 32 - 48;
        else if (u_axis == 1) position.y += u * 32 - 48;
        else position.z += u * 32 - 48;
        if (v_axis == 0) position.x += v * 32 - 48;
        else if (v_axis == 1) position.y += v * 32 - 48;
        else position.z += v * 32 - 48;
        return position;
    }

    void add_panel_source_tiles(editor::FinalTileQueries &inout result,
                                const editor::ExportInput &in input) {
        for (int u = 0; u < 4; ++u)
            for (int v = 0; v < 4; ++v) {
                editor::FinalTileProbe probe;
                probe.position = panel_tile_position(input, u, v);
                probe.normal = input.item.pose.normal;
                result.probes.insertLast(probe);
            }
    }

    void add_panel_overlay_source(editor::FinalTileQueries &inout result,
                                  const editor::ExportInput &in input) {
        editor::Vector extent = (editor::Vector(1, 1, 1) -
                                 editor::Vector(abs(input.item.pose.normal.x),
                                                abs(input.item.pose.normal.y),
                                                abs(input.item.pose.normal.z))) * 16;
        for (int u = 0; u < 4; ++u)
            for (int v = 0; v < 4; ++v) {
                editor::Vector center = panel_tile_position(input, u, v);
                editor::FinalOverlaySourceProbe probe;
                probe.minimum = center - extent;
                probe.maximum = center + extent;
                probe.normal = input.item.pose.normal;
                result.overlay_source_probes.insertLast(probe);
            }
    }

    void add_panel_vertical_picker_probes(editor::FinalTileQueries &inout result,
                                          const editor::ExportInput &in input) {
        for (uint template_index = 0; template_index < input.templates.length(); ++template_index) {
            const editor::SourceTemplate source = input.templates[template_index];
            if (source.resource != "panel:templates_angled_pan_90") continue;
            for (uint marker_index = 0; marker_index < source.markers.length(); ++marker_index) {
                const editor::SourceMarker marker = source.markers[marker_index];
                if (marker.class_name != "bee2_template_colorpicker") continue;
                editor::FinalTileProbe probe;
                probe.position = panel_local_position(input, marker.position);
                probe.normal = input.item.pose.normal;
                result.probes.insertLast(probe);
            }
        }
    }

    editor::FinalTileQueries angled_source_tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        bool is_moving = input.incoming_channels.length() != 0;
        bool is_deployed = input.item.property("StartDeployed", "1") != "0";
        result.overlays_enabled = true;
        if (input.content.style != "BEE2_CLEAN") return result;
        string angle = input.item.property("AngledPanelType", "angle_45");
        if (angle_index(angle) < 0) return result;
        add_panel_source_tiles(result, input);
        if (!is_moving && is_deployed && angle == "angle_90")
            add_panel_vertical_picker_probes(result, input);
        if (result.overlays_enabled)
            add_panel_overlay_source(result, input);
        editor::FinalTileEntitySourceProbe probe;
        probe.anchor = panel_tile_center(input);
        probe.normal = input.item.pose.normal;
        result.tile_entity_source_probes.insertLast(probe);
        if (is_moving && is_deployed)
            result.terrain_blocks.insertLast(input.origin +
                math::rotate_local(editor::Vector(-128, 0, -128), input.item.pose));
        return result;
    }

    editor::FinalTileQueries flip_source_tile_queries(const editor::ExportInput &in input) {
        editor::FinalTileQueries result;
        result.overlays_enabled = true;
        if (input.content.style != "BEE2_CLEAN") return result;
        add_panel_source_tiles(result, input);
        editor::FinalTileEntitySourceProbe probe;
        probe.anchor = panel_tile_center(input);
        probe.normal = input.item.pose.normal;
        result.tile_entity_source_probes.insertLast(probe);
        return result;
    }

    editor::FinalTileQueries glass_backing_queries(const editor::ExportInput &in input) {
        return editor::FinalTileQueries();
    }
}
