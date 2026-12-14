import string style_at(double, double, double) from "clean";

namespace cube_package {
    editor::RelationshipPlan relationship(const editor::RelationshipInput &in input) {
        editor::RelationshipPlan plan;
        plan.maximum_outgoing = plan.maximum_incoming = 1;
        plan.valid = (input.source_type == "cube.dropper" && input.target_type != "cube.dropper") ||
                     (input.target_type == "cube.dropper" && input.source_type != "cube.dropper");
        return plan;
    }
    string appearance_at(double world_x, double world_y, double world_z) {
        return style_at(world_x, world_y, world_z);
    }

}
