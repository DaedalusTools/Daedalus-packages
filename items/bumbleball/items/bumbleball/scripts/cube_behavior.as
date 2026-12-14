namespace cube_package {
    import editor::Item fixed_variant(const editor::Item &in, const string &in) from "cube";
    import editor::EditPlan public_plan(const editor::EditPlan &in, const editor::Item &in) from "cube";
    import editor::BooleanResult enabled(const editor::ItemInput &in) from "cube";
    import editor::EditPlan set_enabled(const editor::EnablementInput &in) from "cube";
    import editor::RelationshipPlan relationship(const editor::RelationshipInput &in) from "cube";
    import editor::EditPlan placed(const editor::PlacementInput &in) from "cube";
    import editor::EditPlan restored(const editor::RelatedInput &in) from "cube";
    import editor::EditPlan removing(const editor::RelatedInput &in) from "cube";
    import editor::EditPlan changed_pose(const editor::PoseChangeInput &in) from "cube";
    import editor::TraceRequest placement_trace(const editor::TraceInput &in) from "cube";
    import editor::ContinuationPlan continuation(const editor::RelatedInput &in) from "cube";
    import editor::ProbePlan obstruction_queries(const editor::ProbeInput &in) from "cube";
    import editor::EditPlan refresh(const editor::RefreshInput &in) from "cube";
    import editor::GridPlan grid_placement(const editor::ItemInput &in) from "cube";
    import editor::FeaturePlan features(const editor::ItemInput &in) from "cube";
}
namespace cube {
    import editor::ScenePlan scene(const editor::ModelInput &in) from "cube";
    import editor::AnimationPlan animation(const editor::AnimationInput &in) from "cube";
    import editor::BooleanResult animation_completed(const editor::AnimationCompletion &in) from "cube";
    import editor::HandlePlan handles(const editor::HandleInput &in) from "cube";
    import editor::ValidationPlan validate(const editor::ValidationInput &in) from "cube";
    import editor::OccupancyPlan occupancy(const editor::ItemInput &in) from "cube";
    import editor::ExportPlan export_plan(const editor::ExportInput &in) from "cube";
    import editor::PointEntities standalone_plan(const editor::ExportInput &in) from "cube";
}

namespace bumbleball {
    editor::Item as_cube(const editor::Item &in item) {
        return cube_package::fixed_variant(item, "sphere");
    }
    editor::BooleanResult enabled(const editor::ItemInput &in input) {
        return cube_package::enabled(input);
    }
    editor::EditPlan set_enabled(const editor::EnablementInput &in input) {
        return cube_package::set_enabled(input);
    }
    editor::RelationshipPlan relationship(const editor::RelationshipInput &in input) {
        editor::RelationshipPlan result = cube_package::relationship(input);
        result.valid = (input.source_type == "bumbleball.bumbleball" && input.target_type == "cube.dropper") ||
                       (input.source_type == "cube.dropper" && input.target_type == "bumbleball.bumbleball");
        return result;
    }
    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::PlacementInput request = input; request.item = as_cube(input.item);
        return cube_package::public_plan(cube_package::placed(request), input.item);
    }
    editor::EditPlan restored(const editor::RelatedInput &in input) {
        editor::RelatedInput request = input; request.item = as_cube(input.item);
        return cube_package::public_plan(cube_package::restored(request), input.item);
    }
    editor::EditPlan removing(const editor::RelatedInput &in input) {
        editor::RelatedInput request = input; request.item = as_cube(input.item);
        return cube_package::public_plan(cube_package::removing(request), input.item);
    }
    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        editor::PoseChangeInput request = input; request.item = as_cube(input.item);
        return cube_package::public_plan(cube_package::changed_pose(request), input.item);
    }
    editor::TraceRequest placement_trace(const editor::TraceInput &in input) {
        editor::TraceInput request = input; request.item = as_cube(input.item);
        return cube_package::placement_trace(request);
    }
    editor::ContinuationPlan continuation(const editor::RelatedInput &in input) {
        return cube_package::continuation(input);
    }
    editor::ProbePlan obstruction_queries(const editor::ProbeInput &in input) {
        editor::ProbeInput request = input; request.item = as_cube(input.item);
        return cube_package::obstruction_queries(request);
    }
    editor::EditPlan refresh(const editor::RefreshInput &in input) {
        return cube_package::refresh(input);
    }
    editor::GridPlan grid_placement(const editor::ItemInput &in input) {
        return cube_package::grid_placement(input);
    }
    editor::ScenePlan scene(const editor::ModelInput &in input) {
        editor::ModelInput request = input; request.item = as_cube(input.item);
        return cube::scene(request);
    }
    editor::AnimationPlan animation(const editor::AnimationInput &in input) {
        return cube::animation(input);
    }
    editor::BooleanResult animation_completed(const editor::AnimationCompletion &in input) {
        return cube::animation_completed(input);
    }
    editor::HandlePlan handles(const editor::HandleInput &in input) {
        editor::HandleInput request = input; request.item = as_cube(input.item);
        return cube::handles(request);
    }
    editor::ValidationPlan validate(const editor::ValidationInput &in input) {
        return cube::validate(input);
    }
    editor::OccupancyPlan occupancy(const editor::ItemInput &in input) {
        editor::ItemInput request = input; request.item = as_cube(input.item);
        return cube::occupancy(request);
    }
    editor::FeaturePlan features(const editor::ItemInput &in input) {
        editor::ItemInput request = input; request.item = as_cube(input.item);
        return cube_package::features(request);
    }
    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportInput request = input; request.item = as_cube(input.item);
        editor::ExportPlan result = cube::export_plan(request);
        // bumbleball/items/bumbleball/editoritems.txt and editoritems.py::generate_collisions.
        editor::CollisionSource reservation;
        reservation.origin = input.origin;
        reservation.forward = input.item.pose.forward;
        reservation.normal = input.item.pose.normal;
        for (int x = 1; x <= 2; ++x)
            for (int y = 1; y <= 2; ++y)
                for (int z = 0; z <= 1; ++z) {
                    editor::CollisionShape shape;
                    editor::Vector center = editor::Vector(x, y, z) * 32 - editor::Vector(48, 48, 48);
                    shape.minimum = center - editor::Vector(16, 16, 16);
                    shape.maximum = center + editor::Vector(16, 16, 16);
                    shape.contents = 65;
                    shape.tag = "generated";
                    reservation.shapes.insertLast(shape);
                }
        result.collision_sources.insertLast(reservation);
        return result;
    }
    editor::PointEntities export_points(const editor::ExportInput &in input) {
        editor::ExportInput request = input; request.item = as_cube(input.item);
        return cube::standalone_plan(request);
    }
}
