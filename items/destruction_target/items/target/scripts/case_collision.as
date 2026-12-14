namespace destruction_target {
    enum CollisionConstants {
        SOLID_CONTENTS = 1
    }

    void append_case_shape(editor::CollisionSource &inout source,
                           const editor::Vector &in minimum,
                           const editor::Vector &in maximum,
                           const array<editor::Plane> &in planes,
                           const string &in tag) {
        editor::CollisionShape shape;
        shape.minimum = minimum;
        shape.maximum = maximum;
        shape.contents = SOLID_CONTENTS;
        shape.convex = true;
        for (uint index = 0; index < planes.length(); ++index)
            shape.planes.insertLast(planes[index]);
        shape.tag = tag;
        source.shapes.insertLast(shape);
    }

    // These convex planes mirror the authored Clean case VMFs and preserve their bevels.
    void append_single_case_shapes(editor::CollisionSource &inout source) {
        array<editor::Plane> planes_0;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -32;
            planes_0.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -32;
            planes_0.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = 32;
            planes_0.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-0.707106781186547, 0.707106781186547, 0);
            plane.distance = 22.6274169979695;
            planes_0.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -68;
            planes_0.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-68, -36, -32), editor::Vector(-64, -32, 32), planes_0, "destruction_target_single_case_2");
        array<editor::Plane> planes_1;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -32.5;
            planes_1.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -32;
            planes_1.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -72;
            planes_1.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 68;
            planes_1.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -32;
            planes_1.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -32;
            planes_1.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-72, -32, -32), editor::Vector(-68, 32, 32.5), planes_1, "destruction_target_single_case_3");
        array<editor::Plane> planes_2;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -32;
            planes_2.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -32;
            planes_2.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = 32;
            planes_2.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-0.707106781186547, 0, -0.707106781186547);
            plane.distance = 22.6274169979695;
            planes_2.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -68;
            planes_2.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-68, -32, 32), editor::Vector(-64, 32, 36), planes_2, "destruction_target_single_case_4");
        array<editor::Plane> planes_3;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -32;
            planes_3.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -32;
            planes_3.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = 32;
            planes_3.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-0.707106781186547, -0.707106781186547, 0);
            plane.distance = 22.6274169979695;
            planes_3.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -68;
            planes_3.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-68, 32, -32), editor::Vector(-64, 36, 32), planes_3, "destruction_target_single_case_5");
        array<editor::Plane> planes_4;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -32;
            planes_4.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -32;
            planes_4.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = 32;
            planes_4.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-0.707106781186547, 0, 0.707106781186547);
            plane.distance = 22.6274169979695;
            planes_4.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -68;
            planes_4.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-68, -32, -36), editor::Vector(-64, 32, -32), planes_4, "destruction_target_single_case_6");
    }

    void append_multi_case_shapes(editor::CollisionSource &inout source) {
        array<editor::Plane> planes_0;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -0.707106781186547, -0.707106781186547);
            plane.distance = 0;
            planes_0.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0.707106781186547, -0.707106781186547);
            plane.distance = 0;
            planes_0.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = 32;
            planes_0.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-0.707106781186547, 0, 0.707106781186547);
            plane.distance = 22.6274169979695;
            planes_0.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -72;
            planes_0.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-72, -40, -40), editor::Vector(-64, 40, -32), planes_0, "destruction_target_multi_case_2");
        array<editor::Plane> planes_1;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -0.707106781186547, 0.707106781186547);
            plane.distance = 0;
            planes_1.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -0.707106781186547, -0.707106781186547);
            plane.distance = 0;
            planes_1.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = 32;
            planes_1.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-0.707106781186547, 0.707106781186547, 0);
            plane.distance = 22.6274169979695;
            planes_1.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -72;
            planes_1.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-72, -40, -40), editor::Vector(-64, -32, 40), planes_1, "destruction_target_multi_case_3");
        array<editor::Plane> planes_2;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0.707106781186547, 0.707106781186547);
            plane.distance = 0;
            planes_2.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0.707106781186547, -0.707106781186547);
            plane.distance = 0;
            planes_2.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = 32;
            planes_2.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-0.707106781186547, -0.707106781186547, 0);
            plane.distance = 22.6274169979695;
            planes_2.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -72;
            planes_2.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-72, 32, -40), editor::Vector(-64, 40, 40), planes_2, "destruction_target_multi_case_4");
        array<editor::Plane> planes_3;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -0.707106781186547, 0.707106781186547);
            plane.distance = 0;
            planes_3.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0.707106781186547, 0.707106781186547);
            plane.distance = 0;
            planes_3.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = 32;
            planes_3.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-0.707106781186547, 0, -0.707106781186547);
            plane.distance = 22.6274169979695;
            planes_3.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -72;
            planes_3.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-72, -40, 32), editor::Vector(-64, 40, 40), planes_3, "destruction_target_multi_case_5");
        array<editor::Plane> planes_4;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -160;
            planes_4.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 68;
            planes_4.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -60;
            planes_4.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = 56;
            planes_4.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -56;
            planes_4.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -56;
            planes_4.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-160, -56, -60), editor::Vector(-68, 56, -56), planes_4, "destruction_target_multi_case_6");
        array<editor::Plane> planes_5;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -128;
            planes_5.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 68;
            planes_5.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = 56;
            planes_5.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -60;
            planes_5.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -56;
            planes_5.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -56;
            planes_5.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-128, -60, -56), editor::Vector(-68, -56, 56), planes_5, "destruction_target_multi_case_16");
        array<editor::Plane> planes_6;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -160;
            planes_6.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 68;
            planes_6.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = 56;
            planes_6.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -60;
            planes_6.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -56;
            planes_6.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -56;
            planes_6.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-160, -56, 56), editor::Vector(-68, 56, 60), planes_6, "destruction_target_multi_case_28");
        array<editor::Plane> planes_7;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -128;
            planes_7.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 68;
            planes_7.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -60;
            planes_7.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = 56;
            planes_7.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -56;
            planes_7.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -56;
            planes_7.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-128, 56, -56), editor::Vector(-68, 60, 56), planes_7, "destruction_target_multi_case_29");
        array<editor::Plane> planes_8;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -176;
            planes_8.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 128;
            planes_8.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -56;
            planes_8.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = 40;
            planes_8.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = 40;
            planes_8.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -56;
            planes_8.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-176, -56, -56), editor::Vector(-128, -40, -40), planes_8, "destruction_target_multi_case_8");
        array<editor::Plane> planes_9;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -176;
            planes_9.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 128;
            planes_9.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -40;
            planes_9.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -40;
            planes_9.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = 48;
            planes_9.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -56;
            planes_9.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-176, -56, -40), editor::Vector(-128, -48, 40), planes_9, "destruction_target_multi_case_9");
        array<editor::Plane> planes_10;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -160;
            planes_10.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 128;
            planes_10.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -56;
            planes_10.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -56;
            planes_10.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = 32;
            planes_10.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -40;
            planes_10.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-160, -40, -56), editor::Vector(-128, -32, 56), planes_10, "destruction_target_multi_case_10");
        array<editor::Plane> planes_11;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -176;
            planes_11.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 128;
            planes_11.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -8;
            planes_11.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -8;
            planes_11.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = 40;
            planes_11.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -48;
            planes_11.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-176, -48, -8), editor::Vector(-128, -40, 8), planes_11, "destruction_target_multi_case_11");
        array<editor::Plane> planes_12;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -176;
            planes_12.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 128;
            planes_12.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = 40;
            planes_12.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -56;
            planes_12.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = 40;
            planes_12.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -56;
            planes_12.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-176, -56, 40), editor::Vector(-128, -40, 56), planes_12, "destruction_target_multi_case_12");
        array<editor::Plane> planes_13;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -180;
            planes_13.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 176;
            planes_13.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = 8;
            planes_13.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -40;
            planes_13.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = 40;
            planes_13.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -48;
            planes_13.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-180, -48, 8), editor::Vector(-176, -40, 40), planes_13, "destruction_target_multi_case_13");
        array<editor::Plane> planes_14;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -180;
            planes_14.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 176;
            planes_14.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -40;
            planes_14.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = 8;
            planes_14.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = 40;
            planes_14.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -48;
            planes_14.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-180, -48, -40), editor::Vector(-176, -40, -8), planes_14, "destruction_target_multi_case_14");
        array<editor::Plane> planes_15;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -56;
            planes_15.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -56;
            planes_15.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -176;
            planes_15.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 160;
            planes_15.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = 32;
            planes_15.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -40;
            planes_15.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-176, -40, -56), editor::Vector(-160, -32, 56), planes_15, "destruction_target_multi_case_15");
        array<editor::Plane> planes_16;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -56;
            planes_16.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -56;
            planes_16.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -176;
            planes_16.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 160;
            planes_16.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -32;
            planes_16.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = -32;
            planes_16.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-176, -32, -56), editor::Vector(-160, 32, 56), planes_16, "destruction_target_multi_case_18");
        array<editor::Plane> planes_17;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -176;
            planes_17.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 128;
            planes_17.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -56;
            planes_17.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = 40;
            planes_17.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -56;
            planes_17.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = 40;
            planes_17.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-176, 40, -56), editor::Vector(-128, 56, -40), planes_17, "destruction_target_multi_case_20");
        array<editor::Plane> planes_18;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -160;
            planes_18.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 128;
            planes_18.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -56;
            planes_18.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -56;
            planes_18.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -40;
            planes_18.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = 32;
            planes_18.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-160, 32, -56), editor::Vector(-128, 40, 56), planes_18, "destruction_target_multi_case_21");
        array<editor::Plane> planes_19;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -176;
            planes_19.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 128;
            planes_19.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -40;
            planes_19.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -40;
            planes_19.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -56;
            planes_19.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = 48;
            planes_19.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-176, 48, -40), editor::Vector(-128, 56, 40), planes_19, "destruction_target_multi_case_22");
        array<editor::Plane> planes_20;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -176;
            planes_20.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 128;
            planes_20.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -8;
            planes_20.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -8;
            planes_20.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -48;
            planes_20.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = 40;
            planes_20.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-176, 40, -8), editor::Vector(-128, 48, 8), planes_20, "destruction_target_multi_case_23");
        array<editor::Plane> planes_21;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -176;
            planes_21.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 128;
            planes_21.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = 40;
            planes_21.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -56;
            planes_21.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -56;
            planes_21.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = 40;
            planes_21.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-176, 40, 40), editor::Vector(-128, 56, 56), planes_21, "destruction_target_multi_case_24");
        array<editor::Plane> planes_22;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -180;
            planes_22.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 176;
            planes_22.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -40;
            planes_22.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = 8;
            planes_22.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -48;
            planes_22.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = 40;
            planes_22.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-180, 40, -40), editor::Vector(-176, 48, -8), planes_22, "destruction_target_multi_case_25");
        array<editor::Plane> planes_23;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -180;
            planes_23.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 176;
            planes_23.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = 8;
            planes_23.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -40;
            planes_23.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -48;
            planes_23.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = 40;
            planes_23.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-180, 40, 8), editor::Vector(-176, 48, 40), planes_23, "destruction_target_multi_case_26");
        array<editor::Plane> planes_24;
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, -1);
            plane.distance = -56;
            planes_24.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 0, 1);
            plane.distance = -56;
            planes_24.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(1, 0, 0);
            plane.distance = -176;
            planes_24.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(-1, 0, 0);
            plane.distance = 160;
            planes_24.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, -1, 0);
            plane.distance = -40;
            planes_24.insertLast(plane);
        }
        {
            editor::Plane plane;
            plane.normal = editor::Vector(0, 1, 0);
            plane.distance = 32;
            planes_24.insertLast(plane);
        }
        append_case_shape(source, editor::Vector(-176, 32, -56), editor::Vector(-160, 40, 56), planes_24, "destruction_target_multi_case_27");
    }

    void append_case_collision(editor::ExportPlan &inout plan,
                               const editor::ExportInput &in input,
                               bool permanent) {
        editor::CollisionSource source;
        source.origin = input.origin;
        source.forward = input.item.pose.normal;
        source.normal = input.item.pose.forward;
        if (permanent)
            append_single_case_shapes(source);
        else
            append_multi_case_shapes(source);
        plan.collision_sources.insertLast(source);
    }
}
