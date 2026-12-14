namespace math {
    import editor::Vector rotate_local(const editor::Vector &in local, const editor::Vector &in forward,
                                       const editor::Vector &in normal) from "math";
    import double vector_length(const editor::Vector &in value) from "math";
    import double horizontal_length(const editor::Vector &in value) from "math";
    import double degrees_per_radian() from "math";
    import float min(float first, float second) from "math";
    import float max(float first, float second) from "math";
}

namespace faith_plate {

    enum FlightDimensions { GRAVITY = 600 }
    editor::Vector phase(const editor::Pose &in pose) {
        return editor::Vector(pose.phase_x * .25, pose.phase_y * .25, pose.phase_z * .25);
    }
    editor::Vector surface(const editor::Item &in item) {
        return item.pose.cell + editor::Vector(.5, .5, .5) - item.pose.normal * .5;
    }
    editor::Vector position(const editor::Item &in item) { return surface(item) + phase(item.pose); }
    bool is_target(const editor::Item &in item) { return item.child == "target"; }
    bool aligned(const editor::Item &in item) { return item.property("VerticalAlignment", "0") != "0"; }
    float height(const editor::Item &in item) { return float(parseFloat(item.saved("CatapultHeight", "3"))); }
    bool coincident(const editor::Vector &in delta) {
        return abs(delta.x) <= .01f && abs(delta.y) <= .01f && abs(delta.z) <= .01f;
    }
    bool projection_aligned(const editor::Item &in self, const editor::Item &in other) {
        editor::Vector delta = other.pose.cell - self.pose.cell;
        return delta == self.pose.normal * delta.dot(self.pose.normal) &&
               delta.dot(self.pose.normal) >= 0 &&
               other.pose.normal == self.pose.normal * -1;
    }
    float clamp_height(const editor::Vector &in delta, float requested, bool alignment, int normal_z) {
        float rise = float(delta.z);
        if (alignment && normal_z != 1)
            return -rise + math::max(0.0f, requested + rise);
        float minimum = alignment ? 0.0f : rise > 0 ? rise : rise == 0 ? .5f : 0.0f;
        return math::max(requested, minimum);
    }
    float speed(const editor::Vector &in delta, float launch_height, bool alignment, int normal_z,
                bool physics = false) {
        float rise = float(delta.z) + (physics ? -.25f : 0.0f);
        if (alignment) {
            double argument = math::max(0.0f, launch_height + (normal_z != 1 ? rise : 0.0f));
            return float(sqrt(argument * editor::CELL_SIZE / (physics ? GRAVITY : GRAVITY / 2)) * GRAVITY);
        }
        float minimum = rise > 0 ? rise : rise == 0 ? .5f : 0.0f;
        double apex = math::max(launch_height, minimum) * editor::CELL_SIZE;
        double duration = sqrt((apex - rise * editor::CELL_SIZE) * 2 / GRAVITY) + sqrt(apex * 2 / GRAVITY);
        return float(math::vector_length(editor::Vector(delta.x, delta.y, rise)) * editor::CELL_SIZE / duration);
    }
    editor::Vector control(const editor::Item &in plate, const editor::Item &in target, bool alignment) {
        editor::Vector start = position(plate), delta = position(target) - start;
        if (alignment) return start + plate.pose.normal * height(plate);
        if (coincident(delta)) return start;
        float duration = float(math::vector_length(delta * editor::CELL_SIZE)) /
                         float(parseFloat(plate.property("CatapultSpeed", "500")));
        return start + delta * .5 + editor::Vector(0, 0, duration * duration * GRAVITY / (8 * editor::CELL_SIZE));
    }
    float dragged_height(const editor::Item &in plate, const editor::Item &in target,
                         const editor::Vector &in dragged) {
        editor::Vector start = position(plate), delta = position(target) - start;
        if (aligned(plate)) return float((dragged.z - start.z) * plate.pose.normal.z);
        float distance = float(math::horizontal_length(delta));
        float four_rise = float(dragged.z - start.z) * 4;
        float linear = (four_rise - float(delta.z)) / distance;
        float quadratic = (float(delta.z) * 2 - four_rise) / (distance * distance);
        float x = math::max(0.0f, math::min(distance, -linear / (quadratic * 2)));
        return (x * quadratic + linear) * x;
    }
    void update_height(editor::EditPlan &inout result, const editor::Item &in plate,
                       const editor::Item &in target, float requested) {
        editor::Vector delta = position(target) - position(plate);
        if (coincident(delta)) return;
        float accepted = clamp_height(delta, requested, aligned(plate), int(plate.pose.normal.z));
        result.state(plate.identity, "CatapultHeight", "" + accepted);
        result.property(plate.identity, "CatapultSpeed",
                        "" + speed(delta, accepted, aligned(plate), int(plate.pose.normal.z)), false);
    }
}
