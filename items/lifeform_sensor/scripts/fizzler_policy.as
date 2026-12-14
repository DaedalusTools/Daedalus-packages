// The sensor uses the fizzler's field, occupancy, terrain, and scene policies.
namespace fizzler {
    import editor::RelationshipPlan relationship(const editor::RelationshipInput &in) from "fizzler";
    import editor::Definition extent_definition(const editor::ItemInput &in) from "fizzler";
    import editor::RelatedPlan related_policy(const editor::ItemInput &in) from "fizzler";
    import editor::RelatedPlan extent_related_policy(const editor::ItemInput &in) from "fizzler";
    import editor::EditPlan placed(const editor::PlacementInput &in) from "fizzler";
    import editor::EditPlan restored(const editor::RelatedInput &in) from "fizzler";
    import editor::EditPlan removing(const editor::RelatedInput &in) from "fizzler";
    import editor::EditPlan changed_pose(const editor::PoseChangeInput &in) from "fizzler";
    import editor::EditPlan property_changed(const editor::PropertyInput &in) from "fizzler";
    import editor::EditPlan connection_changed(const editor::ConnectionInput &in) from "fizzler";
    import editor::EditPlan extent_changed_pose(const editor::PoseChangeInput &in) from "fizzler";
    import editor::EditPlan extent_connection_changed(const editor::ConnectionInput &in) from "fizzler";
    import editor::TerrainQueries terrain_queries(const editor::RelatedInput &in) from "fizzler";
    import editor::SurfaceWalkQueries validation_walk_queries(const editor::RelatedInput &in) from "fizzler";
    import editor::ColumnRayQueries validation_column_queries(const editor::ValidationInput &in) from "fizzler";
    import editor::ValidationPlan validation(const editor::ValidationInput &in) from "fizzler";
    import editor::SurfaceWalkQueries occupancy_walk_queries(const editor::OccupancyInput &in) from "fizzler";
    import editor::ColumnRayQueries occupancy_column_queries(const editor::OccupancyInput &in) from "fizzler";
    import editor::FieldSpans export_field_spans(const editor::OccupancyInput &in) from "fizzler";
    import editor::OccupancyPlan occupancy(const editor::OccupancyInput &in) from "fizzler";
    import editor::OccupancyPlan extent_occupancy(const editor::ItemInput &in) from "fizzler";
    import editor::GridPlan grid_placement(const editor::ItemInput &in) from "fizzler";
    import editor::GridPlan extent_grid_placement(const editor::ItemInput &in) from "fizzler";
    import editor::OccupancyPlan placement_occupancy(const editor::ItemInput &in) from "fizzler";
    import editor::SupportFaces support_faces(const editor::OccupancyInput &in) from "fizzler";
    import editor::SurfaceWalkQueries scene_walk_queries(const editor::ModelInput &in) from "fizzler";
    import editor::ColumnRayQueries scene_column_queries(const editor::ModelInput &in) from "fizzler";
    import editor::ScenePlan scene(const editor::ModelInput &in) from "fizzler";
    import editor::SurfaceWalkQueries movement_queries(const editor::MovementInput &in) from "fizzler";
    import editor::EditPlan movement(const editor::MovementInput &in) from "fizzler";
    import editor::ColumnRayQueries movement_plane_queries(const editor::MovementPlanesInput &in) from "fizzler";
    import editor::MovementPlanes movement_planes(const editor::MovementPlanesInput &in) from "fizzler";
    import editor::ExportPlan extent_export(const editor::ExportInput &in) from "fizzler";
    import editor::PointEntities extent_points(const editor::ExportInput &in) from "fizzler";
    import editor::ResourceRequests templates(const editor::ItemInput &in) from "fizzler";
    import editor::ProfileOptionQueries profile_queries(const editor::ExportInput &in) from "fizzler";
    import editor::SpatialQueries spatial_queries(const editor::ExportInput &in) from "fizzler";
    import editor::VolumeQueries volume_queries(const editor::ExportInput &in) from "fizzler";
    import editor::ExportPlan backing_surfaces(const editor::ExportInput &in) from "fizzler";
    import editor::FinalTileQueries tile_queries(const editor::ExportInput &in) from "fizzler";
    import editor::FinalTileEdits finish_tiles(const editor::FinalTileInput &in) from "fizzler";
}

// Item capabilities must be defined in their owning package module, so these adapters expose fizzler policies
// through the lifeform_sensor item namespace.
namespace lifeform_sensor {
    editor::RelationshipPlan relationship(const editor::RelationshipInput &in input) {
        editor::RelationshipPlan result = fizzler::relationship(input);
        result.valid = input.source_type == "lifeform_sensor.sensor" &&
                       input.target_type == "lifeform_sensor.extent";
        return result;
    }

    editor::Definition extent_definition(const editor::ItemInput &in input) {
        return fizzler::extent_definition(input);
    }

    editor::RelatedPlan related_policy(const editor::ItemInput &in input) {
        return fizzler::related_policy(input);
    }
    editor::RelatedPlan extent_related_policy(const editor::ItemInput &in input) {
        return fizzler::extent_related_policy(input);
    }
    editor::EditPlan placed(const editor::PlacementInput &in input) {
        return fizzler::placed(input);
    }
    editor::EditPlan restored(const editor::RelatedInput &in input) {
        return fizzler::restored(input);
    }
    editor::EditPlan removing(const editor::RelatedInput &in input) {
        return fizzler::removing(input);
    }
    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        return fizzler::changed_pose(input);
    }
    editor::EditPlan property_changed(const editor::PropertyInput &in input) {
        return fizzler::property_changed(input);
    }
    editor::EditPlan connection_changed(const editor::ConnectionInput &in input) {
        return fizzler::connection_changed(input);
    }
    editor::EditPlan extent_changed_pose(const editor::PoseChangeInput &in input) {
        return fizzler::extent_changed_pose(input);
    }
    editor::EditPlan extent_connection_changed(const editor::ConnectionInput &in input) {
        return fizzler::extent_connection_changed(input);
    }
    editor::TerrainQueries terrain_queries(const editor::RelatedInput &in input) {
        return fizzler::terrain_queries(input);
    }
    editor::SurfaceWalkQueries validation_walk_queries(const editor::RelatedInput &in input) {
        return fizzler::validation_walk_queries(input);
    }
    editor::ColumnRayQueries validation_column_queries(const editor::ValidationInput &in input) {
        return fizzler::validation_column_queries(input);
    }
    editor::ValidationPlan validation(const editor::ValidationInput &in input) {
        return fizzler::validation(input);
    }
    editor::SurfaceWalkQueries occupancy_walk_queries(const editor::OccupancyInput &in input) {
        return fizzler::occupancy_walk_queries(input);
    }
    editor::ColumnRayQueries occupancy_column_queries(const editor::OccupancyInput &in input) {
        return fizzler::occupancy_column_queries(input);
    }
    editor::FieldSpans export_field_spans(const editor::OccupancyInput &in input) {
        return fizzler::export_field_spans(input);
    }
    editor::OccupancyPlan occupancy(const editor::OccupancyInput &in input) {
        return fizzler::occupancy(input);
    }
    editor::OccupancyPlan extent_occupancy(const editor::ItemInput &in input) {
        return fizzler::extent_occupancy(input);
    }
    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        return fizzler::grid_placement(input);
    }
    editor::GridPlan extent_grid_placement(const editor::ItemInput &in input) {
        return fizzler::extent_grid_placement(input);
    }
    editor::OccupancyPlan placement_occupancy(const editor::ItemInput &in input) {
        return fizzler::placement_occupancy(input);
    }
    editor::SupportFaces support_faces(const editor::OccupancyInput &in input) {
        return fizzler::support_faces(input);
    }
    editor::SurfaceWalkQueries scene_walk_queries(const editor::ModelInput &in input) {
        return fizzler::scene_walk_queries(input);
    }
    editor::ColumnRayQueries scene_column_queries(const editor::ModelInput &in input) {
        return fizzler::scene_column_queries(input);
    }
    editor::ScenePlan scene(const editor::ModelInput &in input) {
        return fizzler::scene(input);
    }
    editor::SurfaceWalkQueries movement_queries(const editor::MovementInput &in input) {
        return fizzler::movement_queries(input);
    }
    editor::EditPlan movement(const editor::MovementInput &in input) {
        return fizzler::movement(input);
    }
    editor::ColumnRayQueries movement_plane_queries(const editor::MovementPlanesInput &in input) {
        return fizzler::movement_plane_queries(input);
    }
    editor::MovementPlanes movement_planes(const editor::MovementPlanesInput &in input) {
        return fizzler::movement_planes(input);
    }
    editor::ExportPlan extent_export(const editor::ExportInput &in input) {
        return fizzler::extent_export(input);
    }
    editor::PointEntities extent_points(const editor::ExportInput &in input) {
        return fizzler::extent_points(input);
    }
    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        return fizzler::templates(input);
    }
    editor::ProfileOptionQueries profile_queries(const editor::ExportInput &in input) {
        return fizzler::profile_queries(input);
    }
    editor::SpatialQueries spatial_queries(const editor::ExportInput &in input) {
        editor::SpatialQueries result;
        result.item_types = {"logic.fizz_out_relay"};
        return result;
    }
    editor::VolumeQueries volume_queries(const editor::ExportInput &in input) {
        return fizzler::volume_queries(input);
    }
    editor::FinalTileQueries tile_queries(const editor::ExportInput &in input) {
        return fizzler::tile_queries(input);
    }
    editor::FinalTileEdits finish_tiles(const editor::FinalTileInput &in input) {
        return fizzler::finish_tiles(input);
    }
}
