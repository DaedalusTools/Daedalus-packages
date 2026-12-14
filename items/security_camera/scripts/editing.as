namespace security_camera {
    string aim_target_relationship() { return "camera.aim_target"; }
    string camera_type() { return "security_camera.camera"; }
    string target_type() { return "security_camera.aim_target"; }

    editor::RelationshipPlan relationship(const editor::RelationshipInput &in input) {
        editor::RelationshipPlan result;
        result.valid = input.source_type == camera_type() && input.target_type == target_type();
        result.owns_target = true;
        result.maximum_outgoing = 1;
        result.maximum_incoming = 1;
        return result;
    }

    editor::RelatedPlan related_policy(const editor::ItemInput &in input) {
        editor::RelatedPlan result;
        result.single_partner = true;
        result.owner = input.item.child == "aim_target";
        return result;
    }

    editor::EditPlan placed(const editor::PlacementInput &in input) {
        editor::EditPlan result;
        if (input.item.child != "camera" || input.partner.identity != 0)
            return result;
        result.create(-1, "aim_target", input.item.pose);
        result.connect(input.item.identity, -1, aim_target_relationship());
        return result;
    }

    editor::EditPlan restored(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        if (input.item.child != "camera")
            return result;
        if (input.partner.identity == 0) {
            result.create(-1, "aim_target", input.item.pose);
            result.connect(input.item.identity, -1, aim_target_relationship());
        } else if (input.partner.type != target_type()) {
            result.diagnostic = "Security camera restoration requires its camera-owned aim target.";
        }
        return result;
    }

    editor::EditPlan removing(const editor::RelatedInput &in input) {
        editor::EditPlan result;
        if (input.partner.identity != 0)
            result.remove(input.partner.identity);
        return result;
    }

    editor::EditPlan property_changed(const editor::PropertyInput &in input) {
        return editor::EditPlan();
    }

    editor::EditPlan changed_pose(const editor::PoseChangeInput &in input) {
        return editor::EditPlan();
    }

    editor::ContinuationPlan continuation(const editor::RelatedInput &in input) {
        editor::ContinuationPlan result;
        if (input.item.child != "camera" || input.partner.identity == 0)
            return result;
        result.continues = true;
        result.partner = input.partner.identity;
        result.target_prompt = "Place the camera aim target.";
        return result;
    }
}
