namespace neurotoxin {
    enum CollisionConstants {
        VOXEL_SIZE = 128,
        VOXEL_HALF_SIZE = 64,
        CONTENTS_SOLID = 1,
        CONTENTS_SOLID_GLASS = 9,
        // OccuType.DEFAULT collision in BEE2 editoritems.py; every bit except DECORATION and OOB.
        CONTENTS_GENERATED_DEFAULT = 253,
        CONTENTS_ALL = 511,
        MINIMUM_SOLID_FACES = 4,
        MINIMUM_FACE_POINTS = 3,
        MINIMUM_SOLID_VERTICES = 4
    }

    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result;
        if (input.item.child == "timer") result.resources = {"neurotoxin:timer_case"};
        return result;
    }

    // editoritems.py::generate_collisions: neither editoritems block declares Collisions, so each
    // occupied surface voxel reserves its floor plane in the primary instance frame.
    editor::CollisionSource generated_reservations(const editor::ExportInput &in input) {
        editor::CollisionSource result;
        result.origin = input.origin;
        result.forward = input.item.pose.forward;
        result.normal = input.item.pose.normal;
        for (int row = 0; row < surface_row_count(input.item.child); ++row) {
            editor::CollisionShape plane;
            plane.minimum = editor::Vector(-VOXEL_HALF_SIZE, row * VOXEL_SIZE - VOXEL_HALF_SIZE, -VOXEL_HALF_SIZE);
            plane.maximum = editor::Vector(VOXEL_HALF_SIZE, row * VOXEL_SIZE + VOXEL_HALF_SIZE, -VOXEL_HALF_SIZE);
            plane.contents = CONTENTS_GENERATED_DEFAULT;
            plane.tag = "generated";
            result.shapes.insertLast(plane);
        }
        return result;
    }

    bool case_shape(const editor::SourceSolid &in source, editor::CollisionShape &out shape) {
        if (source.faces.length() < MINIMUM_SOLID_FACES || source.vertices.length() < MINIMUM_SOLID_VERTICES)
            return false;
        shape.minimum = shape.maximum = source.vertices[0];
        for (uint index = 1; index < source.vertices.length(); ++index) {
            const editor::Vector vertex = source.vertices[index];
            shape.minimum = editor::Vector(math::min(shape.minimum.x, vertex.x), math::min(shape.minimum.y, vertex.y),
                                           math::min(shape.minimum.z, vertex.z));
            shape.maximum = editor::Vector(math::max(shape.maximum.x, vertex.x), math::max(shape.maximum.y, vertex.y),
                                           math::max(shape.maximum.z, vertex.z));
        }
        const editor::Vector center = (shape.minimum + shape.maximum) * 0.5;
        for (uint index = 0; index < source.faces.length(); ++index) {
            const editor::SourceFace face = source.faces[index];
            if (face.points.length() < MINIMUM_FACE_POINTS) return false;
            editor::Plane plane;
            plane.normal = face.normal;
            plane.distance = face.normal.dot(face.points[0]);
            // map_collision::detail::inside keeps interior points on the positive side of each plane.
            if (plane.normal.dot(center) < plane.distance) {
                plane.normal = plane.normal * -1;
                plane.distance *= -1;
            }
            shape.planes.insertLast(plane);
        }
        shape.contents = CONTENTS_SOLID;
        shape.convex = true;
        shape.tag = "neurotoxin_timer_case_" + source.identity;
        return true;
    }

    // Mirrors the retired collision_sources::append_selected_timer_sources: the case VMF contributes
    // only SOLID world brushes, transformed like the case instance that shares the primary pose.
    string append_timer_case_collision(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        int case_index = -1;
        for (uint index = 0; index < input.templates.length(); ++index)
            if (input.templates[index].resource == "neurotoxin:timer_case") {
                if (case_index >= 0) return "Neurotoxin timer case VMF was supplied more than once.";
                case_index = int(index);
            }
        if (case_index < 0) return "Neurotoxin timer case VMF is missing.";
        const editor::SourceTemplate source = input.templates[case_index];
        if (source.collision_solids.length() != 0 || source.markers.length() != 0)
            return "Neurotoxin timer case VMF has unclassified collision sources.";
        if (source.solids.length() == 0) return "Neurotoxin timer case VMF requires solid world brushes.";
        editor::CollisionSource contribution;
        contribution.origin = input.origin;
        contribution.forward = input.item.pose.forward;
        contribution.normal = input.item.pose.normal;
        for (uint index = 0; index < source.solids.length(); ++index) {
            for (uint previous = 0; previous < index; ++previous)
                if (source.solids[previous].identity == source.solids[index].identity)
                    return "Neurotoxin timer case VMF has duplicate solid IDs.";
            editor::CollisionShape shape;
            if (!case_shape(source.solids[index], shape))
                return "Neurotoxin timer case VMF contains an unbounded solid.";
            contribution.shapes.insertLast(shape);
        }
        result.collision_sources.insertLast(contribution);
        return "";
    }

    // final_collision_service.hpp: the vent's generated packet completely covers its sources, while
    // the timer's additional case and cover brushes are complete only for SOLID and GLASS.
    void append_collision(editor::ExportPlan &inout result, const editor::ExportInput &in input) {
        result.collision_sources.insertLast(generated_reservations(input));
        if (input.item.child == "vent") {
            result.known_collision_contents = CONTENTS_ALL;
            result.known_collision_reservation_contents = CONTENTS_ALL;
            return;
        }
        result.diagnostic = append_timer_case_collision(result, input);
        result.known_collision_contents = CONTENTS_SOLID_GLASS;
        result.known_collision_reservation_contents = CONTENTS_SOLID_GLASS;
    }
}