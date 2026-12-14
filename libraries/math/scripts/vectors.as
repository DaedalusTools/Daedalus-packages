namespace math {
    double pi() { return 3.14159265358979323846; }

    double radians_per_degree() {
        return pi() / 180.0;
    }

    double degrees_per_radian() {
        return 180.0 / pi();
    }

    editor::Vector rotate_local(const editor::Vector &in local, const editor::Vector &in forward,
                                const editor::Vector &in normal) {
        return forward * local.x + normal.cross(forward) * local.y + normal * local.z;
    }

    editor::Vector rotate_local(const editor::Vector &in local, const editor::Pose &in pose) {
        return rotate_local(local, pose.forward, pose.normal);
    }

    double vector_length(const editor::Vector &in value) {
        return sqrt(value.dot(value));
    }

    double horizontal_length(const editor::Vector &in value) {
        return sqrt(value.x * value.x + value.y * value.y);
    }

    int min(int first, int second) { return first < second ? first : second; }
    double min(double first, double second) { return first < second ? first : second; }
    float min(float first, float second) { return first < second ? first : second; }
    double max(double first, double second) { return first > second ? first : second; }
    float max(float first, float second) { return first > second ? first : second; }

    editor::Vector absolute(const editor::Vector &in value) {
        return editor::Vector(abs(value.x), abs(value.y), abs(value.z));
    }

    editor::Vector minimum(const editor::Vector &in first, const editor::Vector &in second) {
        return editor::Vector(min(first.x, second.x), min(first.y, second.y), min(first.z, second.z));
    }

    editor::Vector maximum(const editor::Vector &in first, const editor::Vector &in second) {
        return editor::Vector(max(first.x, second.x), max(first.y, second.y), max(first.z, second.z));
    }

    double component(const editor::Vector &in value, int axis) {
        return axis == 0 ? value.x : axis == 1 ? value.y : value.z;
    }

    void set_component(editor::Vector &inout value, int axis, double coordinate) {
        if (axis == 0) value.x = coordinate;
        else if (axis == 1) value.y = coordinate;
        else value.z = coordinate;
    }

    editor::Vector frame_angles(const editor::Vector &in forward, const editor::Vector &in normal) {
        editor::Vector left = normal.cross(forward);
        double horizontal = horizontal_length(forward);
        double degrees_per_radian_factor = degrees_per_radian();
        return editor::Vector(atan2(-forward.z, horizontal) * degrees_per_radian_factor,
            (horizontal <= 0.001 ? atan2(-left.x, left.y) : atan2(forward.y, forward.x)) *
                degrees_per_radian_factor,
            horizontal <= 0.001 ? 0 : atan2(left.z, left.y * forward.x - left.x * forward.y) *
                degrees_per_radian_factor);
    }
}
