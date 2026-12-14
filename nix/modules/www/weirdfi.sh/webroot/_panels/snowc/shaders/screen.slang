struct VertexInput {
    float2 position : POSITION;
}

struct VertexOutput {
    float4 position : SV_Position;
}

uniform Texture2D texture_vscreen;
uniform float2 screen;
uniform int ticks;

[shader("vertex")]
VertexOutput v_main(VertexInput input) {
    VertexOutput output;
    output.position = float4(input.position, 0.0, 1.0);
    return output;
}

[shader("fragment")]
float4 f_main(VertexOutput input) : SV_Target {
    uint w, h;
    texture_vscreen.GetDimensions(w, h);
    float2 uv = input.position.xy / screen;
    return texture_vscreen[int2(uv * float2(w, h))];
}
