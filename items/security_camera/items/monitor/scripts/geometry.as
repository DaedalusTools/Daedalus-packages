namespace security_camera_monitor {
    editor::Vector frame_world(const editor::Pose &in pose, const editor::Vector &in origin,
                               const editor::Vector &in local) {
        return origin + pose.forward * local.x + pose.normal.cross(pose.forward) * local.y +
            pose.normal * local.z;
    }

    editor::SurfacePatch cover_patch(const editor::Pose &in pose, const editor::Vector &in origin,
                                    double first_x, double last_x, double first_y, double last_y) {
        editor::Vector first = frame_world(pose, origin, editor::Vector(first_x, first_y, -64));
        editor::Vector last = frame_world(pose, origin, editor::Vector(last_x, last_y, -64));
        editor::SurfacePatch result;
        result.minimum = editor::Vector(first.x < last.x ? first.x : last.x,
            first.y < last.y ? first.y : last.y, first.z < last.z ? first.z : last.z);
        result.maximum = editor::Vector(first.x > last.x ? first.x : last.x,
            first.y > last.y ? first.y : last.y, first.z > last.z ? first.z : last.z);
        result.normal = pose.normal;
        return result;
    }

    editor::SurfacePatch cover_region(const editor::ExportInput &in input,
                                     double first_x, double last_x, double first_y, double last_y) {
        return cover_patch(input.item.pose, input.origin, first_x, last_x, first_y, last_y);
    }
}
