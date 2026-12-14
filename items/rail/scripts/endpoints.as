namespace rail {
    class Edge {
        editor::Vector cell, normal, tangent, outward;
    }

    void add_edge(array<Edge> &inout edges, const editor::Vector &in cell, const editor::Vector &in normal,
                  const editor::Vector &in tangent, const editor::Vector &in outward) {
        Edge edge; edge.cell = cell; edge.normal = normal; edge.tangent = tangent; edge.outward = outward;
        edges.insertLast(edge);
    }

    // Add each child in order: end cap first, followed by its sides.
    array<Edge> edges(const editor::EndpointGroupInput &in input) {
        array<Edge> result;
        if (input.related.length() != 4) return result;
        for (uint index = 0; index < input.related.length(); ++index)
            if (input.related[index].type != "rail.extent" || input.related[index].saved("byte10", "0") != "0")
                return result;
        editor::Vector base = input.item.pose.cell, normal = input.item.pose.normal;
        for (uint index = 0; index < input.related.length(); ++index) {
            editor::Item child = input.related[index];
            editor::Vector direction = child.pose.forward, delta = child.pose.cell - base;
            int distance = int(delta.dot(direction));
            if (distance < 0 || delta != direction * distance) continue;
            editor::Vector across = direction.cross(normal) * -1;
            editor::Vector cursor = child.pose.cell;
            add_edge(result, cursor, normal, across, direction);
            for (int step = 0; step < distance; ++step) {
                add_edge(result, cursor, normal, direction, across);
                add_edge(result, cursor, normal, direction, across * -1);
                cursor = cursor - direction;
            }
        }
        return result;
    }

    editor::EndpointGroupQueries endpoint_group_queries(const editor::EndpointGroupInput &in input) {
        editor::EndpointGroupQueries result;
        array<Edge> records = edges(input);
        for (uint index = 0; index < records.length(); ++index) {
            editor::Vector outside = records[index].cell + records[index].outward;
            result.cells.insertLast(outside);
            result.cells.insertLast(outside - records[index].normal);
        }
        return result;
    }

    int face(const editor::Vector &in direction) {
        return direction.x == 1 ? 0 : direction.y == 1 ? 1 : direction.z == 1 ? 2 :
               direction.x == -1 ? 3 : direction.y == -1 ? 4 : 5;
    }

    // Emit four ordered vertices for each edge.
    editor::EndpointGroupPlan endpoint_groups(const editor::EndpointGroupInput &in input) {
        editor::EndpointGroupPlan result; result.group_count = 1;
        array<Edge> records = edges(input);
        for (uint index = 0; index < records.length(); ++index) {
            Edge edge = records[index];
            editor::Vector origin = edge.cell + editor::Vector(0.5, 0.5, 0.5) - edge.normal * 0.5 +
                                    edge.outward * 0.5625 - edge.tangent * 0.4375;
            for (int point = 0; point < 4; ++point) {
                editor::GeneratedEndpoint endpoint;
                endpoint.first = origin + edge.tangent * (point * 0.25);
                endpoint.normal = edge.outward * -1;
                endpoint.cell = edge.cell + edge.outward;
                endpoint.face = face(edge.normal);
                endpoint.second = endpoint.first + (edge.tangent + edge.outward) * 0.125;
                if (input.solid[index * 2]) {
                    endpoint.first = endpoint.first + (endpoint.normal + edge.normal) * 0.0625;
                    endpoint.second = endpoint.first + (edge.tangent + edge.normal) * 0.125;
                    endpoint.normal = edge.normal * -1; endpoint.cell = edge.cell;
                    endpoint.face = face(edge.outward * -1);
                } else if (!input.solid[index * 2 + 1]) {
                    endpoint.first = endpoint.first + (endpoint.normal - edge.normal) * 0.0625;
                    endpoint.second = endpoint.first + (edge.tangent - edge.normal) * 0.125;
                    endpoint.normal = edge.normal; endpoint.cell = endpoint.cell - edge.normal;
                    endpoint.face = face(edge.outward);
                }
                endpoint.support_normal = endpoint.normal; endpoint.support_cell = endpoint.cell;
                endpoint.support_face = endpoint.face;
                endpoint.anchor = endpoint.first - endpoint.normal * 0.375;
                result.endpoints.insertLast(endpoint);
            }
        }
        return result;
    }
}
