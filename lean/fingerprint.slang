[[vk::binding(0, 0)]]
Texture2D<float4> tex;
[[vk::binding(1, 0)]]
RWStructuredBuffer<float> out;

[shader("compute")] [numthreads(8, 8, 1)]
void main(uint3 tid : SV_DispatchThreadID) {
  float4 c = tex.Load(int3(tid.x, tid.y, 0u));
  float lum = dot(float3(0.299000, 0.587000, 0.114000), float3(c.x, c.y, c.z));
  out[((tid.y * 8u) + tid.x)] = lum;
  return;
}