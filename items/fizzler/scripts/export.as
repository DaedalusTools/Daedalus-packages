namespace fizzler {
    bool option(const editor::ExportInput &in input, const string &in name) {
        for (uint index = 0; index < input.options.length(); ++index)
            if (input.options[index].name == name) return input.options[index].value == "1";
        return false;
    }
    bool deadly(const editor::ExportInput &in input) { return input.item.property("HazardType") == "laserfield"; }
    bool starts_enabled(const editor::ExportInput &in input) { return input.item.property("StartEnabled") == "1"; }
    string counter_target(const editor::ExportInput &in input) { return "@daedalus_clean_fizzler_and_" + input.target; }
    string blackening_evidence() { return "Saved VALVE_FIZZLER:blackentiles=1 requires source _edit_border_tiles quarter-tile blackening."; }

    editor::ResourceRequests templates(const editor::ItemInput &in input) {
        editor::ResourceRequests result; result.resources = {"fizzler:collision"}; return result;
    }
    editor::ProfileOptionQueries profile_queries(const editor::ExportInput &in input) {
        editor::ProfileOptionQueries result; result.keys = {"VALVE_TEST_ELEM:extendgoobarrier"}; return result;
    }
    editor::SpatialQueries spatial_queries(const editor::ExportInput &in input) {
        editor::SpatialQueries result; result.field_spans = result.logic_origin = true; return result;
    }
    editor::VolumeQueries volume_queries(const editor::ExportInput &in input) {
        editor::VolumeQueries result;
        if (option(input, "VALVE_TEST_ELEM:extendgoobarrier"))
            for (uint index = 0; index < input.field_spans.length(); ++index)
                if (input.field_spans[index].up.z == 1) {
                    editor::VolumeRunQuery query;
                    query.medium = "goo";
                    query.classification = "top";
                    query.minimum = input.field_spans[index].minimum;
                    query.maximum = input.field_spans[index].maximum;
                    // precomp/fizzler.py::generate_fizzlers: sample the row below the field.
                    query.sample_offset = editor::Vector(0, 0, -128);
                    result.volume_runs.insertLast(query);
                }
        return result;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        if (input.field_spans.length() == 0) result.diagnostic = "Fizzler requires resolved mounting spans.";
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] != "CONNECTION_STANDARD")
                result.diagnostic = "Fizzler requires standard signal inputs.";
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_BARRIER_ANCHOR_TO_EXTENT")
                result.diagnostic = "Fizzler has no output signal.";
        for (uint index = 0; index < input.volume_runs.length(); ++index)
            if (!input.volume_runs[index].resolved) result.diagnostic = "Fizzler requires resolved emitted goo-top classification.";
        if (result.diagnostic != "") return result;
        append_backing(result, input);
        append_collisions(result, input);
        if (!deadly(input) && option(input, "blackentiles"))
            result.required_evidence.insertLast(blackening_evidence());
        if (input.incoming_channels.length() != 0 && !input.has_routed_endpoints)
            result.required_evidence.insertLast("Clean fizzler input connections require shared antline/indicator routing.");
        return result;
    }

    EntityDraft@ entity(EntityBuilder@ builder, const string &in classname, const string &in target,
                        const editor::Vector &in origin) {
        return builder.create(classname, target, origin.x, origin.y, origin.z);
    }
    void transitions(EntityDraft@ counter, const string &in event, const string &in target, bool enabled) {
        counter.output(event, target + "-brush", enabled ? "Enable" : "Disable", "", 0, -1);
        if (enabled) counter.output(event, target + "-brush", "Activate", "", 0, -1);
        counter.output(event, target + "-mdl", "SetAnimation", enabled ? "open" : "close", 0, -1);
        if (!enabled) counter.output(event, target + "-mdl", "Deactivate", "", 0, -1);
    }
    void signal_transition(SignalBuilder@ builder, const string &in target, bool active, bool enabled) {
        builder.bind_input("CONNECTION_STANDARD", active, target + "-brush", enabled ? "Enable" : "Disable");
        if (enabled) builder.bind_input("CONNECTION_STANDARD", active, target + "-brush", "Activate");
        builder.bind_input("CONNECTION_STANDARD", active, target + "-mdl", "SetAnimation", enabled ? "open" : "close");
        if (!enabled) builder.bind_input("CONNECTION_STANDARD", active, target + "-mdl", "Deactivate");
    }
    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (input.incoming_channels.length() > 1) {
            builder.bind_input("CONNECTION_STANDARD", true, counter_target(input), "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, counter_target(input), "Subtract", "1");
        } else {
            signal_transition(builder, input.target, true, !starts_enabled(input));
            signal_transition(builder, input.target, false, starts_enabled(input));
        }
    }
    void cleanser_keys(EntityDraft@ cleanser, bool visible, bool scanline, bool enabled) {
        cleanser.keyvalue("spawnflags", "9");
        cleanser.keyvalue("visible", visible ? "1" : "0");
        cleanser.keyvalue("usescanline", scanline ? "1" : "0");
        cleanser.keyvalue("StartDisabled", enabled ? "0" : "1");
        cleanser.keyvalue("filtername", "@can_fizzle");
    }
    void flinch(EntityBuilder@ builder, const editor::ExportInput &in input, const editor::FieldSpan &in span) {
        editor::Vector perpendicular = normal(span);
        if (perpendicular.z != 0) return;
        // precomp/fizzler.py::gen_flinch_trigs: two four-unit slabs toggle with the hurt field.
        for (int sign = -1; sign <= 1; sign += 2) {
            EntityDraft@ trigger = entity(builder, "trigger_catapult", input.target + "-brush", midpoint(span));
            trigger.keyvalue("spawnflags", "1"); trigger.keyvalue("physicsSpeed", "0"); trigger.keyvalue("playerSpeed", "96");
            trigger.keyvalue("launchDirection", perpendicular.x != 0 ? (sign > 0 ? "0 0 0" : "0 180 0") :
                                                                       (sign > 0 ? "0 90 0" : "0 270 0"));
            trigger.keyvalue("startDisabled", starts_enabled(input) ? "0" : "1");
            box(trigger, midpoint(span) + perpendicular * (sign * 2),
                math::absolute(forward(span)) * length(span) + math::absolute(span.up) * 128 + perpendicular * 4, resource::material_name("tool_materials:trigger"));
            trigger.output("OnCatapulted", "_fizz_flinch_hurt", "Hurt", "", 0, -1);
        }
        EntityDraft@ hurt = builder.shared("flinch-hurt", "point_hurt", "_fizz_flinch_hurt",
                                           input.logic_origin.x, input.logic_origin.y, input.logic_origin.z);
        hurt.keyvalue("Damage", "10"); hurt.keyvalue("DamageType", "3080");
        hurt.keyvalue("DamageTarget", "!activator"); hurt.keyvalue("DamageRadius", "1");
    }
    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        bool is_deadly = deadly(input), enabled = starts_enabled(input);
        bool is_static = input.incoming_channels.length() == 0 && enabled;
        string model = "fizzler:" + (is_deadly ? "laserfield_model" : "fizzler_model") + (is_static ? "_static" : "");
        EntityDraft@ merged_visible;
        EntityDraft@ merged_hurt;
        if (is_deadly) {
            @merged_visible = entity(builder, "func_brush", input.target + "-brush", midpoint(input.field_spans[0]));
            merged_visible.keyvalue("spawnflags", "1"); merged_visible.keyvalue("renderfx", "14");
            merged_visible.keyvalue("StartDisabled", enabled ? "0" : "1"); merged_visible.keyvalue("Solidity", "1");
            @merged_hurt = entity(builder, "trigger_hurt", input.target + "-brush", midpoint(input.field_spans[0]));
            merged_hurt.keyvalue("damagetype", "256"); merged_hurt.keyvalue("damage", "500"); merged_hurt.keyvalue("damagecap", "500");
            merged_hurt.keyvalue("damagemodel", "0"); merged_hurt.keyvalue("nodmgforce", "1"); merged_hurt.keyvalue("spawnflags", "1");
            merged_hurt.keyvalue("StartDisabled", enabled ? "0" : "1");
        }
        uint goo_index = 0;
        for (uint index = 0; index < input.field_spans.length(); ++index) {
            editor::FieldSpan span = input.field_spans[index];
            if (is_deadly) {
                field_brushes(merged_visible, span, true, false);
                field_brushes(merged_hurt, span, true, true);
                if (option(input, "flinchback")) flinch(builder, input, span);
            } else {
                EntityDraft@ cleanser = entity(builder, "trigger_portal_cleanser", input.target + "-brush", midpoint(span));
                cleanser_keys(cleanser, true, normal(span).z == 0, enabled);
                field_brushes(cleanser, span, false, false);
            }
            if (option(input, "VALVE_TEST_ELEM:extendgoobarrier") && span.up.z == 1) {
                editor::VolumeRunFact fact = input.volume_runs[goo_index++];
                for (uint run = 0; run < fact.runs.length(); ++run) {
                    if (is_deadly) goo_brush(merged_hurt, fact.runs[run], span.up, true);
                    else {
                        editor::Vector origin = (fact.runs[run].minimum + fact.runs[run].maximum) * 0.5 + span.up * -104;
                        EntityDraft@ invisible = entity(builder, "trigger_portal_cleanser", input.target + "-brush", origin);
                        cleanser_keys(invisible, false, false, enabled);
                        goo_brush(invisible, fact.runs[run], span.up, false);
                    }
                }
            }
            for (int endpoint = 0; endpoint < 2; ++endpoint) {
                editor::Vector position = endpoint == 0 ? span.minimum : span.maximum;
                editor::Vector mounting = forward(span) * (endpoint == 0 ? 1 : -1);
                editor::Vector facing = span.up.cross(mounting);
                InstanceDraft@ emitter = builder.instance(model, input.target, position.x, position.y, position.z);
                emitter.orientation(int(facing.x), int(facing.y), int(facing.z), int(mounting.x), int(mounting.y), int(mounting.z));
                if (!is_static) emitter.fixup("$anim", enabled ? "idle" : "closeIdle");
            }
        }
        if (!is_deadly) {
            EntityDraft@ filter = builder.shared("can-fizzle-filter", "filter_activator_context", "@can_fizzle",
                                                  input.logic_origin.x, input.logic_origin.y, input.logic_origin.z);
            filter.keyvalue("Negated", "1"); filter.keyvalue("responsecontext", "nofizzle");
        }
        if (input.incoming_channels.length() > 1) {
            EntityDraft@ counter = entity(builder, "math_counter", counter_target(input), midpoint(input.field_spans[0]));
            counter.keyvalue("min", "0"); counter.keyvalue("max", "" + input.incoming_channels.length());
            counter.keyvalue("startvalue", "0"); counter.keyvalue("StartDisabled", "0");
            transitions(counter, "OnHitMax", input.target, !enabled);
            transitions(counter, "OnChangedFromMax", input.target, enabled);
        }
    }
}
