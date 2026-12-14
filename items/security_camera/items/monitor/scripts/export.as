namespace security_camera_monitor {
    editor::Vector local_world(const editor::ExportInput &in input, const editor::Vector &in local) {
        return input.origin + input.item.pose.forward * local.x +
            input.item.pose.normal.cross(input.item.pose.forward) * local.y +
            input.item.pose.normal * local.z;
    }

    editor::SpatialQueries spatial_queries(const editor::ExportInput &in input) {
        editor::SpatialQueries result;
        result.item_types = {"security_camera.camera", "security_camera.monitor", "laser.emitter_center",
                             "laser.emitter_offset", "ITEM_LASER_EMITTER"};
        result.logic_origin = true;
        return result;
    }

    editor::TerrainCellQueries terrain_queries(const editor::ExportInput &in input) {
        editor::TerrainCellQueries result;
        if (!selected_style(input.content.style).uses_floor_animation) return result;
        // monitor_clean.cfg: PosIsSolid's two floor-height checks select the
        // original straight, one-block-up, or two-blocks-up deployment animation.
        for (int depth = 0; depth < 2; ++depth)
            for (int y = -48; y <= 48; y += 32)
                for (int z = 16; z <= 112; z += 32) {
                    editor::Vector world = local_world(input, editor::Vector(-64 - depth * 128, y, z));
                    editor::TerrainCellQuery query;
                    query.cell = editor::Vector(floor(world.x / 128), floor(world.y / 128), floor(world.z / 128));
                    result.cells.insertLast(query);
                }
        return result;
    }

    string deployment_animation(const editor::ExportInput &in input) {
        for (uint depth = 0; depth < 2; ++depth) {
            bool solid = true;
            for (uint sample = 0; sample < 16; ++sample)
                solid = solid && input.terrain_facts[depth * 16 + sample].solid;
            if (solid) return depth == 0 ? "deploy_straight" : "deploy_angled01";
        }
        return "deploy_angled02";
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        MonitorStyle style = selected_style(input.content.style);
        result.embedded = true;
        result.known_collision_contents = 511;
        result.known_collision_reservation_contents = 511;
        if (style.resource == "")
            result.required_evidence.insertLast("The selected monitor style is not packaged.");
        string reversed = input.item.property("StartReversed", "1");
        if (reversed != "0" && reversed != "1")
            result.diagnostic = "Monitor StartReversed must be zero or one.";
        if (style.uses_floor_animation && input.terrain_facts.length() != 32)
            result.diagnostic = "Monitor deployment requires the selected terrain floor probes.";
        if (abs(input.item.pose.normal.z) > 0.1)
            result.diagnostic = "Monitor must be mounted on a wall.";
        editor::CollisionSource source;
        source.origin = input.origin;
        source.forward = input.item.pose.forward;
        source.normal = input.item.pose.normal;
        editor::CollisionShape body;
        body.minimum = style.uses_retro_cover ? editor::Vector(-50, -52, -80) : editor::Vector(-64, -64, -192);
        body.maximum = style.uses_retro_cover ? editor::Vector(178, 52, -62) : editor::Vector(192, 64, -64);
        body.contents = 1;
        source.shapes.insertLast(body);
        editor::CollisionShape protrusion;
        protrusion.minimum = editor::Vector(-60, -60, -64);
        protrusion.maximum = editor::Vector(188, 60, -42);
        protrusion.contents = 64;
        protrusion.tag = "protrusion";
        if (style.has_sliding_covers) source.shapes.insertLast(protrusion);
        result.collision_sources.insertLast(source);
        if (style.supports_broken_start || style.uses_retro_cover || style.has_sliding_covers) {
            editor::SurfacePatch area = cover_region(input, -64, 192, -64, 64);
            editor::SurfaceClaim claim;
            claim.axis = abs(input.item.pose.normal.x) > 0.5 ? 0 : 1;
            claim.minimum = area.minimum;
            claim.maximum = area.maximum;
            result.claims.insertLast(claim);
            if (style.supports_broken_start) result.removal_patches.insertLast(area);
        }
        if (style.can_shatter && reversed == "1")
            result.required_resources.insertLast(resource::engine_path("security_camera:monitor_spark_script"));
        return result;
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        MonitorStyle style = selected_style(input.content.style);
        if (style.resource == "") {
            builder.reject_export("The selected monitor style is not packaged.");
            return;
        }
        security_camera::export_camera_service(builder, input);
        InstanceDraft@ body = builder.instance(style.resource, input.target,
            input.origin.x, input.origin.y, input.origin.z);
        editor::Vector angles = input.item.angles + input.item.render_angles;
        body.angles(angles.x, angles.y, angles.z);
        if (style.uses_floor_animation) body.fixup("$anim", deployment_animation(input));

        // CreatePanel in monitor_clean.cfg generates the two moving 4-unit
        // wall covers; the original instance's comp_kv_setters orient movedir.
        editor::Vector panel_origin = local_world(input, editor::Vector(0, 0, -66));
        for (int panel_index = 0; style.has_sliding_covers && panel_index < 2; ++panel_index) {
            EntityDraft@ panel = builder.create("func_movelinear",
                input.target + (panel_index == 0 ? "-plat_bottom" : "-plat_top"),
                panel_origin.x, panel_origin.y, panel_origin.z);
            panel.keyvalue("parentname", input.target + "-plat_lifter");
            panel.keyvalue("movedistance", "126");
            panel.keyvalue("speed", "128");
        }

        // monitor_clean.cfg/monitor_p1.cfg always add impact/velocity breaking;
        // monitor.py adds the sensor for laser emitters or a selected turret-hated studio actor.
        if (input.item.property("StartReversed", "1") == "1") {
            if (style.can_shatter) {
                string resource = input.content.style == "BEE2_PORTAL_1"
                    ? "security_camera:monitor_break_p1" : "security_camera:monitor_break_clean";
                InstanceDraft@ impact = builder.instance(resource, input.target,
                    input.origin.x, input.origin.y, input.origin.z);
                impact.angles(angles.x, angles.y, angles.z);
                if (has_laser(input)) {
                    InstanceDraft@ laser = builder.instance("security_camera:monitor_laser", input.target,
                        input.origin.x, input.origin.y, input.origin.z);
                    laser.angles(angles.x, angles.y, angles.z);
                }
            } else if (style.supports_broken_start) {
                InstanceDraft@ broken = builder.instance("security_camera:monitor_broken_overgrown", input.target,
                    input.origin.x, input.origin.y, input.origin.z);
                broken.angles(angles.x, angles.y, angles.z);
            }
        }

        // CRT monitors use info_camera_link and display @camera directly on MonitorScreen.
        if (style.uses_retro_cover) return;
        bool cooperative = input.item.property("CoopMode", "0") == "1";
        if (cooperative) {
            body.input_port("relay_activate", "Trigger");
        } else {
            InstanceDraft@ detector = builder.instance("security_camera:monitor_los_detector", input.target,
                input.origin.x, input.origin.y, input.origin.z);
            detector.angles(angles.x, angles.y, angles.z);
            detector.input_port("player_det", "Enable");
        }
        // monitor_all.cfg's GlobalInput attaches to the established entrance
        // event; named input ports survive the mechanical instance freezer.
        EntityDraft@ entrance = builder.create("logic_relay", "@relay_spawn_on_entrance",
            input.logic_origin.x, input.logic_origin.y, input.logic_origin.z);
        entrance.output("OnTrigger", input.target,
            cooperative ? "instance:relay_activate;Trigger" : "instance:player_det;Enable", "", 0, -1);
    }
}
